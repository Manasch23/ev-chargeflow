-- EV ChargeFlow - Milestone 3 transactional SQL workflows
-- Run after 04_functions.sql.

USE `ev_chargeflow`;

DROP PROCEDURE IF EXISTS `sp_create_reservation`;
DROP PROCEDURE IF EXISTS `sp_cancel_reservation`;
DROP PROCEDURE IF EXISTS `sp_schedule_maintenance`;
DROP PROCEDURE IF EXISTS `sp_start_charging_session`;
DROP PROCEDURE IF EXISTS `sp_record_energy_reading`;
DROP PROCEDURE IF EXISTS `sp_finalize_charging_session`;
DROP PROCEDURE IF EXISTS `sp_record_payment`;

DELIMITER $$

/*
  Creates a reservation under one transaction.

  Lock order: user -> vehicle -> charging point -> station -> tariff.
  Every reservation request uses this order. The vehicle row serializes
  same-vehicle requests and the charging-point row serializes same-point
  requests before conflict checks, preventing concurrent double bookings.
*/
CREATE PROCEDURE `sp_create_reservation` (
    IN p_user_id BIGINT UNSIGNED,
    IN p_vehicle_id BIGINT UNSIGNED,
    IN p_charging_point_id BIGINT UNSIGNED,
    IN p_tariff_id BIGINT UNSIGNED,
    IN p_start_at DATETIME,
    IN p_end_at DATETIME
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_conflict_count INT DEFAULT 0;
    DECLARE v_user_status VARCHAR(20);
    DECLARE v_vehicle_owner_id BIGINT UNSIGNED;
    DECLARE v_vehicle_status VARCHAR(20);
    DECLARE v_vehicle_connector VARCHAR(30);
    DECLARE v_point_station_id BIGINT UNSIGNED;
    DECLARE v_point_connector VARCHAR(30);
    DECLARE v_point_status VARCHAR(20);
    DECLARE v_station_status VARCHAR(30);
    DECLARE v_tariff_station_id BIGINT UNSIGNED;
    DECLARE v_tariff_connector VARCHAR(30);
    DECLARE v_tariff_price DECIMAL(10,4);
    DECLARE v_tariff_session_fee DECIMAL(10,2);
    DECLARE v_tariff_valid_from DATETIME;
    DECLARE v_tariff_valid_to DATETIME;
    DECLARE v_tariff_status VARCHAR(20);
    DECLARE v_new_reservation_id BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_user_id IS NULL
       OR p_vehicle_id IS NULL
       OR p_charging_point_id IS NULL
       OR p_tariff_id IS NULL
       OR p_start_at IS NULL
       OR p_end_at IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation inputs cannot be NULL';
    END IF;

    IF p_end_at <= p_start_at THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation end must be after start';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Users
    WHERE user_id = p_user_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation user does not exist';
    END IF;

    SELECT status INTO v_user_status
    FROM Users
    WHERE user_id = p_user_id
    FOR UPDATE;
    IF v_user_status <> 'active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation user is not active';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Vehicles
    WHERE vehicle_id = p_vehicle_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation vehicle does not exist';
    END IF;

    SELECT user_id, status, connector_type
      INTO v_vehicle_owner_id, v_vehicle_status, v_vehicle_connector
    FROM Vehicles
    WHERE vehicle_id = p_vehicle_id
    FOR UPDATE;
    IF v_vehicle_status <> 'active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation vehicle is not active';
    END IF;
    IF v_vehicle_owner_id <> p_user_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vehicle does not belong to reservation user';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Charging_Points
    WHERE charging_point_id = p_charging_point_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging point does not exist';
    END IF;

    SELECT station_id, connector_type, point_status
      INTO v_point_station_id, v_point_connector, v_point_status
    FROM Charging_Points
    WHERE charging_point_id = p_charging_point_id
    FOR UPDATE;
    IF v_point_status <> 'available' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging point is not available';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Stations
    WHERE station_id = v_point_station_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging point station does not exist';
    END IF;

    SELECT operating_status INTO v_station_status
    FROM Stations
    WHERE station_id = v_point_station_id
    FOR UPDATE;
    IF v_station_status <> 'active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging station is not active';
    END IF;

    IF v_vehicle_connector <> v_point_connector THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vehicle and charging point connectors do not match';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Tariffs
    WHERE tariff_id = p_tariff_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tariff does not exist';
    END IF;

    SELECT station_id, connector_type, price_per_kwh, session_fee,
           valid_from, valid_to, tariff_status
      INTO v_tariff_station_id, v_tariff_connector, v_tariff_price,
           v_tariff_session_fee, v_tariff_valid_from, v_tariff_valid_to,
           v_tariff_status
    FROM Tariffs
    WHERE tariff_id = p_tariff_id
    FOR UPDATE;

    IF v_tariff_station_id <> v_point_station_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tariff does not belong to charging station';
    END IF;
    IF v_tariff_connector <> v_point_connector THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tariff connector does not match charging point';
    END IF;
    IF v_tariff_status <> 'active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tariff is not active';
    END IF;
    IF v_tariff_valid_from > p_start_at
       OR (v_tariff_valid_to IS NOT NULL AND p_end_at > v_tariff_valid_to) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tariff is not valid for requested interval';
    END IF;

    SELECT COUNT(*) INTO v_conflict_count
    FROM Reservations
    WHERE charging_point_id = p_charging_point_id
      AND status IN ('pending', 'confirmed', 'active')
      AND start_at < p_end_at
      AND end_at > p_start_at;
    IF v_conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging point reservation overlaps existing reservation';
    END IF;

    SELECT COUNT(*) INTO v_conflict_count
    FROM Reservations
    WHERE vehicle_id = p_vehicle_id
      AND status IN ('pending', 'confirmed', 'active')
      AND start_at < p_end_at
      AND end_at > p_start_at;
    IF v_conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vehicle reservation overlaps existing reservation';
    END IF;

    SELECT COUNT(*) INTO v_conflict_count
    FROM Maintenance
    WHERE charging_point_id = p_charging_point_id
      AND status IN ('scheduled', 'in_progress')
      AND starts_at < p_end_at
      AND ends_at > p_start_at;
    IF v_conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation overlaps charging point maintenance';
    END IF;

    INSERT INTO Reservations (
        user_id,
        vehicle_id,
        charging_point_id,
        tariff_id,
        start_at,
        end_at,
        status,
        reserved_price_per_kwh,
        reserved_session_fee
    ) VALUES (
        p_user_id,
        p_vehicle_id,
        p_charging_point_id,
        p_tariff_id,
        p_start_at,
        p_end_at,
        'confirmed',
        v_tariff_price,
        v_tariff_session_fee
    );

    SET v_new_reservation_id = LAST_INSERT_ID();

    COMMIT;

    SELECT v_new_reservation_id AS reservation_id;
END$$

/* Cancels only a pending or confirmed reservation and preserves its history. */
CREATE PROCEDURE `sp_cancel_reservation` (
    IN p_reservation_id BIGINT UNSIGNED,
    IN p_cancellation_reason VARCHAR(255)
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_status VARCHAR(20);
    DECLARE v_session_count INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT COUNT(*) INTO v_exists
    FROM Reservations
    WHERE reservation_id = p_reservation_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation to cancel does not exist';
    END IF;

    SELECT status INTO v_status
    FROM Reservations
    WHERE reservation_id = p_reservation_id
    FOR UPDATE;

    IF v_status = 'completed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Completed reservations cannot be cancelled';
    END IF;

    IF v_status = 'active' THEN
        SELECT COUNT(*) INTO v_session_count
        FROM Charging_Sessions
        WHERE reservation_id = p_reservation_id
          AND session_status IN ('in_progress', 'completed', 'billed');
        IF v_session_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Active charging session cannot be cancelled';
        END IF;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Active reservation cannot be cancelled';
    END IF;

    IF v_status NOT IN ('pending', 'confirmed') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation is not cancellable in its current status';
    END IF;

    UPDATE Reservations
    SET status = 'cancelled',
        cancellation_reason = COALESCE(NULLIF(p_cancellation_reason, ''), 'Cancelled by workflow'),
        updated_at = CURRENT_TIMESTAMP
    WHERE reservation_id = p_reservation_id;

    COMMIT;

    SELECT p_reservation_id AS reservation_id, 'cancelled' AS status;
END$$

/*
  Schedules maintenance while holding the charging-point row. This uses the
  same point lock as reservation creation, so a reservation and maintenance
  request cannot both pass their conflict checks concurrently.
*/
CREATE PROCEDURE `sp_schedule_maintenance` (
    IN p_charging_point_id BIGINT UNSIGNED,
    IN p_maintenance_type VARCHAR(20),
    IN p_starts_at DATETIME,
    IN p_ends_at DATETIME,
    IN p_notes VARCHAR(500)
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_conflict_count INT DEFAULT 0;
    DECLARE v_locked_point_id BIGINT UNSIGNED;
    DECLARE v_new_maintenance_id BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_charging_point_id IS NULL
       OR p_maintenance_type IS NULL
       OR p_starts_at IS NULL
       OR p_ends_at IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Maintenance inputs cannot be NULL';
    END IF;

    IF p_ends_at <= p_starts_at THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Maintenance end must be after start';
    END IF;

    IF p_maintenance_type NOT IN ('preventive', 'corrective', 'inspection') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid maintenance type';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Charging_Points
    WHERE charging_point_id = p_charging_point_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Maintenance charging point does not exist';
    END IF;

    SELECT charging_point_id INTO v_locked_point_id
    FROM Charging_Points
    WHERE charging_point_id = p_charging_point_id
    FOR UPDATE;

    SELECT COUNT(*) INTO v_conflict_count
    FROM Reservations
    WHERE charging_point_id = p_charging_point_id
      AND status IN ('pending', 'confirmed', 'active')
      AND start_at < p_ends_at
      AND end_at > p_starts_at;
    IF v_conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Maintenance overlaps active reservation';
    END IF;

    SELECT COUNT(*) INTO v_conflict_count
    FROM Maintenance
    WHERE charging_point_id = p_charging_point_id
      AND status IN ('scheduled', 'in_progress')
      AND starts_at < p_ends_at
      AND ends_at > p_starts_at;
    IF v_conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Maintenance overlaps existing maintenance';
    END IF;

    INSERT INTO Maintenance (
        charging_point_id,
        maintenance_type,
        starts_at,
        ends_at,
        status,
        notes
    ) VALUES (
        p_charging_point_id,
        p_maintenance_type,
        p_starts_at,
        p_ends_at,
        'scheduled',
        p_notes
    );

    SET v_new_maintenance_id = LAST_INSERT_ID();

    COMMIT;

    SELECT v_new_maintenance_id AS maintenance_id;
END$$

/* Starts one session and records its initial cumulative meter reading. */
CREATE PROCEDURE `sp_start_charging_session` (
    IN p_reservation_id BIGINT UNSIGNED,
    IN p_initial_meter_kwh DECIMAL(12,3)
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_status VARCHAR(20);
    DECLARE v_existing_session_count INT DEFAULT 0;
    DECLARE v_reserved_session_fee DECIMAL(10,2);
    DECLARE v_started_at DATETIME;
    DECLARE v_new_session_id BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_initial_meter_kwh IS NULL OR p_initial_meter_kwh < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Initial meter reading must be nonnegative';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Reservations
    WHERE reservation_id = p_reservation_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Session reservation does not exist';
    END IF;

    SELECT status, reserved_session_fee
      INTO v_status, v_reserved_session_fee
    FROM Reservations
    WHERE reservation_id = p_reservation_id
    FOR UPDATE;

    IF v_status NOT IN ('confirmed', 'active') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation is not ready for charging';
    END IF;

    SELECT COUNT(*) INTO v_existing_session_count
    FROM Charging_Sessions
    WHERE reservation_id = p_reservation_id;
    IF v_existing_session_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging session already exists for reservation';
    END IF;

    SET v_started_at = CURRENT_TIMESTAMP;

    INSERT INTO Charging_Sessions (
        reservation_id,
        started_at,
        initial_meter_kwh,
        session_fee,
        session_status
    ) VALUES (
        p_reservation_id,
        v_started_at,
        p_initial_meter_kwh,
        v_reserved_session_fee,
        'in_progress'
    );

    SET v_new_session_id = LAST_INSERT_ID();

    INSERT INTO Energy_Readings (
        session_id,
        recorded_at,
        meter_kwh,
        source,
        created_at
    ) VALUES (
        v_new_session_id,
        v_started_at,
        p_initial_meter_kwh,
        'manual',
        v_started_at
    );

    UPDATE Reservations
    SET status = 'active',
        updated_at = CURRENT_TIMESTAMP
    WHERE reservation_id = p_reservation_id;

    COMMIT;

    SELECT v_new_session_id AS session_id;
END$$

/* Adds a strictly later, non-decreasing cumulative meter reading. */
CREATE PROCEDURE `sp_record_energy_reading` (
    IN p_session_id BIGINT UNSIGNED,
    IN p_recorded_at DATETIME,
    IN p_meter_kwh DECIMAL(12,3)
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_session_status VARCHAR(20);
    DECLARE v_reading_count INT DEFAULT 0;
    DECLARE v_latest_recorded_at DATETIME;
    DECLARE v_latest_meter_kwh DECIMAL(12,3);
    DECLARE v_new_reading_id BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_session_id IS NULL OR p_recorded_at IS NULL OR p_meter_kwh IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy reading inputs cannot be NULL';
    END IF;
    IF p_meter_kwh < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy meter reading cannot be negative';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Charging_Sessions
    WHERE session_id = p_session_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy reading session does not exist';
    END IF;

    SELECT session_status INTO v_session_status
    FROM Charging_Sessions
    WHERE session_id = p_session_id
    FOR UPDATE;
    IF v_session_status <> 'in_progress' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy readings require an in-progress session';
    END IF;

    SELECT COUNT(*) INTO v_reading_count
    FROM Energy_Readings
    WHERE session_id = p_session_id;
    IF v_reading_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Session has no initial energy reading';
    END IF;

    SELECT recorded_at, meter_kwh
      INTO v_latest_recorded_at, v_latest_meter_kwh
    FROM Energy_Readings
    WHERE session_id = p_session_id
    ORDER BY recorded_at DESC, reading_id DESC
    LIMIT 1;

    IF p_recorded_at <= v_latest_recorded_at THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy reading timestamp must increase';
    END IF;
    IF p_meter_kwh < v_latest_meter_kwh THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy meter reading cannot decrease';
    END IF;

    INSERT INTO Energy_Readings (
        session_id,
        recorded_at,
        meter_kwh,
        source
    ) VALUES (
        p_session_id,
        p_recorded_at,
        p_meter_kwh,
        'manual'
    );

    SET v_new_reading_id = LAST_INSERT_ID();

    COMMIT;

    SELECT v_new_reading_id AS reading_id;
END$$

/* Finalizes one in-progress session from its latest cumulative meter value. */
CREATE PROCEDURE `sp_finalize_charging_session` (
    IN p_session_id BIGINT UNSIGNED
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_reservation_id BIGINT UNSIGNED;
    DECLARE v_session_status VARCHAR(20);
    DECLARE v_initial_meter_kwh DECIMAL(12,3);
    DECLARE v_reserved_price_per_kwh DECIMAL(10,4);
    DECLARE v_reserved_session_fee DECIMAL(10,2);
    DECLARE v_final_recorded_at DATETIME;
    DECLARE v_final_meter_kwh DECIMAL(12,3);
    DECLARE v_energy_kwh DECIMAL(12,3);
    DECLARE v_energy_charge DECIMAL(12,2);
    DECLARE v_total_amount DECIMAL(12,2);
    DECLARE v_reading_count INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT COUNT(*) INTO v_exists
    FROM Charging_Sessions
    WHERE session_id = p_session_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging session to finalize does not exist';
    END IF;

    SELECT reservation_id, session_status, initial_meter_kwh
      INTO v_reservation_id, v_session_status, v_initial_meter_kwh
    FROM Charging_Sessions
    WHERE session_id = p_session_id
    FOR UPDATE;

    IF v_session_status <> 'in_progress' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only in-progress sessions can be finalized';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Reservations
    WHERE reservation_id = v_reservation_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging session reservation does not exist';
    END IF;

    SELECT reserved_price_per_kwh, reserved_session_fee
      INTO v_reserved_price_per_kwh, v_reserved_session_fee
    FROM Reservations
    WHERE reservation_id = v_reservation_id
    FOR UPDATE;

    SELECT COUNT(*) INTO v_reading_count
    FROM Energy_Readings
    WHERE session_id = p_session_id;
    IF v_reading_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot finalize without energy readings';
    END IF;

    SELECT recorded_at, meter_kwh
      INTO v_final_recorded_at, v_final_meter_kwh
    FROM Energy_Readings
    WHERE session_id = p_session_id
    ORDER BY recorded_at DESC, reading_id DESC
    LIMIT 1;

    SET v_energy_kwh = v_final_meter_kwh - v_initial_meter_kwh;
    IF v_energy_kwh < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Final meter reading is below initial reading';
    END IF;

    SET v_energy_charge = ROUND(
        v_energy_kwh * v_reserved_price_per_kwh,
        2
    );
    SET v_total_amount = fn_calculate_bill(
        v_energy_kwh,
        v_reserved_price_per_kwh,
        v_reserved_session_fee
    );

    UPDATE Charging_Sessions
    SET ended_at = v_final_recorded_at,
        final_meter_kwh = v_final_meter_kwh,
        energy_kwh = v_energy_kwh,
        energy_charge = v_energy_charge,
        session_fee = v_reserved_session_fee,
        total_amount = v_total_amount,
        session_status = 'billed',
        billed_at = CURRENT_TIMESTAMP,
        updated_at = CURRENT_TIMESTAMP
    WHERE session_id = p_session_id;

    UPDATE Reservations
    SET status = 'completed',
        updated_at = CURRENT_TIMESTAMP
    WHERE reservation_id = v_reservation_id;

    COMMIT;

    SELECT p_session_id AS session_id,
           v_energy_kwh AS energy_kwh,
           v_energy_charge AS energy_charge,
           v_reserved_session_fee AS session_fee,
           v_total_amount AS total_amount;
END$$

/* Records one payment attempt while enforcing amount and idempotency rules. */
CREATE PROCEDURE `sp_record_payment` (
    IN p_session_id BIGINT UNSIGNED,
    IN p_amount DECIMAL(12,2),
    IN p_payment_method VARCHAR(20),
    IN p_payment_status VARCHAR(20),
    IN p_idempotency_key VARCHAR(64),
    IN p_provider_reference VARCHAR(100)
)
proc: BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_session_status VARCHAR(20);
    DECLARE v_total_amount DECIMAL(12,2);
    DECLARE v_existing_payment_id BIGINT UNSIGNED;
    DECLARE v_existing_session_id BIGINT UNSIGNED;
    DECLARE v_existing_amount DECIMAL(12,2);
    DECLARE v_existing_method VARCHAR(20);
    DECLARE v_existing_status VARCHAR(20);
    DECLARE v_existing_idempotency_key VARCHAR(64);
    DECLARE v_existing_provider_reference VARCHAR(100);
    DECLARE v_paid_count INT DEFAULT 0;
    DECLARE v_refunded_count INT DEFAULT 0;
    DECLARE v_new_payment_id BIGINT UNSIGNED;
    DECLARE v_paid_at DATETIME;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_session_id IS NULL
       OR p_amount IS NULL
       OR p_payment_method IS NULL
       OR p_payment_status IS NULL
       OR p_idempotency_key IS NULL
       OR p_idempotency_key = '' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment inputs are incomplete';
    END IF;
    IF p_amount <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment amount must be positive';
    END IF;
    IF p_payment_method NOT IN ('card', 'upi', 'cash', 'wallet', 'other') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid payment method';
    END IF;
    IF p_payment_status NOT IN ('pending', 'authorized', 'paid', 'failed', 'refunded') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid payment status';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Charging_Sessions
    WHERE session_id = p_session_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment session does not exist';
    END IF;

    SELECT session_status, total_amount
      INTO v_session_status, v_total_amount
    FROM Charging_Sessions
    WHERE session_id = p_session_id
    FOR UPDATE;
    IF v_session_status <> 'billed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payments require a billed session';
    END IF;
    IF p_amount <> v_total_amount THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment amount does not match finalized bill';
    END IF;

    SELECT COUNT(*) INTO v_exists
    FROM Payments
    WHERE idempotency_key = p_idempotency_key;
    IF v_exists > 0 THEN
        SELECT payment_id, session_id, amount, payment_method,
               payment_status, idempotency_key, provider_reference
          INTO v_existing_payment_id, v_existing_session_id,
               v_existing_amount, v_existing_method, v_existing_status,
               v_existing_idempotency_key, v_existing_provider_reference
        FROM Payments
        WHERE idempotency_key = p_idempotency_key
        FOR UPDATE;

        IF v_existing_session_id = p_session_id
           AND v_existing_amount = p_amount
           AND v_existing_method = p_payment_method
           AND v_existing_status = p_payment_status
           AND v_existing_idempotency_key = p_idempotency_key
           AND (v_existing_provider_reference <=> p_provider_reference) THEN
            COMMIT;
            SELECT v_existing_payment_id AS payment_id,
                   v_existing_status AS payment_status,
                   'idempotent replay' AS result;
            LEAVE proc;
        END IF;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Idempotency key was used for a different payment';
    END IF;

    SELECT COUNT(*) INTO v_paid_count
    FROM Payments
    WHERE session_id = p_session_id
      AND payment_status = 'paid';
    IF p_payment_status = 'paid' AND v_paid_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Successful payment already exists for session';
    END IF;

    IF p_payment_status = 'refunded' THEN
        SELECT COUNT(*) INTO v_refunded_count
        FROM Payments
        WHERE session_id = p_session_id
          AND payment_status = 'refunded';
        IF v_refunded_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Session payment has already been refunded';
        END IF;
        IF v_paid_count = 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'A refund requires a prior successful payment';
        END IF;
    END IF;

    SET v_paid_at = CASE
        WHEN p_payment_status IN ('paid', 'refunded') THEN CURRENT_TIMESTAMP
        ELSE NULL
    END;

    INSERT INTO Payments (
        session_id,
        amount,
        payment_method,
        payment_status,
        idempotency_key,
        provider_reference,
        paid_at
    ) VALUES (
        p_session_id,
        p_amount,
        p_payment_method,
        p_payment_status,
        p_idempotency_key,
        p_provider_reference,
        v_paid_at
    );

    SET v_new_payment_id = LAST_INSERT_ID();

    COMMIT;

    SELECT v_new_payment_id AS payment_id,
           p_payment_status AS payment_status,
           'created' AS result;
END$$

DELIMITER ;
