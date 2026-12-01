# SQL Guide

All SQL files are in `database/`. Scripts `01` through `08` contain the schema, indexes, sample data, functions, procedures, triggers, CNG extension, and views. `DEMO_QUERIES.sql` contains read-only examples.

## MySQL Workbench

1. Run `Start.cmd`.
2. Open Workbench and click **+** beside MySQL Connections.
3. Enter these settings:

| Setting | Value |
| --- | --- |
| Connection name | EV ChargeFlow |
| Connection method | Standard (TCP/IP) |
| Hostname | `127.0.0.1` |
| Port | `3307` |
| Username | `chargeflow_app` |
| Default schema | `ev_chargeflow` |

4. Read `DB_PASSWORD` privately from `backend/.env` and enter it in the Workbench password prompt. Do not share the password or file.
5. Click **Test Connection**, then **OK**, and open the connection.
6. In **Schemas**, refresh and expand `ev_chargeflow` to see tables, views, procedures, and functions. Right-click a table and choose **Select Rows - Limit 1000** to view its data.

Use **File > Open SQL Script** to read files from `database/`. Opening a script does not execute it. If routine definitions are hidden by account permissions, read their source files instead.

## Run queries

Open a query tab in Workbench, paste a query, and click the lightning button. Alternatively, double-click `SQL-Console.cmd` and enter:

```sql
USE ev_chargeflow;
SHOW TABLES;
DESCRIBE Reservations;
SELECT * FROM Stations;
SELECT * FROM vw_station_revenue;
```

Enter `exit` to close the console. Run `Stop.cmd` to stop the project. Do not rerun installation scripts against an existing database unless you intend to change its data or structure.
