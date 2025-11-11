USE parkinglotdb;

-- ===== 1) Auto-billing trigger (MySQL-safe: BEFORE UPDATE) =====
DROP TRIGGER IF EXISTS trg_calculate_bill;
DELIMITER $$

CREATE TRIGGER trg_calculate_bill
BEFORE UPDATE ON TICKETS
FOR EACH ROW
BEGIN
  -- When exit_time gets set for the first time, compute hours & amount (@ ₹10/hour)
  IF NEW.exit_time IS NOT NULL AND OLD.exit_time IS NULL THEN
    SET NEW.duration_hours    = TIMESTAMPDIFF(HOUR, OLD.entry_time, NEW.exit_time);
    SET NEW.calculated_amount = NEW.duration_hours * 10;
  END IF;
END $$
DELIMITER ;

-- ===== 2) Free slot after payment =====
DROP TRIGGER IF EXISTS trg_free_slot_after_payment;
DELIMITER $$

CREATE TRIGGER trg_free_slot_after_payment
AFTER UPDATE ON TICKETS
FOR EACH ROW
BEGIN
  IF NEW.payment_status = 'Paid' AND OLD.payment_status = 'Pending' THEN
    UPDATE PARKING_SLOTS
    SET status = 'Available'
    WHERE slot_id = NEW.slot_id;
  END IF;
END $$
DELIMITER ;

-- (Optional) Keep slot status in sync when a pending ticket is created
DROP TRIGGER IF EXISTS trg_occupy_slot_on_checkin;
DELIMITER $$

CREATE TRIGGER trg_occupy_slot_on_checkin
AFTER INSERT ON TICKETS
FOR EACH ROW
BEGIN
  IF NEW.payment_status = 'Pending' THEN
    UPDATE PARKING_SLOTS SET status = 'Occupied' WHERE slot_id = NEW.slot_id;
  END IF;
END $$
DELIMITER ;

-- ===== 3) Stored procedure: daily report (by date) =====
DROP PROCEDURE IF EXISTS sp_generate_daily_report;
DELIMITER $$

CREATE PROCEDURE sp_generate_daily_report(IN report_date DATE)
BEGIN
  SELECT 
    V.license_plate,
    V.vehicle_type,
    PS.slot_number,
    T.entry_time,
    T.exit_time,
    T.duration_hours,
    T.calculated_amount,
    T.payment_status
  FROM TICKETS T
  JOIN VEHICLES V ON T.vehicle_id = V.vehicle_id
  JOIN PARKING_SLOTS PS ON T.slot_id = PS.slot_id
  WHERE DATE(T.entry_time) = report_date
     OR (T.exit_time IS NOT NULL AND DATE(T.exit_time) = report_date)
  ORDER BY COALESCE(T.exit_time, T.entry_time);
END $$
DELIMITER ;

-- ===== 4) View: revenue summary (Paid only) =====
DROP VIEW IF EXISTS vw_revenue_summary;

CREATE VIEW vw_revenue_summary AS
SELECT 
  V.vehicle_type,
  COUNT(T.ticket_id)                 AS Total_Tickets,
  IFNULL(SUM(T.duration_hours), 0)   AS Total_Hours,
  IFNULL(SUM(T.calculated_amount),0) AS Total_Revenue
FROM TICKETS T
JOIN VEHICLES V ON T.vehicle_id = V.vehicle_id
WHERE T.payment_status = 'Paid'
GROUP BY V.vehicle_type;

-- ===== Sanity checks (optional) =====
-- CALL sp_generate_daily_report(CURDATE());
-- SELECT * FROM vw_revenue_summary;
