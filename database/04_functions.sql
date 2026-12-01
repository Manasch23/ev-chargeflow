-- EV ChargeFlow - Milestone 3 deterministic functions
-- Run after 01_schema.sql, 02_indexes.sql, and 03_seed_data.sql.

USE `ev_chargeflow`;

DROP FUNCTION IF EXISTS `fn_calculate_bill`;

DELIMITER $$

/*
  Calculates the final two-decimal bill for a charging session.
  All arguments are DECIMAL so money and energy calculations do not use
  floating-point arithmetic. Invalid NULL or negative inputs are rejected
  with a business-rule error instead of producing a misleading bill.
*/
CREATE FUNCTION `fn_calculate_bill` (
    p_energy_kwh DECIMAL(12,3),
    p_price_per_kwh DECIMAL(10,4),
    p_session_fee DECIMAL(10,2)
)
RETURNS DECIMAL(12,2)
DETERMINISTIC
NO SQL
SQL SECURITY INVOKER
BEGIN
    IF p_energy_kwh IS NULL
       OR p_price_per_kwh IS NULL
       OR p_session_fee IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bill inputs cannot be NULL';
    END IF;

    IF p_energy_kwh < 0
       OR p_price_per_kwh < 0
       OR p_session_fee < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bill inputs cannot be negative';
    END IF;

    RETURN ROUND(
        p_energy_kwh * p_price_per_kwh + p_session_fee,
        2
    );
END$$

DELIMITER ;
