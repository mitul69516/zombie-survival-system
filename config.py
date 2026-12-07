"""Application configuration. All secrets come from environment / .env."""
import os
import secrets
from dotenv import load_dotenv

load_dotenv()


class Config:
    # If SECRET_KEY is missing a random one is used (sessions reset on restart).
    SECRET_KEY = os.getenv("SECRET_KEY") or secrets.token_hex(32)
    SESSION_COOKIE_HTTPONLY = True
    SESSION_COOKIE_SAMESITE = "Lax"
    PERMANENT_SESSION_LIFETIME = 60 * 60 * 8  # 8 hours

    DB = {
        "host": os.getenv("DB_HOST", "127.0.0.1"),
        "port": int(os.getenv("DB_PORT", "3306")),
        "user": os.getenv("DB_USER", "root"),
        "password": os.getenv("DB_PASSWORD", ""),
        "database": os.getenv("DB_NAME", "zombie_survival_db"),
        "autocommit": True,
        "charset": "utf8mb4",
    }
    DB_POOL_SIZE = int(os.getenv("DB_POOL_SIZE", "5"))

    ADMIN_USER = os.getenv("ZASMS_ADMIN_USER", "admin")
    ADMIN_PASSWORD = os.getenv("ZASMS_ADMIN_PASSWORD", "Admin@12345")
