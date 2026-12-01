-- EV ChargeFlow - Milestone 2 supporting indexes
-- Run after 01_schema.sql.

USE `ev_chargeflow`;

-- Supports station search by city and operating state, with stable name ordering.
CREATE INDEX `idx_stations_city_status_name`
    ON `Stations` (`city`, `operating_status`, `station_name`);

-- Supports station detail pages and availability filters by connector/status.
CREATE INDEX `idx_charging_points_station_status_connector`
    ON `Charging_Points` (`station_id`, `point_status`, `connector_type`);

-- Supports tariff selection by station, connector, state, and validity start.
CREATE INDEX `idx_tariffs_station_connector_validity`
    ON `Tariffs` (`station_id`, `connector_type`, `tariff_status`, `valid_from`, `valid_to`);

-- Supports point availability and overlap checks for requested time intervals.
CREATE INDEX `idx_reservations_point_time_status`
    ON `Reservations` (`charging_point_id`, `start_at`, `end_at`, `status`);

-- Supports vehicle conflict checks and a user's vehicle booking timeline.
CREATE INDEX `idx_reservations_vehicle_time_status`
    ON `Reservations` (`vehicle_id`, `start_at`, `end_at`, `status`);

-- Supports customer reservation history and status filtering.
CREATE INDEX `idx_reservations_user_history`
    ON `Reservations` (`user_id`, `created_at`, `status`);

-- Supports maintenance-window exclusion checks for a charging point.
CREATE INDEX `idx_maintenance_point_time_status`
    ON `Maintenance` (`charging_point_id`, `starts_at`, `ends_at`, `status`);

-- Supports session lookup by lifecycle state and reservation reference.
-- The unique reservation key already supports direct reservation lookup.
CREATE INDEX `idx_sessions_status_reservation`
    ON `Charging_Sessions` (`session_status`, `reservation_id`);

-- Supports payment history per session and payment-state filtering.
CREATE INDEX `idx_payments_session_status`
    ON `Payments` (`session_id`, `payment_status`);

-- Supports revenue/payment reports grouped by status and payment date.
CREATE INDEX `idx_payments_status_paid_at`
    ON `Payments` (`payment_status`, `paid_at`);

-- Energy_Readings already has the required (session_id, recorded_at)
-- access path through uk_energy_readings_session_recorded in 01_schema.sql.
