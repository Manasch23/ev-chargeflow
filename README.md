# EV ChargeFlow

A local college Advanced SQL project: MySQL 8, Flask, HTML/CSS, and vanilla JavaScript. The database implements reservations, maintenance conflicts, energy readings, billing, payments, and analytics. Includes EV and CNG demonstration stations.

## Run on this laptop

Double-click `Start.cmd`, then select **Continue to demo dashboard**. Use `Stop.cmd` to stop this project's frontend, Flask, and MySQL. Closing the browser does not stop the servers. Do not rerun Setup for normal use.

- Dashboard: http://127.0.0.1:5173/
- Database health: http://127.0.0.1:5000/api/health
- Project-only MySQL: `127.0.0.1:3307`, database `ev_chargeflow`.

`Start.cmd` checks the servers before opening the browser. `Stop.cmd` identifies only processes launched by this project; it never stops a Windows MySQL service or a process merely because it occupies a port. Neither launcher changes system PATH or global settings.

## SQL source and database access

All SQL is readable in `database/`. See `SQL_GUIDE.md` for Workbench and terminal access, the SQL concepts, and read-only examples. Double-click `SQL-Console.cmd` for this project's MySQL console. Enter `exit` to close it; that leaves the project database running.

## Architecture

Browser -> Flask REST API -> MySQL 8 tables, indexes, function, procedures, triggers, views.

Flask uses parameterized queries and calls SQL procedures for operational workflows. Reservation overlap, vehicle ownership, maintenance, chronological meter readings, tariff snapshots, billing, idempotent payments, and refund-aware revenue remain in MySQL.

- `database/`: eight ordered installation scripts and separate demonstration queries.
- `backend/`: Flask API, routes, helpers, and `requirements.txt`.
- `frontend/`: dashboard and local chart/map libraries.
- `tools/local_project.py`: isolated Windows setup and process management.
- `.local/`: private database, administrator credentials, and runtime logs (ignored by Git).
- `backend/.env`: private application credentials (ignored by Git).

## Fresh setup on another Windows laptop

Install Python 3.12 and MySQL Server 8.0.16 or newer. The runner defaults to the standard MySQL Server 8.0 installation directory. If necessary, set `CHARGEFLOW_MYSQL_BIN` in that terminal to the MySQL `bin` directory. MySQL Workbench is optional.

Double-click `Setup.cmd` once. It creates `backend/.venv`, installs `backend/requirements.txt`, initializes a separate database under `.local/mysql`, creates new random local credentials, checks that `ev_chargeflow` is absent, and installs:

1. `01_schema.sql`
2. `02_indexes.sql`
3. `03_seed_data.sql`
4. `04_functions.sql`
5. `05_procedures.sql`
6. `06_triggers.sql`
7. `07_cng_extension.sql`
8. `08_views.sql`

It stops at the first SQL error. It refuses to reset or reseed an existing local setup. Do not delete `.local/` or `.env` to fix an error: that can destroy data or access credentials. Diagnose the actual error first.

No existing system database, MySQL service, or MySQL configuration file is used. Other projects can continue using their usual MySQL port. Port 3307, 5000, or 5173 conflicts stop this runner instead of terminating another process.

## Accounts and privacy

Seeded users are fictional and have placeholder password hashes. Use demo access first. For password login, choose **Create an account**, register locally, then sign in. Use a fictional name, an example.com email, and a unique demonstration password if you do not want personal data in this local database. Never paste passwords or `.env` contents into a chat, issue, or repository.

This is a local teaching application. Its demo login does not implement production sessions or role authorization. Keep it on localhost and use fictional data. Read `PRIVACY.md` before sharing or uploading files.

Chart.js and Leaflet are included locally. The map fetches OpenStreetMap tiles; it needs internet and the tile provider receives normal network request metadata. The app does not request your location or read files from your computer. Package installation and GitHub upload also need internet.

## Demonstration walkthrough

1. Start the project and continue to the demo dashboard. Confirm **API Connected**.
2. Open Stations: inspect the nine stations, EV/CNG map, and charging points.
3. Open Smart Slot: use station 1, CCS2, start `2026-09-23T08:00`, end `2026-09-23T09:00`; select Recommend slots.
4. Open Analytics: inspect revenue, demand, user spending, and charts.
5. Open the SQL Console or Workbench to inspect tables, routines, views, and triggers.

The seed dates are fixed for reproducibility. The CNG extension uses generic connector and capacity fields with normalized demonstration units; it is not a physical CNG measurement model. Payment screens simulate records and do not connect to a payment gateway. Operational forms write to your local database when submitted.

## GitHub

Upload source only to your own private repository. Keep `.gitignore`. Do not upload `.local/`, `.env`, `.venv/`, logs, database dumps, or screenshots containing personal information. A source clone contains the demonstration seed scripts, not records you later create locally. Never add your friend as a collaborator unless you explicitly want to share that repository.
