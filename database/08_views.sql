-- EV ChargeFlow - Milestone 4 reporting views
-- Financial rule used throughout this file:
--   a revenue row is a paid payment whose session has no refunded payment.
--   This protects net revenue when a paid payment is later refunded.

USE `ev_chargeflow`;

CREATE OR REPLACE VIEW `vw_station_revenue` AS
SELECT
    s.station_id,
    s.station_name,
    COUNT(DISTINCT net_paid.session_id) AS successfully_paid_session_count,
    COALESCE(SUM(CASE WHEN net_paid.session_id IS NOT NULL THEN cs.energy_kwh ELSE 0 END), 0.000)
        AS total_energy_delivered_kwh,
    COALESCE(SUM(net_paid.paid_amount), 0.00) AS total_revenue
FROM Stations s
LEFT JOIN Charging_Points cp
    ON cp.station_id = s.station_id
LEFT JOIN Reservations r
    ON r.charging_point_id = cp.charging_point_id
LEFT JOIN Charging_Sessions cs
    ON cs.reservation_id = r.reservation_id
LEFT JOIN (
    SELECT
        p.session_id,
        MAX(p.amount) AS paid_amount
    FROM Payments p
    WHERE p.payment_status = 'paid'
      AND NOT EXISTS (
          SELECT 1
          FROM Payments refund_p
          WHERE refund_p.session_id = p.session_id
            AND refund_p.payment_status = 'refunded'
      )
    GROUP BY p.session_id
) net_paid
    ON net_paid.session_id = cs.session_id
GROUP BY s.station_id, s.station_name;

-- Utilization uses non-refunded billed sessions and the observed billed-session
-- window as the denominator: billed charging minutes /
-- (charging-point count * observed window minutes) * 100.
-- It is a comparable operational proxy because the schema has no station opening-hours table.
CREATE OR REPLACE VIEW `vw_station_utilization` AS
SELECT
    s.station_id,
    s.station_name,
    COUNT(DISTINCT cp.charging_point_id) AS charging_point_count,
    COUNT(DISTINCT billed_cs.session_id)
        AS completed_billed_session_count,
    COALESCE(SUM(
        CASE
            WHEN billed_cs.started_at IS NOT NULL
             AND billed_cs.ended_at IS NOT NULL
            THEN TIMESTAMPDIFF(MINUTE, billed_cs.started_at, billed_cs.ended_at)
            ELSE 0
        END
    ), 0) AS total_charging_duration_minutes,
    COALESCE(SUM(billed_cs.energy_kwh), 0.000)
        AS total_energy_delivered_kwh,
    window_bounds.report_start,
    window_bounds.report_end,
    TIMESTAMPDIFF(MINUTE, window_bounds.report_start, window_bounds.report_end)
        AS observed_window_minutes,
    CASE
        WHEN TIMESTAMPDIFF(MINUTE, window_bounds.report_start, window_bounds.report_end) > 0
        THEN ROUND(
            COALESCE(SUM(
                CASE
                    WHEN billed_cs.started_at IS NOT NULL
                     AND billed_cs.ended_at IS NOT NULL
                    THEN TIMESTAMPDIFF(MINUTE, billed_cs.started_at, billed_cs.ended_at)
                    ELSE 0
                END
            ), 0)
            / NULLIF(
                COUNT(DISTINCT cp.charging_point_id)
                * TIMESTAMPDIFF(MINUTE, window_bounds.report_start, window_bounds.report_end),
                0
            ) * 100,
            2
        )
        ELSE 0.00
    END AS utilization_percent
FROM Stations s
LEFT JOIN Charging_Points cp
    ON cp.station_id = s.station_id
LEFT JOIN Reservations r
    ON r.charging_point_id = cp.charging_point_id
LEFT JOIN (
    SELECT cs.*
    FROM Charging_Sessions cs
    WHERE cs.session_status = 'billed'
      AND NOT EXISTS (
          SELECT 1
          FROM Payments refund_p
          WHERE refund_p.session_id = cs.session_id
            AND refund_p.payment_status = 'refunded'
      )
) billed_cs
    ON billed_cs.reservation_id = r.reservation_id
CROSS JOIN (
    SELECT MIN(started_at) AS report_start, MAX(ended_at) AS report_end
    FROM Charging_Sessions cs_window
    WHERE session_status = 'billed'
      AND NOT EXISTS (
          SELECT 1 FROM Payments refund_window
          WHERE refund_window.session_id = cs_window.session_id
            AND refund_window.payment_status = 'refunded'
      )
) window_bounds
GROUP BY
    s.station_id,
    s.station_name,
    window_bounds.report_start,
    window_bounds.report_end;

CREATE OR REPLACE VIEW `vw_user_spending` AS
SELECT
    u.user_id,
    u.full_name,
    COUNT(DISTINCT net_paid.session_id) AS completed_paid_session_count,
    COALESCE(SUM(CASE WHEN net_paid.session_id IS NOT NULL THEN cs.energy_kwh ELSE 0 END), 0.000)
        AS total_energy_consumed_kwh,
    COALESCE(SUM(net_paid.paid_amount), 0.00) AS total_amount_spent,
    COALESCE(AVG(net_paid.paid_amount), 0.00) AS average_amount_per_session
FROM Users u
LEFT JOIN Reservations r
    ON r.user_id = u.user_id
