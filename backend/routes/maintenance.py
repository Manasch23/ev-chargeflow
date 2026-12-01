from flask import Blueprint, request

import db
from services import procedure_service
from utils import failure, integer, interval, json_body, required, success


maintenance_bp = Blueprint("maintenance", __name__, url_prefix="/api")


@maintenance_bp.get("/maintenance")
def list_maintenance():
    return success(db.fetch_all(
        """SELECT maintenance_id, charging_point_id, maintenance_type, starts_at,
                  ends_at, status, notes, created_at, updated_at
           FROM Maintenance ORDER BY starts_at DESC, maintenance_id DESC"""
    ))


@maintenance_bp.post("/maintenance")
def schedule_maintenance():
    try:
        payload = json_body()
        required(payload, "charging_point_id", "maintenance_type", "starts_at", "ends_at")
        starts_at, ends_at = interval({"start_at": payload["starts_at"], "end_at": payload["ends_at"]})
        rows = procedure_service.schedule_maintenance(
            integer(payload["charging_point_id"], "charging_point_id"),
            str(payload["maintenance_type"]), starts_at, ends_at, payload.get("notes"),
        )
        return success(rows[0] if rows else None, 201)
    except ValueError as exc:
        return failure(exc, 400)
