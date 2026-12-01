from flask import Blueprint, request

import db
from utils import failure, interval, success


stations_bp = Blueprint("stations", __name__, url_prefix="/api")


@stations_bp.get("/stations")
def list_stations():
    clauses = []
    params = []
    if request.args.get("city"):
        clauses.append("city = %s")
        params.append(request.args["city"])
    if request.args.get("operating_status"):
        clauses.append("operating_status = %s")
        params.append(request.args["operating_status"])
    where = " WHERE " + " AND ".join(clauses) if clauses else ""
    return success(db.fetch_all(
        """SELECT station_id, station_name, address_line1, city, state_region,
                  postal_code, latitude, longitude, operating_status, created_at, updated_at
           FROM Stations""" + where + " ORDER BY station_id",
        params,
    ))


@stations_bp.get("/stations/<int:station_id>")
def get_station(station_id):
    row = db.fetch_one(
        """SELECT station_id, station_name, address_line1, city, state_region,
                  postal_code, latitude, longitude, operating_status, created_at, updated_at
           FROM Stations WHERE station_id = %s""",
        (station_id,),
    )
    return success(row) if row else failure("Station not found", 404)


@stations_bp.get("/stations/<int:station_id>/charging-points")
def station_points(station_id):
    clauses = ["cp.station_id = %s"]
    params = [station_id]
    if request.args.get("connector_type"):
        clauses.append("cp.connector_type = %s")
        params.append(request.args["connector_type"])
    if request.args.get("point_status"):
        clauses.append("cp.point_status = %s")
        params.append(request.args["point_status"])
    rows = db.fetch_all(
        """SELECT cp.charging_point_id, cp.station_id, cp.point_code, cp.connector_type,
                  cp.power_kw, cp.point_status, cp.created_at, cp.updated_at
           FROM Charging_Points cp WHERE """ + " AND ".join(clauses) + " ORDER BY cp.charging_point_id",
        params,
    )
    return success(rows)


@stations_bp.get("/stations/<int:station_id>/availability")
def station_availability(station_id):
    try:
        if not request.args.get("start_at") or not request.args.get("end_at"):
            raise ValueError("start_at and end_at query parameters are required")
        start_at, end_at = interval({"start_at": request.args["start_at"], "end_at": request.args["end_at"]})
        connector_type = request.args.get("connector_type")
        connector_clause = " AND cp.connector_type = %s" if connector_type else ""
        sql = """SELECT DISTINCT
                      cp.charging_point_id, cp.point_code, cp.connector_type, cp.power_kw,
                      cp.point_status, t.tariff_id, t.price_per_kwh, t.session_fee
               FROM Charging_Points cp
               JOIN Stations s ON s.station_id = cp.station_id
               JOIN Tariffs t
                 ON t.station_id = s.station_id
                AND t.connector_type = cp.connector_type
                AND t.tariff_status = 'active'
                AND t.valid_from <= %s
                AND (t.valid_to IS NULL OR t.valid_to >= %s)
               WHERE cp.station_id = %s
                 AND s.operating_status = 'active'
                 AND cp.point_status = 'available'""" + connector_clause + """
                 AND NOT EXISTS (
                     SELECT 1 FROM Reservations r
                     WHERE r.charging_point_id = cp.charging_point_id
                       AND r.status IN ('pending', 'confirmed', 'active')
                       AND r.start_at < %s
                       AND r.end_at > %s
                 )
                 AND NOT EXISTS (
                     SELECT 1 FROM Maintenance m
                     WHERE m.charging_point_id = cp.charging_point_id
                       AND m.status IN ('scheduled', 'in_progress')
                       AND m.starts_at < %s
                       AND m.ends_at > %s
                 )
               ORDER BY cp.charging_point_id"""
        params = [start_at, end_at, station_id]
        if connector_type:
            params.append(connector_type)
        params.extend([end_at, start_at, end_at, start_at])
        rows = db.fetch_all(
            sql,
            params,
        )
        return success(rows)
    except ValueError as exc:
        return failure(exc, 400)
