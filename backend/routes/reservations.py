from flask import Blueprint, request

import db
from services import procedure_service
from utils import failure, integer, interval, json_body, required, success


reservations_bp = Blueprint("reservations", __name__, url_prefix="/api")


@reservations_bp.get("/reservations")
def list_reservations():
    clauses = []
    params = []
    if request.args.get("user_id"):
        clauses.append("user_id = %s")
        params.append(integer(request.args["user_id"], "user_id"))
    if request.args.get("status"):
        clauses.append("reservation_status = %s")
        params.append(request.args["status"])
    where = " WHERE " + " AND ".join(clauses) if clauses else ""
    return success(db.fetch_all(
        "SELECT * FROM vw_reservation_details" + where + " ORDER BY start_at DESC, reservation_id DESC",
        params,
    ))


@reservations_bp.get("/reservations/<int:reservation_id>")
def get_reservation(reservation_id):
    row = db.fetch_one(
        "SELECT * FROM vw_reservation_details WHERE reservation_id = %s",
        (reservation_id,),
    )
    return success(row) if row else failure("Reservation not found", 404)


@reservations_bp.get("/users/<int:user_id>/reservations")
def user_reservations(user_id):
    return success(db.fetch_all(
        "SELECT * FROM vw_reservation_details WHERE user_id = %s ORDER BY start_at DESC, reservation_id DESC",
        (user_id,),
    ))


@reservations_bp.post("/reservations")
def create_reservation():
    try:
        payload = json_body()
        required(payload, "user_id", "vehicle_id", "charging_point_id", "tariff_id", "start_at", "end_at")
        start_at, end_at = interval(payload)
        rows = procedure_service.create_reservation(
            integer(payload["user_id"], "user_id"), integer(payload["vehicle_id"], "vehicle_id"),
            integer(payload["charging_point_id"], "charging_point_id"), integer(payload["tariff_id"], "tariff_id"),
            start_at, end_at,
        )
        return success(rows[0] if rows else None, 201)
    except ValueError as exc:
        return failure(exc, 400)


@reservations_bp.post("/reservations/<int:reservation_id>/cancel")
def cancel_reservation(reservation_id):
    try:
        payload = request.get_json(silent=True) or {}
        reason = payload.get("reason") or payload.get("cancellation_reason") or "Cancelled through API"
        rows = procedure_service.cancel_reservation(reservation_id, str(reason))
        return success(rows[0] if rows else {"reservation_id": reservation_id, "status": "cancelled"})
    except ValueError as exc:
        return failure(exc, 400)
