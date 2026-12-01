-- EV ChargeFlow CNG extension
-- Adds demonstration CNG stations, dispensers, tariffs, and compatible
-- vehicle records without changing the validated table structure.
-- Includes Bengaluru, Hyderabad, and Chennai demonstration locations.
-- Run after 06_triggers.sql and before 08_views.sql when installing from scratch.
-- Safe to run repeatedly for the fixed demonstration IDs.
-- CNG reuses the generic schema with connector_type = 'CNG'. The existing
-- battery_capacity_kwh field stores a normalized capacity-equivalent value
-- for CNG demo vehicles, power_kw stores a normalized service-capacity value
-- for CNG dispensers, and tariff values use the existing tariff columns and
-- are displayed by the frontend as /unit.

USE `ev_chargeflow`;

START TRANSACTION;

INSERT INTO `Stations`
    (`station_id`, `station_name`, `address_line1`, `city`, `state_region`, `postal_code`, `latitude`, `longitude`, `operating_status`, `created_at`, `updated_at`)
VALUES
    (6, 'Bengaluru CNG GreenFuel', '45 Hosur Road', 'Bengaluru', 'Karnataka', '560068', 12.914100, 77.610100, 'active', '2026-09-01 08:00:00', '2026-09-01 08:00:00'),
    (7, 'Hyderabad CNG Mobility Hub', '18 Outer Ring Road', 'Hyderabad', 'Telangana', '500032', 17.421700, 78.382600, 'active', '2026-09-01 08:10:00', '2026-09-01 08:10:00')
ON DUPLICATE KEY UPDATE
    `station_name` = VALUES(`station_name`),
    `address_line1` = VALUES(`address_line1`),
    `city` = VALUES(`city`),
    `state_region` = VALUES(`state_region`),
    `postal_code` = VALUES(`postal_code`),
    `latitude` = VALUES(`latitude`),
    `longitude` = VALUES(`longitude`),
    `operating_status` = VALUES(`operating_status`);

-- Chennai CNG hubs (fixed IDs keep this migration repeatable).
INSERT INTO `Stations`
    (`station_id`, `station_name`, `address_line1`, `city`, `state_region`, `postal_code`, `latitude`, `longitude`, `operating_status`, `created_at`, `updated_at`)
VALUES
    (8, 'Chennai CNG Mobility Hub', '100 Mount Poonamallee High Road', 'Chennai', 'Tamil Nadu', '600056', 13.038000, 80.183000, 'active', '2026-09-01 08:20:00', '2026-09-01 08:20:00'),
    (9, 'Chennai South CNG Point', '22 Old Mahabalipuram Road', 'Chennai', 'Tamil Nadu', '600096', 12.949700, 80.229000, 'active', '2026-09-01 08:30:00', '2026-09-01 08:30:00')
ON DUPLICATE KEY UPDATE
    `station_name` = VALUES(`station_name`),
    `address_line1` = VALUES(`address_line1`),
    `city` = VALUES(`city`),
    `state_region` = VALUES(`state_region`),
    `postal_code` = VALUES(`postal_code`),
    `latitude` = VALUES(`latitude`),
    `longitude` = VALUES(`longitude`),
    `operating_status` = VALUES(`operating_status`);

INSERT INTO `Charging_Points`
    (`charging_point_id`, `station_id`, `point_code`, `connector_type`, `power_kw`, `point_status`, `created_at`, `updated_at`)
VALUES
    -- The existing schema requires a positive power_kw value. For CNG these
    -- are normalized demonstration service-capacity values, not EV charging
    -- power ratings; the UI renders them as CNG dispensers instead of kW.
    (16, 6, 'BG-CNG-01', 'CNG', 1.00, 'available', '2026-09-01 08:00:00', '2026-09-01 08:00:00'),
    (17, 6, 'BG-CNG-02', 'CNG', 1.00, 'available', '2026-09-01 08:01:00', '2026-09-01 08:01:00'),
    (18, 7, 'HY-CNG-01', 'CNG', 1.00, 'available', '2026-09-01 08:10:00', '2026-09-01 08:10:00'),
    (19, 7, 'HY-CNG-02', 'CNG', 1.00, 'available', '2026-09-01 08:11:00', '2026-09-01 08:11:00')
ON DUPLICATE KEY UPDATE
    `station_id` = VALUES(`station_id`),
    `point_code` = VALUES(`point_code`),
    `connector_type` = VALUES(`connector_type`),
    `power_kw` = VALUES(`power_kw`),
    `point_status` = VALUES(`point_status`);

INSERT INTO `Charging_Points`
    (`charging_point_id`, `station_id`, `point_code`, `connector_type`, `power_kw`, `point_status`, `created_at`, `updated_at`)
VALUES
    (20, 8, 'CH-CNG-01', 'CNG', 1.00, 'available', '2026-09-01 08:20:00', '2026-09-01 08:20:00'),
    (21, 8, 'CH-CNG-02', 'CNG', 1.00, 'available', '2026-09-01 08:21:00', '2026-09-01 08:21:00'),
    (22, 9, 'CS-CNG-01', 'CNG', 1.00, 'available', '2026-09-01 08:30:00', '2026-09-01 08:30:00'),
    (23, 9, 'CS-CNG-02', 'CNG', 1.00, 'available', '2026-09-01 08:31:00', '2026-09-01 08:31:00')
ON DUPLICATE KEY UPDATE
    `station_id` = VALUES(`station_id`),
    `point_code` = VALUES(`point_code`),
    `connector_type` = VALUES(`connector_type`),
    `power_kw` = VALUES(`power_kw`),
    `point_status` = VALUES(`point_status`);

