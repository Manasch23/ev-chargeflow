-- Read-only examples. Run after the eight installation scripts.
USE ev_chargeflow;

-- Tables and views; no personal records are selected here.
SELECT TABLE_TYPE, COUNT(*) AS object_count
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'ev_chargeflow' GROUP BY TABLE_TYPE;
SELECT ROUTINE_TYPE, COUNT(*) AS object_count
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'ev_chargeflow' GROUP BY ROUTINE_TYPE;
SELECT COUNT(*) AS trigger_count FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'ev_chargeflow';

SELECT 'Users' AS table_name, COUNT(*) AS row_count FROM Users
UNION ALL SELECT 'Vehicles', COUNT(*) FROM Vehicles
UNION ALL SELECT 'Stations', COUNT(*) FROM Stations
UNION ALL SELECT 'Charging_Points', COUNT(*) FROM Charging_Points
UNION ALL SELECT 'Reservations', COUNT(*) FROM Reservations
UNION ALL SELECT 'Charging_Sessions', COUNT(*) FROM Charging_Sessions
UNION ALL SELECT 'Energy_Readings', COUNT(*) FROM Energy_Readings
UNION ALL SELECT 'Payments', COUNT(*) FROM Payments;

-- Join and GROUP BY.
SELECT s.station_id, s.station_name, COUNT(cp.charging_point_id) AS point_count
FROM Stations s LEFT JOIN Charging_Points cp ON cp.station_id=s.station_id
GROUP BY s.station_id, s.station_name ORDER BY s.station_id;

-- Decimal billing function: returns 261.00.
SELECT fn_calculate_bill(20.000, 12.5000, 11.00) AS example_bill;

-- CTE and window ranking over a reporting view.
WITH ranked AS (
 SELECT station_id, station_name, total_revenue,
        DENSE_RANK() OVER (ORDER BY total_revenue DESC) AS revenue_rank
 FROM vw_station_revenue
)
SELECT * FROM ranked ORDER BY revenue_rank, station_id;

-- Inspect index choices for interval conflict lookups.
EXPLAIN SELECT reservation_id FROM Reservations
WHERE charging_point_id=1 AND status IN ('pending','confirmed','active')
  AND start_at < '2026-09-23 09:00:00'
  AND end_at > '2026-09-23 08:00:00';
