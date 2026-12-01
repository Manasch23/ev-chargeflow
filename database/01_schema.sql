-- EV ChargeFlow - Milestone 2 schema
-- MySQL 8.0+

CREATE DATABASE IF NOT EXISTS `ev_chargeflow`
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE `ev_chargeflow`;

SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS `Users` (
    `user_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `full_name` VARCHAR(120) NOT NULL,
    `email` VARCHAR(255) NOT NULL,
    `password_hash` VARCHAR(255) NOT NULL,
    `phone` VARCHAR(30) NULL,
    `role` ENUM('customer', 'operator', 'administrator') NOT NULL DEFAULT 'customer',
    `status` ENUM('active', 'suspended', 'deleted') NOT NULL DEFAULT 'active',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`user_id`),
    UNIQUE KEY `uk_users_email` (`email`)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Vehicles` (
    `vehicle_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `registration_number` VARCHAR(32) NOT NULL,
    `make` VARCHAR(80) NOT NULL,
    `model` VARCHAR(80) NOT NULL,
    `connector_type` VARCHAR(30) NOT NULL,
    `battery_capacity_kwh` DECIMAL(8,2) NOT NULL,
    `status` ENUM('active', 'inactive') NOT NULL DEFAULT 'active',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`vehicle_id`),
    UNIQUE KEY `uk_vehicles_registration_number` (`registration_number`),
    CONSTRAINT `fk_vehicles_user`
        FOREIGN KEY (`user_id`) REFERENCES `Users` (`user_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_vehicles_battery_capacity`
        CHECK (`battery_capacity_kwh` > 0)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Stations` (
    `station_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `station_name` VARCHAR(150) NOT NULL,
    `address_line1` VARCHAR(200) NOT NULL,
    `city` VARCHAR(100) NOT NULL,
    `state_region` VARCHAR(100) NULL,
    `postal_code` VARCHAR(20) NULL,
    `latitude` DECIMAL(9,6) NULL,
    `longitude` DECIMAL(9,6) NULL,
    `operating_status` ENUM('active', 'inactive', 'under_maintenance') NOT NULL DEFAULT 'active',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`station_id`),
    CONSTRAINT `chk_stations_latitude`
        CHECK (`latitude` IS NULL OR `latitude` BETWEEN -90.000000 AND 90.000000),
    CONSTRAINT `chk_stations_longitude`
        CHECK (`longitude` IS NULL OR `longitude` BETWEEN -180.000000 AND 180.000000)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Charging_Points` (
    `charging_point_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `station_id` BIGINT UNSIGNED NOT NULL,
    `point_code` VARCHAR(30) NOT NULL,
    `connector_type` VARCHAR(30) NOT NULL,
    `power_kw` DECIMAL(8,2) NOT NULL,
    `point_status` ENUM('available', 'offline', 'maintenance') NOT NULL DEFAULT 'available',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`charging_point_id`),
    UNIQUE KEY `uk_charging_points_station_code` (`station_id`, `point_code`),
    CONSTRAINT `fk_charging_points_station`
        FOREIGN KEY (`station_id`) REFERENCES `Stations` (`station_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_charging_points_power`
        CHECK (`power_kw` > 0)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Tariffs` (
    `tariff_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `station_id` BIGINT UNSIGNED NOT NULL,
    `connector_type` VARCHAR(30) NOT NULL,
    `price_per_kwh` DECIMAL(10,4) NOT NULL,
    `session_fee` DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    `valid_from` DATETIME NOT NULL,
    `valid_to` DATETIME NULL,
    `tariff_status` ENUM('draft', 'active', 'expired') NOT NULL DEFAULT 'draft',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`tariff_id`),
    CONSTRAINT `fk_tariffs_station`
        FOREIGN KEY (`station_id`) REFERENCES `Stations` (`station_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_tariffs_price`
        CHECK (`price_per_kwh` >= 0),
    CONSTRAINT `chk_tariffs_session_fee`
        CHECK (`session_fee` >= 0),
    CONSTRAINT `chk_tariffs_validity`
        CHECK (`valid_to` IS NULL OR `valid_to` > `valid_from`)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Reservations` (
    `reservation_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `vehicle_id` BIGINT UNSIGNED NOT NULL,
    `charging_point_id` BIGINT UNSIGNED NOT NULL,
    `tariff_id` BIGINT UNSIGNED NOT NULL,
    `start_at` DATETIME NOT NULL,
    `end_at` DATETIME NOT NULL,
    `status` ENUM('pending', 'confirmed', 'active', 'completed', 'cancelled', 'no_show', 'expired') NOT NULL DEFAULT 'confirmed',
    `reserved_price_per_kwh` DECIMAL(10,4) NOT NULL,
    `reserved_session_fee` DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    `cancellation_reason` VARCHAR(255) NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`reservation_id`),
    CONSTRAINT `fk_reservations_user`
        FOREIGN KEY (`user_id`) REFERENCES `Users` (`user_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `fk_reservations_vehicle`
        FOREIGN KEY (`vehicle_id`) REFERENCES `Vehicles` (`vehicle_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `fk_reservations_charging_point`
        FOREIGN KEY (`charging_point_id`) REFERENCES `Charging_Points` (`charging_point_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `fk_reservations_tariff`
        FOREIGN KEY (`tariff_id`) REFERENCES `Tariffs` (`tariff_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_reservations_interval`
        CHECK (`end_at` > `start_at`),
    CONSTRAINT `chk_reservations_price`
        CHECK (`reserved_price_per_kwh` >= 0),
    CONSTRAINT `chk_reservations_session_fee`
        CHECK (`reserved_session_fee` >= 0)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Charging_Sessions` (
    `session_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `reservation_id` BIGINT UNSIGNED NOT NULL,
    `started_at` DATETIME NULL,
    `ended_at` DATETIME NULL,
    `initial_meter_kwh` DECIMAL(12,3) NULL,
    `final_meter_kwh` DECIMAL(12,3) NULL,
    `energy_kwh` DECIMAL(12,3) NULL,
    `energy_charge` DECIMAL(12,2) NULL,
    `session_fee` DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    `total_amount` DECIMAL(12,2) NULL,
    `session_status` ENUM('scheduled', 'in_progress', 'completed', 'cancelled', 'billed') NOT NULL DEFAULT 'scheduled',
    `billed_at` DATETIME NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`session_id`),
    UNIQUE KEY `uk_charging_sessions_reservation` (`reservation_id`),
    CONSTRAINT `fk_charging_sessions_reservation`
        FOREIGN KEY (`reservation_id`) REFERENCES `Reservations` (`reservation_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_charging_sessions_times`
        CHECK (`ended_at` IS NULL OR (`started_at` IS NOT NULL AND `ended_at` > `started_at`)),
    CONSTRAINT `chk_charging_sessions_initial_meter`
        CHECK (`initial_meter_kwh` IS NULL OR `initial_meter_kwh` >= 0),
    CONSTRAINT `chk_charging_sessions_final_meter`
        CHECK (`final_meter_kwh` IS NULL OR `final_meter_kwh` >= 0),
    CONSTRAINT `chk_charging_sessions_energy`
        CHECK (`energy_kwh` IS NULL OR `energy_kwh` >= 0),
    CONSTRAINT `chk_charging_sessions_energy_charge`
        CHECK (`energy_charge` IS NULL OR `energy_charge` >= 0),
    CONSTRAINT `chk_charging_sessions_session_fee`
        CHECK (`session_fee` >= 0),
    CONSTRAINT `chk_charging_sessions_total`
        CHECK (`total_amount` IS NULL OR `total_amount` >= 0)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Energy_Readings` (
    `reading_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `session_id` BIGINT UNSIGNED NOT NULL,
    `recorded_at` DATETIME NOT NULL,
    `meter_kwh` DECIMAL(12,3) NOT NULL,
    `source` ENUM('manual', 'meter') NOT NULL DEFAULT 'manual',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`reading_id`),
    UNIQUE KEY `uk_energy_readings_session_recorded` (`session_id`, `recorded_at`),
    CONSTRAINT `fk_energy_readings_session`
        FOREIGN KEY (`session_id`) REFERENCES `Charging_Sessions` (`session_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_energy_readings_meter`
        CHECK (`meter_kwh` >= 0)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Payments` (
    `payment_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `session_id` BIGINT UNSIGNED NOT NULL,
    `amount` DECIMAL(12,2) NOT NULL,
    `payment_method` ENUM('card', 'upi', 'cash', 'wallet', 'other') NOT NULL DEFAULT 'other',
    `payment_status` ENUM('pending', 'authorized', 'paid', 'failed', 'refunded') NOT NULL DEFAULT 'pending',
    `idempotency_key` VARCHAR(64) NOT NULL,
    `provider_reference` VARCHAR(100) NULL,
    `paid_at` DATETIME NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`payment_id`),
    UNIQUE KEY `uk_payments_idempotency_key` (`idempotency_key`),
    UNIQUE KEY `uk_payments_provider_reference` (`provider_reference`),
    CONSTRAINT `fk_payments_session`
        FOREIGN KEY (`session_id`) REFERENCES `Charging_Sessions` (`session_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_payments_amount`
        CHECK (`amount` > 0)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Maintenance` (
    `maintenance_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `charging_point_id` BIGINT UNSIGNED NOT NULL,
    `maintenance_type` ENUM('preventive', 'corrective', 'inspection') NOT NULL DEFAULT 'corrective',
    `starts_at` DATETIME NOT NULL,
    `ends_at` DATETIME NOT NULL,
    `status` ENUM('scheduled', 'in_progress', 'completed', 'cancelled') NOT NULL DEFAULT 'scheduled',
    `notes` VARCHAR(500) NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`maintenance_id`),
    CONSTRAINT `fk_maintenance_charging_point`
        FOREIGN KEY (`charging_point_id`) REFERENCES `Charging_Points` (`charging_point_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_maintenance_interval`
        CHECK (`ends_at` > `starts_at`)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `Reviews` (
    `review_id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `session_id` BIGINT UNSIGNED NOT NULL,
    `rating` TINYINT UNSIGNED NOT NULL,
    `comment` VARCHAR(1000) NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`review_id`),
    UNIQUE KEY `uk_reviews_session` (`session_id`),
    CONSTRAINT `fk_reviews_session`
        FOREIGN KEY (`session_id`) REFERENCES `Charging_Sessions` (`session_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_reviews_rating`
        CHECK (`rating` BETWEEN 1 AND 5)
) ENGINE = InnoDB
  DEFAULT CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;
