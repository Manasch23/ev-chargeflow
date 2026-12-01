"""Small mysql.connector helpers used by the API routes.

The database remains the source of truth for business rules.  In particular,
multi-step writes call the validated Milestone 3 stored procedures rather than
reimplementing overlap, billing, or payment rules in Python.
"""

from contextlib import closing

import mysql.connector

from config import Config


def get_connection():
    """Open a connection to the existing ev_chargeflow database."""
    return mysql.connector.connect(**Config.database_config())


def check_connection():
    """Return True when a lightweight database query succeeds."""
    connection = get_connection()
    try:
        with closing(connection.cursor()) as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()
        return True
    finally:
        connection.close()


def fetch_all(sql, params=()):
    """Execute a read-only query and return dictionaries keyed by column name."""
    connection = get_connection()
    try:
        with closing(connection.cursor(dictionary=True)) as cursor:
            cursor.execute(sql, params)
            return cursor.fetchall()
    finally:
        connection.close()


def fetch_one(sql, params=()):
    """Execute a read-only query and return one dictionary or None."""
    connection = get_connection()
    try:
        with closing(connection.cursor(dictionary=True)) as cursor:
            cursor.execute(sql, params)
            return cursor.fetchone()
    finally:
        connection.close()


def execute_write(sql, params=()):
    """Execute a simple application write and commit it safely."""
    connection = get_connection()
    try:
        with closing(connection.cursor()) as cursor:
            cursor.execute(sql, params)
            connection.commit()
            return cursor.lastrowid, cursor.rowcount
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()


def call_procedure(procedure_name, args):
    """Call a stored procedure and collect every returned result set.

    The Milestone 3 procedures commit or roll back their own transactions.
    ``stored_results`` is used because each procedure returns a final SELECT
    containing its generated identifier or billing/payment outcome.
    """
    connection = get_connection()
    try:
        with closing(connection.cursor(dictionary=True)) as cursor:
            cursor.callproc(procedure_name, tuple(args))
            result_rows = []
            for result in cursor.stored_results():
                result_rows.extend(result.fetchall())
            return result_rows
    finally:
        connection.close()
