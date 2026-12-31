from functools import lru_cache
from pathlib import Path

from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    gemini_api_key: SecretStr | None = None
    gemini_model: str = "gemini-3.5-flash-lite"
    firebase_database_url: str | None = None
    firebase_service_account_path: Path | None = None
    firebase_service_account_json: SecretStr | None = None
    cors_allowed_origins: str = ""
    rate_limit_per_day: int = 5
    rate_limit_cooldown_seconds: int = 10
    redis_url: str = "redis://127.0.0.1:6379/0"
    redis_cache_ttl_seconds: int = 120
    subscription_amount_pkr: int = 1000
    subscription_recipient_name: str = "Kasa Fatima Jafree"
    subscription_recipient_account: str = ""
    subscription_recipient_bank: str = "JazzCash / EasyPaisa / Bank Transfer"
    subscription_max_receipt_age_days: int = 30

    def has_firebase_service_account_json(self) -> bool:
        return (
            self.firebase_service_account_json is not None
            and bool(self.firebase_service_account_json.get_secret_value().strip())
        )

    def _missing_firebase_settings(self) -> list[str]:
        missing: list[str] = []
        if not self.firebase_database_url:
            missing.append("FIREBASE_DATABASE_URL")
        if self.has_firebase_service_account_json():
            return missing
        if self.firebase_service_account_path is None:
            missing.append("FIREBASE_SERVICE_ACCOUNT_PATH or FIREBASE_SERVICE_ACCOUNT_JSON")
        elif not self.firebase_service_account_path.is_file():
            missing.append("Firebase service-account file")
        return missing

    def validate_firebase_runtime(self) -> None:
        missing = self._missing_firebase_settings()
        if missing:
            raise RuntimeError(
                "Backend configuration is incomplete: " + ", ".join(missing)
            )

    def validate_runtime(self) -> None:
        missing = []
        if self.gemini_api_key is None or not self.gemini_api_key.get_secret_value():
            missing.append("GEMINI_API_KEY")
        missing.extend(self._missing_firebase_settings())
        if missing:
            raise RuntimeError(
                "Backend configuration is incomplete: " + ", ".join(missing)
            )

    def allowed_origins(self) -> list[str]:
        return [
            origin.strip()
            for origin in self.cors_allowed_origins.split(",")
            if origin.strip()
        ]


@lru_cache
def get_settings() -> Settings:
    return Settings()
