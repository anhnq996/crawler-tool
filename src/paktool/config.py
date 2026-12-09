"""Configuration management for PakTool via Pydantic Settings."""

from __future__ import annotations

from pathlib import Path
from typing import Any, Literal

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings loaded from environment variables and `.env`."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    db_path: str = "data/niche_radar.db"
    export_dir: str = "data/exports"
    default_country: str = "us"
    http_timeout: float = 15.0
    http_max_concurrency: int = 8
    llm_provider: Literal["auto", "gemini", "openai", "none"] = "none"
    gemini_api_key: str | None = None
    gemini_model: str = "gemini-2.5-flash"
    openai_api_key: str | None = None
    openai_base_url: str | None = None
    openai_model: str = "gpt-4o-mini"
    reddit_client_id: str | None = None
    reddit_client_secret: str | None = None
    reddit_user_agent: str = "linux:paktool:v0.1 (niche-research)"

    @field_validator(
        "gemini_api_key",
        "openai_api_key",
        "openai_base_url",
        "reddit_client_id",
        "reddit_client_secret",
        mode="before",
    )
    @classmethod
    def _empty_str_to_none(cls, value: Any) -> Any:
        if isinstance(value, str) and not value.strip():
            return None
        return value

    def ensure_directories(self) -> None:
        """Create parent directories for db_path and export_dir if needed."""
        if self.db_path and self.db_path != ":memory:":
            Path(self.db_path).parent.mkdir(parents=True, exist_ok=True)
        if self.export_dir:
            Path(self.export_dir).mkdir(parents=True, exist_ok=True)


def get_settings() -> Settings:
    """Load settings from environment / `.env` and ensure output directories exist."""
    settings = Settings()
    settings.ensure_directories()
    return settings


__all__ = ["Settings", "get_settings"]
