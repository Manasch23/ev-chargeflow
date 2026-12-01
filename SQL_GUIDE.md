# Explore the SQL project

## MySQL console

Double-click `SQL-Console.cmd`. It connects to this project's database using its private local client settings without displaying a password. Try:

```sql
USE ev_chargeflow;
SHOW TABLES;
DESCRIBE Reservations;
SELECT * FROM Stations;
SELECT * FROM vw_station_revenue;
SOURCE database/DEMO_QUERIES.sql;
```

Enter `exit` to leave the console. Use `Stop.cmd` when finished with all project servers. Do not run installation scripts again against this populated database.

## MySQL Workbench

Start the project first. In Workbench, create a new connection with a neutral name such as **EV ChargeFlow Local**:

- Connection method: Standard TCP/IP
- Hostname: `127.0.0.1`
- Port: `3307`
- Username: `chargeflow_app`
- Default schema: `ev_chargeflow`

Read the generated password privately from `backend/.env` and enter it into Workbench's local password prompt. Never share the file or password. This application account can read project data and run application workflows; it cannot create/drop the schema or access other project databases. Use the SQL Console for administrative inspection if Workbench hides routine definitions due to limited permissions.

Expand `ev_chargeflow` in the Schemas panel to see Tables, Views, Stored Procedures, and Functions. Refresh the panel if needed. Open any SQL source file with File -> Open SQL Script. You can inspect all eight scripts without executing them.

## What to show in a subject demonstration

| File | SQL concepts |
| --- | --- |
| `01_schema.sql` | 11 tables, primary/foreign/unique keys, CHECK constraints, relationships |
| `02_indexes.sql` | Composite indexes and query access patterns |
| `03_seed_data.sql` | Deterministic fictional records and a seed transaction |
| `04_functions.sql` | Deterministic function `fn_calculate_bill` and decimal billing |
| `05_procedures.sql` | 7 procedures, transactions, row locking, validation, SIGNAL |
| `06_triggers.sql` | 3 triggers protecting meter readings and billed sessions |
| `07_cng_extension.sql` | Additive CNG demonstration records |
| `08_views.sql` | 6 views, joins, aggregation, refund-aware reporting |
| `DEMO_QUERIES.sql` | Read-only object counts, joins, CTE/window ranking, EXPLAIN |
| `backend/routes/analytics.py` | SQL recommendations using CTEs and ROW_NUMBER |

Fresh seed row counts: Users 14; Vehicles 26; Stations 9; Charging_Points 23; Reservations 35; Charging_Sessions 24; Energy_Readings 72; Payments 26. Registering accounts or submitting operational forms changes these counts.

All demonstration queries are read-only. Do not reset data, reseed, alter schemas, or run write tests until you intend those changes.
