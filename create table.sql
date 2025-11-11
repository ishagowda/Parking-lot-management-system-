-- ===== Fresh DB =====
DROP DATABASE IF EXISTS parkinglotdb;
CREATE DATABASE parkinglotdb CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE parkinglotdb;

-- For repeatability
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS PAYMENTS;
DROP TABLE IF EXISTS TICKETS;
DROP TABLE IF EXISTS VEHICLES;
DROP TABLE IF EXISTS PARKING_SLOTS;
DROP TABLE IF EXISTS USERS;
SET FOREIGN_KEY_CHECKS = 1;

-- ===== USERS (optional) =====
CREATE TABLE USERS (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  username VARCHAR(50) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL
) ENGINE=InnoDB;

-- ===== VEHICLES =====
CREATE TABLE VEHICLES (
  vehicle_id INT AUTO_INCREMENT PRIMARY KEY,
  license_plate VARCHAR(20) NOT NULL UNIQUE,
  vehicle_type VARCHAR(20) NOT NULL DEFAULT 'Car',
  user_id INT NULL,
  CONSTRAINT fk_vehicles_user
    FOREIGN KEY (user_id) REFERENCES USERS(user_id)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

-- ===== PARKING SLOTS =====
CREATE TABLE PARKING_SLOTS (
  slot_id INT AUTO_INCREMENT PRIMARY KEY,
  slot_number VARCHAR(10) NOT NULL UNIQUE,
  status VARCHAR(20) NOT NULL DEFAULT 'Available',
  vehicle_type VARCHAR(20) NOT NULL DEFAULT 'Car'
) ENGINE=InnoDB;

-- ===== TICKETS =====
CREATE TABLE TICKETS (
  ticket_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  slot_id INT NOT NULL,
  entry_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  exit_time DATETIME NULL,
  duration_hours INT NULL,
  calculated_amount DECIMAL(10,2) NULL,
  payment_status VARCHAR(20) NOT NULL DEFAULT 'Pending',
  CONSTRAINT fk_tickets_vehicle
    FOREIGN KEY (vehicle_id) REFERENCES VEHICLES(vehicle_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_tickets_slot
    FOREIGN KEY (slot_id) REFERENCES PARKING_SLOTS(slot_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  INDEX idx_tickets_status (payment_status),
  INDEX idx_tickets_entry (entry_time),
  INDEX idx_tickets_exit (exit_time)
) ENGINE=InnoDB;

-- ===== PAYMENTS =====
CREATE TABLE PAYMENTS (
  payment_id INT AUTO_INCREMENT PRIMARY KEY,
  ticket_id INT NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  payment_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_payments_ticket
    FOREIGN KEY (ticket_id) REFERENCES TICKETS(ticket_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  INDEX idx_payments_time (payment_time)
) ENGINE=InnoDB;
