"""Application configuration loaded from environment."""
from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    ai_service_host: str = "0.0.0.0"
    ai_service_port: int = 8001

    db_connection: str = "sqlite"
    db_sqlite_path: str = "../backend/database/database.sqlite"

    db_host: str = "mysql"
    db_port: int = 3306
    db_name: str = "sentryops"
    db_user: str = "sentry"
    db_password: str = "secret"

    anomaly_contamination: float = 0.05
    forecast_horizon_days: int = 7
    min_samples_for_insight: int = 14
    min_forecast_points: int = 3


@lru_cache
def get_settings() -> Settings:
    return Settings()
