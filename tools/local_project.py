"""Project-only Windows runner. No global installs, services, or Git settings."""
from __future__ import annotations

import argparse
import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import time
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
LOCAL = ROOT / ".local"
DATA = LOCAL / "mysql"
STATE = LOCAL / "processes.json"
PRIVATE = LOCAL / "mysql-admin.json"
ENV = ROOT / "backend" / ".env"
PYTHON = ROOT / "backend" / ".venv" / "Scripts" / "python.exe"
MYSQL_BIN = Path(os.environ.get("CHARGEFLOW_MYSQL_BIN", r"C:\Program Files\MySQL\MySQL Server 8.0\bin"))
DB_PORT = 3307
FLAGS = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0


def load(path, default=None):
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else default


def save(path, value):
    path.write_text(json.dumps(value, indent=2), encoding="utf-8")


def listening(port):
    with socket.socket() as sock:
        sock.settimeout(0.5)
        return sock.connect_ex(("127.0.0.1", port)) == 0


def process_stamp(pid):
    """Get the process creation timestamp so stale PIDs cannot target another app."""
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    kernel.GetProcessTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    handle = kernel.OpenProcess(0x1000, False, pid)
    if not handle:
        return None
    try:
        times = [wintypes.FILETIME() for _ in range(4)]
        if not kernel.GetProcessTimes(handle, *[ctypes.byref(x) for x in times]):
            return None
        return (times[0].dwHighDateTime << 32) | times[0].dwLowDateTime
    finally:
        kernel.CloseHandle(handle)


def owned(entry):
    return bool(entry and entry.get("stamp") and process_stamp(entry["pid"]) == entry["stamp"])


def spawn(name, command, cwd):
    state = load(STATE, {})
    if owned(state.get(name)):
        return
    with (LOCAL / f"{name}.log").open("ab") as log:
        process = subprocess.Popen(command, cwd=cwd, stdin=subprocess.DEVNULL,
                                   stdout=log, stderr=log, creationflags=FLAGS,
                                   close_fds=True)
    stamp = process_stamp(process.pid)
    if not stamp:
        process.terminate()
        raise RuntimeError(f"Cannot track the {name} process safely; stopped it.")
    state[name] = {"pid": process.pid, "stamp": stamp}
    save(STATE, state)


def db_connection(database=None):
    import mysql.connector
    settings = load(PRIVATE)
    if not settings:
        raise RuntimeError("Project database is not configured. Run Setup.cmd first.")
    return mysql.connector.connect(host="127.0.0.1", port=DB_PORT, user="root",
                                   password=settings["password"], database=database,
                                   connection_timeout=3, autocommit=True)


def start_database():
    if not DATA.is_dir():
        raise RuntimeError("Project database is missing. Run Setup.cmd first.")
    state = load(STATE, {})
    if listening(DB_PORT):
        if not owned(state.get("database")):
            raise RuntimeError("Port 3307 belongs to an untracked process. Nothing was stopped or changed.")
        return
    spawn("database", [str(MYSQL_BIN / "mysqld.exe"), "--no-defaults",
          f"--basedir={MYSQL_BIN.parent}", f"--datadir={DATA}",
          f"--port={DB_PORT}", "--bind-address=127.0.0.1", "--mysqlx=0",
          "--skip-log-bin", "--local-infile=0",
          "--secure-file-priv=NULL", f"--pid-file={LOCAL / 'mysql.pid'}",
          f"--log-error={LOCAL / 'mysql-error.log'}"], ROOT)
    for _ in range(120):
        if listening(DB_PORT):
            return
        if not owned(load(STATE, {}).get("database")):
            break
        time.sleep(0.5)
    raise RuntimeError("Project MySQL did not start. Its private log is in .local/mysql-error.log.")


