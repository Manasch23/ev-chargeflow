-- EV ChargeFlow - Milestone 3 integrity triggers
-- Run after 05_procedures.sql.

USE `ev_chargeflow`;

DROP TRIGGER IF EXISTS `trg_energy_readings_before_insert`;
DROP TRIGGER IF EXISTS `trg_energy_readings_before_update`;
DROP TRIGGER IF EXISTS `trg_charging_sessions_protect_billed_update`;

DELIMITER $$

/*
  Protects cumulative meter history for direct SQL inserts. The workflow
  procedure performs the same check before inserting, but this trigger also
  protects callers that bypass the procedure.
*/
CREATE TRIGGER `trg_energy_readings_before_insert`
BEFORE INSERT ON `Energy_Readings`
FOR EACH ROW
BEGIN
    DECLARE v_has_previous BOOLEAN DEFAULT TRUE;
    DECLARE v_latest_recorded_at DATETIME;
    DECLARE v_latest_meter_kwh DECIMAL(12,3);

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_has_previous = FALSE;

    IF NEW.recorded_at IS NULL OR NEW.meter_kwh IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy reading timestamp and meter are required';
    END IF;

    IF NEW.meter_kwh < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy meter reading cannot be negative';
    END IF;

    SELECT recorded_at, meter_kwh
      INTO v_latest_recorded_at, v_latest_meter_kwh
    FROM Energy_Readings
    WHERE session_id = NEW.session_id
    ORDER BY recorded_at DESC, reading_id DESC
    LIMIT 1;

    IF v_has_previous AND NEW.recorded_at <= v_latest_recorded_at THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy reading timestamp must be later than latest reading';
    END IF;

    IF v_has_previous AND NEW.meter_kwh < v_latest_meter_kwh THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy meter reading cannot decrease';
    END IF;
END$$

/* Meter readings are immutable history after insertion. */
CREATE TRIGGER `trg_energy_readings_before_update`
BEFORE UPDATE ON `Energy_Readings`
FOR EACH ROW
BEGIN
    IF NOT (NEW.session_id <=> OLD.session_id)
       OR NOT (NEW.recorded_at <=> OLD.recorded_at)
       OR NOT (NEW.meter_kwh <=> OLD.meter_kwh) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy reading sequence history cannot be edited';
    END IF;
END$$

/*
  Once a session is billed, its financial and reservation identity fields are
  immutable. The finalization procedure changes these fields while the old
  status is still in_progress, so this trigger does not block legitimate
  finalization but protects later direct UPDATE statements.
*/
CREATE TRIGGER `trg_charging_sessions_protect_billed_update`
BEFORE UPDATE ON `Charging_Sessions`
FOR EACH ROW
BEGIN
    IF OLD.session_status = 'billed'
       AND (
           NOT (NEW.energy_kwh <=> OLD.energy_kwh)
           OR NOT (NEW.energy_charge <=> OLD.energy_charge)
           OR NOT (NEW.session_fee <=> OLD.session_fee)
           OR NOT (NEW.total_amount <=> OLD.total_amount)
           OR NOT (NEW.reservation_id <=> OLD.reservation_id)
           OR NOT (NEW.initial_meter_kwh <=> OLD.initial_meter_kwh)
           OR NOT (NEW.final_meter_kwh <=> OLD.final_meter_kwh)
           OR NOT (NEW.billed_at <=> OLD.billed_at)
           OR NOT (NEW.session_status <=> OLD.session_status)
       ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Finalized billing fields cannot be changed';
    END IF;
END$$

DELIMITER ;
