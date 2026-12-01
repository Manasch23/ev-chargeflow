from flask import Blueprint

import db
from utils import decimal, failure, integer, json_body, required, success


vehicles_bp = Blueprint("vehicles", __name__, url_prefix="/api")


VEHICLE_COLUMNS = (
    "vehicle_id, user_id, registration_number, make, model, connector_type, "
    "battery_capacity_kwh, status, created_at, updated_at"
)


@vehicles_bp.get("/vehicles")
def list_vehicles():
    return success(db.fetch_all(f"SELECT {VEHICLE_COLUMNS} FROM Vehicles ORDER BY vehicle_id"))


@vehicles_bp.get("/users/<int:user_id>/vehicles")
def list_user_vehicles(user_id):
    return success(db.fetch_all(
        f"SELECT {VEHICLE_COLUMNS} FROM Vehicles WHERE user_id = %s ORDER BY vehicle_id",
        (user_id,),
    ))


@vehicles_bp.get("/vehicles/<int:vehicle_id>")
def get_vehicle(vehicle_id):
    row = db.fetch_one(f"SELECT {VEHICLE_COLUMNS} FROM Vehicles WHERE vehicle_id = %s", (vehicle_id,))
    return success(row) if row else failure("Vehicle not found", 404)


@vehicles_bp.post("/vehicles")
def create_vehicle():
    try:
        payload = json_body()
        required(payload, "user_id", "registration_number", "make", "model", "connector_type", "battery_capacity_kwh")
        user_id = integer(payload["user_id"], "user_id")
        capacity = decimal(payload["battery_capacity_kwh"], "battery_capacity_kwh", 0.01)
        vehicle_id, _ = db.execute_write(
            """INSERT INTO Vehicles
               (user_id, registration_number, make, model, connector_type, battery_capacity_kwh, status)
               VALUES (%s, %s, %s, %s, %s, %s, 'active')""",
            (user_id, str(payload["registration_number"]).strip(), str(payload["make"]).strip(),
             str(payload["model"]).strip(), str(payload["connector_type"]).strip(), capacity),
        )
        return success({"vehicle_id": vehicle_id}, 201)
    except ValueError as exc:
        return failure(exc, 400)