def setup():
    if ENV.exists() or PRIVATE.exists() or DATA.exists():
        raise RuntimeError("Local setup already exists. Setup never resets or reseeds it. Use Start.cmd.")
    if listening(DB_PORT):
        raise RuntimeError("Port 3307 is in use; no existing database was accessed.")
    if not (MYSQL_BIN / "mysqld.exe").exists():
        raise RuntimeError("MySQL 8 is required. Set CHARGEFLOW_MYSQL_BIN to its bin directory.")
    LOCAL.mkdir(exist_ok=True)
    DATA.mkdir()
    print("Initializing a new, separate project database...", flush=True)
    with (LOCAL / "mysql-initialize.log").open("ab") as log:
        result = subprocess.run([str(MYSQL_BIN / "mysqld.exe"), "--no-defaults",
             "--initialize-insecure", f"--basedir={MYSQL_BIN.parent}", f"--datadir={DATA}"],
             stdout=log, stderr=log, creationflags=FLAGS)
    if result.returncode:
        raise RuntimeError("MySQL initialization failed; no existing databases were changed.")
    start_database()
    install_fresh_database()


def install_fresh_database():
    """Complete initialization only while the new instance has no project schema."""
    import mysql.connector
    root_password, app_password = secrets.token_urlsafe(36), secrets.token_urlsafe(36)
    # The new isolated instance has an empty password only until this immediate change.
    with mysql.connector.connect(host="127.0.0.1", port=DB_PORT, user="root",
                                 password="", autocommit=True) as connection:
        cursor = connection.cursor()
        cursor.execute("SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='ev_chargeflow'")
        if cursor.fetchone()[0]:
            raise RuntimeError("ev_chargeflow already exists. No installation scripts were run.")
        cursor.execute("ALTER USER 'root'@'localhost' IDENTIFIED BY %s", (root_password,))
        cursor.close()
    save(PRIVATE, {"password": root_password})
    option_file = LOCAL / "mysql-client.cnf"
    option_file.write_text(f"[client]\nhost=127.0.0.1\nport={DB_PORT}\nuser=root\npassword={root_password}\nprotocol=tcp\n", encoding="utf-8")
    with db_connection() as connection:
        cursor = connection.cursor()
        cursor.execute("SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='ev_chargeflow'")
        if cursor.fetchone()[0]:
            raise RuntimeError("ev_chargeflow already exists. No installation scripts were run.")
        cursor.close()
    for script in sorted((ROOT / "database").glob("0[1-8]_*.sql")):
        result = subprocess.run([str(MYSQL_BIN / "mysql.exe"), f"--defaults-file={option_file}",
                  "--batch", "--default-character-set=utf8mb4"], input=script.read_bytes(),
                  stdout=subprocess.PIPE, stderr=subprocess.PIPE, creationflags=FLAGS)
        if result.returncode:
            # Keep SQL diagnostics private; do not echo credentials or data to the console.
            (LOCAL / "sql-install-error.log").write_bytes(result.stderr)
            raise RuntimeError(f"Stopped at {script.name}; see private .local/sql-install-error.log. Do not reseed.")
        print(f"Installed {script.name}", flush=True)
    with db_connection() as connection:
        cursor = connection.cursor()
        cursor.execute("CREATE USER 'chargeflow_app'@'127.0.0.1' IDENTIFIED BY %s", (app_password,))
        cursor.execute("GRANT SELECT, INSERT, UPDATE, EXECUTE ON ev_chargeflow.* TO 'chargeflow_app'@'127.0.0.1'")
        cursor.close()
    ENV.write_text(f"DB_HOST=127.0.0.1\nDB_PORT={DB_PORT}\nDB_USER=chargeflow_app\nDB_PASSWORD={app_password}\nDB_NAME=ev_chargeflow\n\nFLASK_HOST=127.0.0.1\nFLASK_PORT=5000\nFLASK_DEBUG=false\n", encoding="utf-8")
    print("Local credentials created privately. Database installation complete.")


