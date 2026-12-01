"""Shared API response and lightweight input-validation helpers."""

from datetime import date, datetime
from decimal import Decimal

from flask import jsonify, request


def json_safe(value):
    """Convert MySQL numeric/time values into JSON-friendly values."""
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, (datetime, date)):
        return value.isoformat(sep=" ") if isinstance(value, datetime) else value.isoformat()
    if isinstance(value, dict):
        return {key: json_safe(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [json_safe(item) for item in value]
    return value


def success(data=None, status=200):
    return jsonify({"success": True, "data": json_safe(data)}), status


def failure(message, status=400):
    return jsonify({"success": False, "error": str(message)}), status


def json_body():
    payload = request.get_json(silent=True)
    if not isinstance(payload, dict):
        raise ValueError("Request body must be a JSON object")
    return payload


def required(payload, *names):
    missing = [name for name in names if payload.get(name) is None or payload.get(name) == ""]
    if missing:
        raise ValueError("Missing required field(s): " + ", ".join(missing))


def integer(value, field):
    try:
        parsed = int(value)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"{field} must be an integer") from exc
    if parsed <= 0:
        raise ValueError(f"{field} must be positive")
    return parsed


def decimal(value, field, minimum=None):
    try:
        parsed = Decimal(str(value))
    except Exception as exc:
        raise ValueError(f"{field} must be numeric") from exc
    if minimum is not None and parsed < Decimal(str(minimum)):
        raise ValueError(f"{field} must be at least {minimum}")
    return parsed


def timestamp(value, field):
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"{field} must be a date-time string")
    candidate = value.strip().replace("Z", "+00:00")
    try:
        parsed = datetime.fromisoformat(candidate)
    except ValueError as exc:
        raise ValueError(f"{field} must use ISO format, for example 2026-09-23T08:00:00") from exc
    # MySQL DATETIME stores the project-wide UTC wall-clock value.  Normalize
    # timezone-aware input to a naive UTC value before binding it.
    if parsed.tzinfo is not None:
        from datetime import timezone

        parsed = parsed.astimezone(timezone.utc).replace(tzinfo=None)
    return parsed.strftime("%Y-%m-%d %H:%M:%S")


def interval(payload):
    start_at = timestamp(payload.get("start_at"), "start_at")
    end_at = timestamp(payload.get("end_at"), "end_at")
    if end_at <= start_at:
        raise ValueError("end_at must be after start_at")
    return start_at, end_at


def database_error_message(error):
    """Return a readable MySQL/SIGNAL message without exposing credentials."""
    if getattr(error, "errno", None) in {1045, 1049, 2002, 2003}:
        return "Database connection failed; verify MySQL is running and the local .env settings"
    message = getattr(error, "msg", None) or str(error)
    if "1644" in message and ")" in message:
        # mysql.connector often formats SIGNAL as ``1644 (45000): message``.
        message = message.split(":", 1)[-1].strip()
    return message


def database_error_status(error):
    errno = getattr(error, "errno", None)
    message = database_error_message(error).lower()
    if errno == 1062 or any(word in message for word in ("overlap", "already exists", "idempotency")):
        return 409
    if errno in {1451, 1452}:
        return 409
    if errno == 1644 or "must" in message or "does not" in message or "invalid" in message:
        return 400
    return 500
