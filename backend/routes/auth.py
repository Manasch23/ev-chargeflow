from flask import Blueprint
from werkzeug.security import check_password_hash, generate_password_hash

import db
from utils import database_error_message, json_body, required, success, failure


auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")


@auth_bp.post("/register")
def register():
    try:
        payload = json_body()
        required(payload, "full_name", "email", "password")
        if len(str(payload["password"])) < 8:
            raise ValueError("password must contain at least 8 characters")
        full_name = str(payload["full_name"]).strip()
        email = str(payload["email"]).strip().lower()
        phone = payload.get("phone")
        password_hash = generate_password_hash(str(payload["password"]))
        user_id, _ = db.execute_write(
            """INSERT INTO Users (full_name, email, password_hash, phone, role, status)
               VALUES (%s, %s, %s, %s, 'customer', 'active')""",
            (full_name, email, password_hash, phone),
        )
        return success({"user_id": user_id, "email": email, "role": "customer"}, 201)
    except ValueError as exc:
        return failure(exc, 400)


@auth_bp.post("/login")
def login():
    try:
        payload = json_body()
        required(payload, "email", "password")
        user = db.fetch_one(
            """SELECT user_id, full_name, email, password_hash, phone, role, status
               FROM Users WHERE email = %s""",
            (str(payload["email"]).strip().lower(),),
        )
        try:
            valid_password = bool(user) and check_password_hash(
                user["password_hash"], str(payload["password"])
            )
        except (ValueError, TypeError):
            # Seed users intentionally contain demonstration placeholders,
            # not real Werkzeug hashes; treat those as a failed login.
            valid_password = False
        if not user or user["status"] != "active" or not valid_password:
            return failure("Invalid email or password", 401)
        user.pop("password_hash", None)
        return success(user)
    except ValueError as exc:
        return failure(exc, 400)
