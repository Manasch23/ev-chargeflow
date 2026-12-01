from flask import Blueprint, request

import db
from utils import failure, integer, interval, success


analytics_bp = Blueprint("analytics", __name__, url_prefix="/api")


@analytics_bp.get("/analytics/station-revenue")
def station_revenue():
    return success(db.fetch_all("SELECT * FROM vw_station_revenue ORDER BY total_revenue DESC, station_id"))


@analytics_bp.get("/analytics/monthly-revenue")
def monthly_revenue():
    return success(db.fetch_all(
        """SELECT * FROM vw_monthly_station_revenue
           ORDER BY revenue_year, revenue_month, monthly_revenue DESC, station_id"""
    ))


@analytics_bp.get("/analytics/station-utilization")
def station_utilization():
    return success(db.fetch_all("SELECT * FROM vw_station_utilization ORDER BY utilization_percent DESC, station_id"))


@analytics_bp.get("/analytics/user-spending")
def user_spending():
    return success(db.fetch_all("SELECT * FROM vw_user_spending ORDER BY total_amount_spent DESC, user_id"))


@analytics_bp.get("/analytics/top-stations")
def top_stations():
    rows = db.fetch_all(
        """WITH ranked AS (
               SELECT station_id, station_name, revenue_year, revenue_month, monthly_revenue,
                      RANK() OVER (
                          PARTITION BY revenue_year, revenue_month
                          ORDER BY monthly_revenue DESC
                      ) AS revenue_rank
               FROM vw_monthly_station_revenue
           )
           SELECT * FROM ranked WHERE revenue_rank <= 3
           ORDER BY revenue_year, revenue_month, revenue_rank, station_id"""
    )
    return success(rows)


@analytics_bp.get("/analytics/connector-demand")
def connector_demand():
    return success(db.fetch_all(
        """SELECT cp.connector_type,
                  COUNT(DISTINCT cs.session_id) AS billed_session_count,
                  COALESCE(SUM(cs.energy_kwh), 0) AS energy_delivered_kwh,
                  COALESCE(SUM(TIMESTAMPDIFF(MINUTE, cs.started_at, cs.ended_at)), 0) AS charging_minutes
           FROM Charging_Sessions cs
           JOIN Reservations r ON r.reservation_id = cs.reservation_id
           JOIN Charging_Points cp ON cp.charging_point_id = r.charging_point_id
           WHERE cs.session_status = 'billed'
           GROUP BY cp.connector_type
           ORDER BY billed_session_count DESC, cp.connector_type"""
    ))


@analytics_bp.get("/analytics/peak-hours")
def peak_hours():
    return success(db.fetch_all(
        """WITH hourly AS (
               SELECT HOUR(started_at) AS charging_hour,
                      COUNT(*) AS billed_session_count,
                      SUM(energy_kwh) AS energy_delivered_kwh
               FROM Charging_Sessions
               WHERE session_status = 'billed'
               GROUP BY HOUR(started_at)
           )
           SELECT hourly.*, DENSE_RANK() OVER (ORDER BY billed_session_count DESC) AS demand_rank
           FROM hourly
           ORDER BY demand_rank, charging_hour"""
    ))


@analytics_bp.get("/recommendations/slots")
def slot_recommendations():
    try:
        station_id = integer(request.args.get("station_id"), "station_id")
        connector_type = request.args.get("connector_type")
        if not connector_type:
            raise ValueError("connector_type is required")
        start_at, end_at = interval({"start_at": request.args.get("start_at"), "end_at": request.args.get("end_at")})
        rows = db.fetch_all(
            """WITH requested AS (
                   SELECT CAST(%s AS UNSIGNED) AS requested_station_id,
                          %s AS requested_connector_type,
                          CAST(%s AS DATETIME) AS requested_start,
                          CAST(%s AS DATETIME) AS requested_end
               ), report_window AS (
                   SELECT MIN(started_at) AS report_start, MAX(ended_at) AS report_end
                   FROM Charging_Sessions WHERE session_status = 'billed'
               ), historical_usage AS (
                   SELECT cp.charging_point_id,
                          COALESCE(SUM(TIMESTAMPDIFF(MINUTE, cs.started_at, cs.ended_at)), 0) AS used_minutes
                   FROM Charging_Points cp
                   LEFT JOIN Reservations r ON r.charging_point_id = cp.charging_point_id
                   LEFT JOIN Charging_Sessions cs
                     ON cs.reservation_id = r.reservation_id
                    AND cs.session_status = 'billed'
                    AND NOT EXISTS (
                        SELECT 1 FROM Payments usage_refund
                        WHERE usage_refund.session_id = cs.session_id
                          AND usage_refund.payment_status = 'refunded'
                    )
                   GROUP BY cp.charging_point_id
               ), eligible AS (
                   SELECT cp.charging_point_id, cp.point_code, cp.connector_type, cp.power_kw,
                          s.station_id, s.station_name, t.tariff_id, t.price_per_kwh, t.session_fee,
                          hu.used_minutes,
                          ROUND(hu.used_minutes / NULLIF(TIMESTAMPDIFF(MINUTE, rw.report_start, rw.report_end), 0) * 100, 2)
                              AS historical_utilization_percent
                   FROM requested req
                   JOIN Stations s ON s.station_id = req.requested_station_id AND s.operating_status = 'active'
                   JOIN Charging_Points cp
                     ON cp.station_id = s.station_id
                    AND cp.connector_type = req.requested_connector_type
                    AND cp.point_status = 'available'
                   JOIN Tariffs t
                     ON t.station_id = s.station_id
                    AND t.connector_type = cp.connector_type
                    AND t.tariff_status = 'active'
                    AND t.valid_from <= req.requested_start
                    AND (t.valid_to IS NULL OR t.valid_to >= req.requested_end)
                   CROSS JOIN report_window rw
                   JOIN historical_usage hu ON hu.charging_point_id = cp.charging_point_id
                   WHERE NOT EXISTS (
                       SELECT 1 FROM Reservations existing_r
                       WHERE existing_r.charging_point_id = cp.charging_point_id
                         AND existing_r.status IN ('pending', 'confirmed', 'active')
                         AND existing_r.start_at < req.requested_end
                         AND existing_r.end_at > req.requested_start
                   )
                     AND NOT EXISTS (
                       SELECT 1 FROM Maintenance m
                       WHERE m.charging_point_id = cp.charging_point_id
                         AND m.status IN ('scheduled', 'in_progress')
                         AND m.starts_at < req.requested_end
                         AND m.ends_at > req.requested_start
                   )
               )
               SELECT eligible.*,
                      ROW_NUMBER() OVER (
                          ORDER BY price_per_kwh, session_fee,
                                   historical_utilization_percent, charging_point_id
                      ) AS recommendation_rank
               FROM eligible
               ORDER BY recommendation_rank""",
            (station_id, connector_type, start_at, end_at),
        )
        return success(rows)
    except ValueError as exc:
        return failure(exc, 400)
