"""EV ChargeFlow Flask REST API entry point."""

from flask import Flask
from flask_cors import CORS
import mysql.connector

from config import Config
from utils import database_error_message, database_error_status, failure
from routes.analytics import analytics_bp
from routes.auth import auth_bp
from routes.health import health_bp
from routes.maintenance import maintenance_bp
from routes.payments import payments_bp
from routes.reservations import reservations_bp
from routes.sessions import sessions_bp
from routes.stations import stations_bp
from routes.users import users_bp
from routes.vehicles import vehicles_bp


def create_app():
    app = Flask(__name__)
    app.config.from_object(Config)
    CORS(
        app,
        resources={
            r"/api/*": {
                "origins": ["http://localhost:3000", "http://127.0.0.1:3000", "http://localhost:5173", "http://127.0.0.1:5173"]
            }
        },
    )

    for blueprint in (
        health_bp,
        auth_bp,
        users_bp,
        vehicles_bp,
        stations_bp,
        reservations_bp,
        sessions_bp,
        payments_bp,
        maintenance_bp,
        analytics_bp,
    ):
        app.register_blueprint(blueprint)

    @app.errorhandler(mysql.connector.Error)
    def handle_database_error(error):
        app.logger.warning("Database request failed: %s", database_error_message(error))
        return failure(database_error_message(error), database_error_status(error))

    @app.errorhandler(ValueError)
    def handle_validation_error(error):
        return failure(error, 400)

    @app.errorhandler(404)
    def handle_not_found(error):
        return failure("API endpoint not found", 404)

    @app.errorhandler(Exception)
    def handle_unexpected_error(error):
        app.logger.exception("Unexpected API error")
        return failure("Internal server error", 500)

    return app


app = create_app()


if __name__ == "__main__":
    app.run(host=Config.FLASK_HOST, port=Config.FLASK_PORT, debug=Config.FLASK_DEBUG)