LEFT JOIN Charging_Sessions cs
    ON cs.reservation_id = r.reservation_id
LEFT JOIN (
    SELECT
        p.session_id,
        MAX(p.amount) AS paid_amount
    FROM Payments p
    WHERE p.payment_status = 'paid'
      AND NOT EXISTS (
          SELECT 1
          FROM Payments refund_p
          WHERE refund_p.session_id = p.session_id
            AND refund_p.payment_status = 'refunded'
      )
    GROUP BY p.session_id
) net_paid
    ON net_paid.session_id = cs.session_id
GROUP BY u.user_id, u.full_name;

CREATE OR REPLACE VIEW `vw_charging_session_details` AS
SELECT
    cs.session_id,
    cs.reservation_id,
    r.status AS reservation_status,
    u.user_id,
    u.full_name AS user_name,
    v.vehicle_id,
    v.registration_number,
    v.make AS vehicle_make,
    v.model AS vehicle_model,
    v.connector_type AS vehicle_connector_type,
    cp.charging_point_id,
    cp.point_code,
    cp.connector_type AS charging_point_connector_type,
    cp.power_kw,
    s.station_id,
    s.station_name,
    t.tariff_id,
    t.price_per_kwh AS tariff_price_per_kwh,
    t.session_fee AS tariff_session_fee,
    r.reserved_price_per_kwh,
    r.reserved_session_fee,
    r.start_at AS reservation_start_at,
    r.end_at AS reservation_end_at,
    cs.started_at,
    cs.ended_at,
    cs.initial_meter_kwh,
    cs.final_meter_kwh,
    cs.energy_kwh,
    cs.energy_charge,
    cs.session_fee,
    cs.total_amount,
    cs.session_status,
    cs.billed_at,
    CASE WHEN net_paid.session_id IS NULL THEN 'unpaid_or_refunded' ELSE 'paid' END AS net_payment_status,
    net_paid.paid_amount AS net_paid_amount,
    net_paid.paid_at AS net_paid_at
FROM Charging_Sessions cs
JOIN Reservations r
    ON r.reservation_id = cs.reservation_id
JOIN Users u
    ON u.user_id = r.user_id
JOIN Vehicles v
    ON v.vehicle_id = r.vehicle_id
JOIN Charging_Points cp
    ON cp.charging_point_id = r.charging_point_id
JOIN Stations s
    ON s.station_id = cp.station_id
JOIN Tariffs t
    ON t.tariff_id = r.tariff_id
LEFT JOIN (
    SELECT
        p.session_id,
        MAX(p.amount) AS paid_amount,
        MAX(p.paid_at) AS paid_at
    FROM Payments p
    WHERE p.payment_status = 'paid'
      AND NOT EXISTS (
          SELECT 1
          FROM Payments refund_p
          WHERE refund_p.session_id = p.session_id
            AND refund_p.payment_status = 'refunded'
      )
    GROUP BY p.session_id
) net_paid
    ON net_paid.session_id = cs.session_id;

CREATE OR REPLACE VIEW `vw_reservation_details` AS
SELECT
    r.reservation_id,
    r.user_id,
    u.full_name AS user_name,
    r.vehicle_id,
    v.registration_number,
    v.make AS vehicle_make,
    v.model AS vehicle_model,
    r.charging_point_id,
    cp.point_code,
    cp.connector_type,
    cp.power_kw,
    s.station_id,
    s.station_name,
    r.tariff_id,
    r.start_at,
    r.end_at,
    r.status AS reservation_status,
    r.reserved_price_per_kwh,
    r.reserved_session_fee,
    r.cancellation_reason,
    r.created_at,
    r.updated_at
FROM Reservations r
JOIN Users u
    ON u.user_id = r.user_id
JOIN Vehicles v
    ON v.vehicle_id = r.vehicle_id
JOIN Charging_Points cp
    ON cp.charging_point_id = r.charging_point_id
JOIN Stations s
    ON s.station_id = cp.station_id;

CREATE OR REPLACE VIEW `vw_monthly_station_revenue` AS
SELECT
    s.station_id,
    s.station_name,
    YEAR(net_paid.paid_at) AS revenue_year,
    MONTH(net_paid.paid_at) AS revenue_month,
    COUNT(DISTINCT net_paid.session_id) AS paid_session_count,
    COALESCE(SUM(net_paid.paid_amount), 0.00) AS monthly_revenue
FROM Stations s
JOIN Charging_Points cp
    ON cp.station_id = s.station_id
JOIN Reservations r
    ON r.charging_point_id = cp.charging_point_id
JOIN Charging_Sessions cs
    ON cs.reservation_id = r.reservation_id
JOIN (
    SELECT
        p.session_id,
        MAX(p.amount) AS paid_amount,
        MAX(p.paid_at) AS paid_at
    FROM Payments p
    WHERE p.payment_status = 'paid'
      AND NOT EXISTS (
          SELECT 1
          FROM Payments refund_p
          WHERE refund_p.session_id = p.session_id
            AND refund_p.payment_status = 'refunded'
      )
    GROUP BY p.session_id
) net_paid
    ON net_paid.session_id = cs.session_id
GROUP BY
    s.station_id,
    s.station_name,
    YEAR(net_paid.paid_at),
    MONTH(net_paid.paid_at);
