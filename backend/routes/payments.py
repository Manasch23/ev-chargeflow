from flask import Blueprint, request

import db
from services import procedure_service
from utils import decimal, failure, integer, json_body, required, success


payments_bp = Blueprint("payments", __name__, url_prefix="/api")


PAYMENT_COLUMNS = (
    "payment_id, session_id, amount, payment_method, payment_status, idempotency_key, "
    "provider_reference, paid_at, created_at, updated_at"
)


@payments_bp.get("/payments")
def list_payments():
    clauses = []
    params = []
    if request.args.get("status"):
        clauses.append("payment_status = %s")
        params.append(request.args["status"])
    where = " WHERE " + " AND ".join(clauses) if clauses else ""
    return success(db.fetch_all(f"SELECT {PAYMENT_COLUMNS} FROM Payments" + where + " ORDER BY payment_id DESC", params))


@payments_bp.get("/sessions/<int:session_id>/payments")
def session_payments(session_id):
    return success(db.fetch_all(
        f"SELECT {PAYMENT_COLUMNS} FROM Payments WHERE session_id = %s ORDER BY payment_id",
        (session_id,),
    ))


@payments_bp.post("/payments")
def record_payment():
    try:
        payload = json_body()
        required(payload, "session_id", "amount", "payment_method", "payment_status", "idempotency_key")
        rows = procedure_service.record_payment(
            integer(payload["session_id"], "session_id"),
            decimal(payload["amount"], "amount", 0.01),
            str(payload["payment_method"]),
            str(payload["payment_status"]),
            str(payload["idempotency_key"]),
            payload.get("provider_reference"),
        )
        return success(rows[0] if rows else None, 201)
    except ValueError as exc:
        return failure(exc, 400)
