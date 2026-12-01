"""Environment-backed application configuration."""

import os
from pathlib import Path

from dotenv import load_dotenv


# Always use this project's private settings, independent of the launch folder.
load_dotenv(Path(__file__).with_name(".env"), override=True)


class Config:
    DB_HOST = os.getenv("DB_HOST", "localhost")
    DB_PORT = int(os.getenv("DB_PORT", "3306"))
    DB_USER = os.getenv("DB_USER", "root")
    DB_PASSWORD = os.getenv("DB_PASSWORD", "")
    DB_NAME = os.getenv("DB_NAME", "ev_chargeflow")

    FLASK_HOST = os.getenv("FLASK_HOST", "127.0.0.1")
    FLASK_PORT = int(os.getenv("FLASK_PORT", "5000"))
    FLASK_DEBUG = os.getenv("FLASK_DEBUG", "false").lower() in {"1", "true", "yes", "on"}

    @classmethod
    def database_config(cls):
        """Return only the connection settings required by mysql.connector."""
        return {
            "host": cls.DB_HOST,
            "port": cls.DB_PORT,
            "user": cls.DB_USER,
            "password": cls.DB_PASSWORD,
            "database": cls.DB_NAME,
            "autocommit": True,
        }
