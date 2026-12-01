from flask import Blueprint, request

import db
from services import procedure_service
from utils import decimal, failure, integer, json_body, required, success, timestamp


sessions_bp = Blueprint("sessions", __name__, url_prefix="/api")


@sessions_bp.get("/sessions")
def list_sessions():
    return success(db.fetch_all(
        "SELECT * FROM vw_charging_session_details ORDER BY started_at DESC, session_id DESC"
    ))


@sessions_bp.get("/sessions/<int:session_id>")
def get_session(session_id):
    row = db.fetch_one("SELECT * FROM vw_charging_session_details WHERE session_id = %s", (session_id,))
    return success(row) if row else failure("Charging session not found", 404)


@sessions_bp.post("/sessions/start")
def start_session():
    try:
        payload = json_body()
        required(payload, "reservation_id", "initial_meter_kwh")
        rows = procedure_service.start_session(
            integer(payload["reservation_id"], "reservation_id"),
            decimal(payload["initial_meter_kwh"], "initial_meter_kwh", 0),
        )
        return success(rows[0] if rows else None, 201)
    except ValueError as exc:
        return failure(exc, 400)


@sessions_bp.post("/sessions/<int:session_id>/readings")
def record_reading(session_id):
    try:
        payload = json_body()
        required(payload, "recorded_at", "meter_kwh")
        rows = procedure_service.record_energy_reading(
            session_id,
            timestamp(payload["recorded_at"], "recorded_at"),
            decimal(payload["meter_kwh"], "meter_kwh", 0),
        )
        return success(rows[0] if rows else None, 201)
    except ValueError as exc:
        return failure(exc, 400)


@sessions_bp.get("/sessions/<int:session_id>/readings")
def list_readings(session_id):
    return success(db.fetch_all(
        """SELECT reading_id, session_id, recorded_at, meter_kwh, source, created_at
           FROM Energy_Readings WHERE session_id = %s ORDER BY recorded_at, reading_id""",
        (session_id,),
    ))


@sessions_bp.post("/sessions/<int:session_id>/finalize")
def finalize_session(session_id):
    rows = procedure_service.finalize_session(session_id)
    return success(rows[0] if rows else None)
