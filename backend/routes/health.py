from flask import Blueprint

import db
from utils import failure, success, database_error_message


health_bp = Blueprint("health", __name__)


@health_bp.get("/api/health")
def health():
    try:
        db.check_connection()
        return success({"status": "ok", "database": "connected"})
    except Exception as exc:
        return failure(f"Database connection unavailable: {database_error_message(exc)}", 503)
