# EV ChargeFlow

A college Advanced SQL project for managing EV charging and CNG demonstration stations. It includes vehicles, reservations, charging sessions, billing, payments, analytics, and a station map.

Built with MySQL 8, Python Flask, HTML, CSS, and JavaScript. Charts use Chart.js; maps use Leaflet and OpenStreetMap.

## Setup and run (Windows)

Requirements: Python 3.12 and MySQL Server 8.0.16 or newer. MySQL Workbench is optional.

1. Download and extract the project.
2. Double-click `Setup.cmd` once for the initial setup. It installs Python dependencies and creates a separate local database with sample data.
3. Double-click `Start.cmd` to run the project.
4. Open http://127.0.0.1:5173/ and select **Continue to demo dashboard**. To use password login, register a new account; sample users have placeholder password hashes.
5. Double-click `Stop.cmd` when finished. Closing the browser does not stop the servers.

For later use, run `Start.cmd` and `Stop.cmd`; setup is only needed once. Saved records stay in the local database.

The setup expects the standard MySQL Server 8.0 installation directory. For another location, set `CHARGEFLOW_MYSQL_BIN` to its `bin` folder before running setup.

## SQL and source code

- `database/`: schema, indexes, sample data, functions, procedures, triggers, views, and demonstration queries. Setup runs scripts `01` through `08` in order.
- `backend/`: Flask API and database connection code.
- `frontend/`: HTML, CSS, JavaScript, and bundled chart/map libraries.
- `tools/local_project.py`: setup and server management.

Run `SQL-Console.cmd` to query the database. See the [SQL Guide](SQL_GUIDE.md) for Workbench setup, viewing tables, and example queries.

Database: `ev_chargeflow` at `127.0.0.1:3307`. Backend health check: http://127.0.0.1:5000/api/health.

This project is intended for local demonstration. Payments are simulated. See [Privacy](PRIVACY.md) for local data and sharing notes.