def start():
    if not ENV.exists():
        raise RuntimeError("Run Setup.cmd first.")
    # Check both web ports before starting anything.
    state = load(STATE, {})
    for name, port in (("backend", 5000), ("frontend", 5173)):
        if listening(port) and not owned(state.get(name)):
            raise RuntimeError(f"Port {port} is occupied by another process; nothing was stopped.")
    start_database()
    spawn("backend", [str(PYTHON), "app.py"], ROOT / "backend")
    spawn("frontend", [str(PYTHON), "-m", "http.server", "5173", "--bind", "127.0.0.1"], ROOT / "frontend")
    for _ in range(60):
        try:
            with urllib.request.urlopen("http://127.0.0.1:5000/api/health", timeout=2) as response:
                health = json.load(response)
            with urllib.request.urlopen("http://127.0.0.1:5173/", timeout=2) as response:
                frontend_ok = response.status == 200
            if health.get("data", {}).get("database") == "connected" and frontend_ok:
                print("Database connected. Dashboard: http://127.0.0.1:5173/", flush=True)
                return
        except Exception:
            time.sleep(0.5)
    raise RuntimeError("Startup checks failed. Inspect this project's private .local logs.")


def stop():
    state = load(STATE, {})
    for name, port in (("frontend", 5173), ("backend", 5000), ("database", DB_PORT)):
        if listening(port) and not owned(state.get(name)):
            raise RuntimeError(f"Cannot verify ownership of the process on port {port}. Run Stop.cmd in the Windows account that started this project. Nothing was stopped.")
    for name in ("frontend", "backend"):
        entry = state.get(name)
        if owned(entry):
            os.kill(entry["pid"], 15)
            for _ in range(30):
                if not owned(entry):
                    break
                time.sleep(0.1)
            if owned(entry):
                raise RuntimeError(f"The project {name} has not stopped; its process record was preserved.")
    entry = state.get("database")
    if owned(entry):
        with db_connection() as connection:
            cursor = connection.cursor()
            cursor.execute("SELECT @@datadir")
            if Path(cursor.fetchone()[0]).resolve() != DATA.resolve():
                raise RuntimeError("Database directory mismatch; refusing to stop it.")
            cursor.execute("SHUTDOWN")
            cursor.close()
        for _ in range(120):
            if not owned(entry):
                break
            time.sleep(0.25)
        if owned(entry):
            raise RuntimeError("Project MySQL is still shutting down; its state was preserved.")
    if any(listening(port) for port in (DB_PORT, 5000, 5173)):
        raise RuntimeError("One or more project ports are still listening; process records were preserved.")
    save(STATE, {})
    print("Project servers stopped. Database files preserved.")


def sql_console():
    start_database()
    # Client defaults are project-only; credentials never appear in process arguments.
    return subprocess.call([str(MYSQL_BIN / "mysql.exe"),
                           f"--defaults-file={LOCAL / 'mysql-client.cnf'}", "ev_chargeflow"], cwd=ROOT)


def serve():
    """Keep tool-launched servers attached until Stop.cmd stops the project."""
    start()
    state = load(STATE, {})
    state["runner"] = {"pid": os.getpid(), "stamp": process_stamp(os.getpid())}
    save(STATE, state)
    while any(owned(load(STATE, {}).get(name)) for name in ("database", "backend", "frontend")):
        time.sleep(1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("setup", "start", "stop", "sql", "serve"))
    action = parser.parse_args().action
    try:
        {"setup": setup, "start": start, "stop": stop, "sql": sql_console, "serve": serve}[action]()
    except Exception as error:
        if isinstance(error, RuntimeError):
            print(f"Stopped: {error}", file=sys.stderr)
        else:
            # Connector errors can contain account names, SQL, or filesystem paths.
            print(f"Stopped: {type(error).__name__}. Inspect project-local logs privately.", file=sys.stderr)
        sys.exit(1)