-- The validated schema stores tariffs as price_per_kwh. For CNG this is a
-- normalized demonstration price per service unit, and the frontend labels
-- it /unit rather than presenting it as an EV electricity tariff.
INSERT INTO `Tariffs`
    (`tariff_id`, `station_id`, `connector_type`, `price_per_kwh`, `session_fee`, `valid_from`, `valid_to`, `tariff_status`, `created_at`, `updated_at`)
VALUES
    (14, 6, 'CNG', 0.0950, 0.50, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:00:00', '2026-09-01 08:00:00'),
    (15, 6, 'CNG', 0.0900, 0.75, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:05:00', '2026-09-01 08:05:00'),
    (16, 7, 'CNG', 0.1000, 0.50, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:10:00', '2026-09-01 08:10:00'),
    (17, 7, 'CNG', 0.0925, 0.75, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:15:00', '2026-09-01 08:15:00')
ON DUPLICATE KEY UPDATE
    `station_id` = VALUES(`station_id`),
    `connector_type` = VALUES(`connector_type`),
    `price_per_kwh` = VALUES(`price_per_kwh`),
    `session_fee` = VALUES(`session_fee`),
    `valid_from` = VALUES(`valid_from`),
    `valid_to` = VALUES(`valid_to`),
    `tariff_status` = VALUES(`tariff_status`);

INSERT INTO `Tariffs`
    (`tariff_id`, `station_id`, `connector_type`, `price_per_kwh`, `session_fee`, `valid_from`, `valid_to`, `tariff_status`, `created_at`, `updated_at`)
VALUES
    (18, 8, 'CNG', 0.0880, 0.50, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:20:00', '2026-09-01 08:20:00'),
    (19, 8, 'CNG', 0.0825, 0.75, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:25:00', '2026-09-01 08:25:00'),
    (20, 9, 'CNG', 0.0910, 0.50, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:30:00', '2026-09-01 08:30:00'),
    (21, 9, 'CNG', 0.0865, 0.75, '2026-09-01 00:00:00', NULL, 'active', '2026-09-01 08:35:00', '2026-09-01 08:35:00')
ON DUPLICATE KEY UPDATE
    `station_id` = VALUES(`station_id`),
    `connector_type` = VALUES(`connector_type`),
    `price_per_kwh` = VALUES(`price_per_kwh`),
    `session_fee` = VALUES(`session_fee`),
    `valid_from` = VALUES(`valid_from`),
    `valid_to` = VALUES(`valid_to`),
    `tariff_status` = VALUES(`tariff_status`);

-- The existing schema names this numeric field battery_capacity_kwh. For these
-- demonstration CNG records it stores a normalized energy-equivalent capacity
-- so the existing positive DECIMAL constraint and vehicle workflow remain intact.
INSERT INTO `Vehicles`
    (`vehicle_id`, `user_id`, `registration_number`, `make`, `model`, `connector_type`, `battery_capacity_kwh`, `status`, `created_at`, `updated_at`)
VALUES
    (19, 1, 'KA01CNG001', 'Tata', 'Punch iCNG', 'CNG', 30.00, 'active', '2026-09-01 09:00:00', '2026-09-01 09:00:00'),
    (20, 2, 'KA02CNG002', 'Maruti Suzuki', 'Grand Vitara CNG', 'CNG', 32.00, 'active', '2026-09-01 09:05:00', '2026-09-01 09:05:00'),
    (21, 3, 'TS03CNG003', 'Hyundai', 'Exter CNG', 'CNG', 28.00, 'active', '2026-09-01 09:10:00', '2026-09-01 09:10:00'),
    (22, 4, 'TS04CNG004', 'Toyota', 'Urban Cruiser Hyryder CNG', 'CNG', 35.00, 'active', '2026-09-01 09:15:00', '2026-09-01 09:15:00')
ON DUPLICATE KEY UPDATE
    `user_id` = VALUES(`user_id`),
    `registration_number` = VALUES(`registration_number`),
    `make` = VALUES(`make`),
    `model` = VALUES(`model`),
    `connector_type` = VALUES(`connector_type`),
    `battery_capacity_kwh` = VALUES(`battery_capacity_kwh`),
    `status` = VALUES(`status`);

INSERT INTO `Vehicles`
    (`vehicle_id`, `user_id`, `registration_number`, `make`, `model`, `connector_type`, `battery_capacity_kwh`, `status`, `created_at`, `updated_at`)
VALUES
    (23, 5, 'TN01CNG005', 'Tata', 'Altroz iCNG', 'CNG', 30.00, 'active', '2026-09-01 09:20:00', '2026-09-01 09:20:00'),
    (24, 6, 'TN02CNG006', 'Maruti Suzuki', 'Brezza CNG', 'CNG', 32.00, 'active', '2026-09-01 09:25:00', '2026-09-01 09:25:00'),
    (25, 7, 'TN03CNG007', 'Hyundai', 'Grand i10 Nios CNG', 'CNG', 28.00, 'active', '2026-09-01 09:30:00', '2026-09-01 09:30:00'),
    (26, 8, 'TN04CNG008', 'Toyota', 'Glanza CNG', 'CNG', 35.00, 'active', '2026-09-01 09:35:00', '2026-09-01 09:35:00')
ON DUPLICATE KEY UPDATE
    `user_id` = VALUES(`user_id`),
    `registration_number` = VALUES(`registration_number`),
    `make` = VALUES(`make`),
    `model` = VALUES(`model`),
    `connector_type` = VALUES(`connector_type`),
    `battery_capacity_kwh` = VALUES(`battery_capacity_kwh`),
    `status` = VALUES(`status`);

COMMIT;
