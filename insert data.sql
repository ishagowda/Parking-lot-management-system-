USE parkinglotdb;

-- ===== USERS (demo) =====
INSERT INTO USERS (username, password_hash) VALUES
('admin','hash_admin'),
('john_doe','hash1'),
('emma_parker','hash2'),
('liam_gray','hash3');

-- ===== SLOTS (10 total) =====
INSERT INTO PARKING_SLOTS (slot_number, status, vehicle_type) VALUES
('A1','Available','Car'),
('A2','Available','Car'),
('A3','Available','Car'),
('B1','Available','Bike'),
('B2','Available','Bike'),
('B3','Available','Bike'),
('C1','Available','Car'),
('C2','Available','Car'),
('C3','Available','Car'),
('VIP1','Available','Car');

-- ===== VEHICLES =====
INSERT INTO VEHICLES (license_plate, vehicle_type, user_id) VALUES
('MH12AB1234','Car', 1),
('MH14XY4321','Car', 2),
('DL10CA9999','Car', 2),
('KA03MN5555','Car', 3),
('TN07ZX0007','Car', 3),
('MH09BH7777','Bike',4),
('GJ01DR8888','Bike',4),
('UP32LK2222','Car', NULL),
('RJ19GT1111','Car', NULL),
('KL05QW6666','Car', NULL);

-- ===== ACTIVE (Pending) TICKETS — occupy all 10 slots =====
-- These create "Occupied" status in the UI (based on pending tickets).
INSERT INTO TICKETS (vehicle_id, slot_id, entry_time, payment_status) VALUES
(1, 1,  NOW() - INTERVAL 3 HOUR, 'Pending'),
(2, 2,  NOW() - INTERVAL 5 HOUR, 'Pending'),
(3, 3,  NOW() - INTERVAL 2 HOUR, 'Pending'),
(4, 4,  NOW() - INTERVAL 7 HOUR, 'Pending'),
(5, 5,  NOW() - INTERVAL 1 HOUR, 'Pending'),
(6, 6,  NOW() - INTERVAL 6 HOUR, 'Pending'),
(7, 7,  NOW() - INTERVAL 4 HOUR, 'Pending'),
(8, 8,  NOW() - INTERVAL 8 HOUR, 'Pending'),
(9, 9,  NOW() - INTERVAL 3 HOUR, 'Pending'),
(10, 10, NOW() - INTERVAL 9 HOUR, 'Pending');

-- ===== COMPLETED (Paid) TICKETS — dated YESTERDAY so today's revenue starts at ₹0 =====
INSERT INTO TICKETS (vehicle_id, slot_id, entry_time, exit_time, duration_hours, calculated_amount, payment_status) VALUES
(1, 1,  NOW() - INTERVAL 1 DAY - INTERVAL 8 HOUR, NOW() - INTERVAL 1 DAY - INTERVAL 2 HOUR, 6, 60, 'Paid'),
(2, 2,  NOW() - INTERVAL 1 DAY - INTERVAL 10 HOUR, NOW() - INTERVAL 1 DAY - INTERVAL 5 HOUR, 5, 50, 'Paid'),
(3, 3,  NOW() - INTERVAL 1 DAY - INTERVAL 4 HOUR, NOW() - INTERVAL 1 DAY - INTERVAL 1 HOUR, 3, 30, 'Paid'),
(4, 4,  NOW() - INTERVAL 1 DAY - INTERVAL 9 HOUR, NOW() - INTERVAL 1 DAY - INTERVAL 3 HOUR, 6, 60, 'Paid'),
(5, 5,  NOW() - INTERVAL 1 DAY - INTERVAL 6 HOUR, NOW() - INTERVAL 1 DAY - INTERVAL 2 HOUR, 4, 40, 'Paid');

-- Corresponding PAYMENTS (also yesterday)
INSERT INTO PAYMENTS (ticket_id, amount, payment_time) VALUES
(LAST_INSERT_ID() - 4, 60, NOW() - INTERVAL 1 DAY),  -- aligns with the 5 rows above
(LAST_INSERT_ID() - 3, 50, NOW() - INTERVAL 1 DAY),
(LAST_INSERT_ID() - 2, 30, NOW() - INTERVAL 1 DAY),
(LAST_INSERT_ID() - 1, 60, NOW() - INTERVAL 1 DAY),
(LAST_INSERT_ID(),     40, NOW() - INTERVAL 1 DAY);
