from flask import Blueprint

import db
from utils import failure, integer, success


users_bp = Blueprint("users", __name__, url_prefix="/api")


@users_bp.get("/users")
def list_users():
    return success(db.fetch_all(
        """SELECT user_id, full_name, email, phone, role, status, created_at, updated_at
           FROM Users ORDER BY user_id"""
    ))


@users_bp.get("/users/<int:user_id>")
def get_user(user_id):
    row = db.fetch_one(
        """SELECT user_id, full_name, email, phone, role, status, created_at, updated_at
           FROM Users WHERE user_id = %s""",
        (user_id,),
    )
    return success(row) if row else failure("User not found", 404)


@users_bp.get("/users/<int:user_id>/spending")
def user_spending(user_id):
    row = db.fetch_one("SELECT * FROM vw_user_spending WHERE user_id = %s", (user_id,))
    return success(row) if row else failure("User not found", 404)
