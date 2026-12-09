"""Pydantic v2 data contracts for PakTool."""

from __future__ import annotations

from datetime import datetime, timezone
from typing import Literal

from pydantic import BaseModel, Field

Platform = Literal["ios", "android"]
CommunitySource = Literal["reddit", "hackernews", "stackexchange"]


def utc_now_iso() -> str:
    """Return current UTC timestamp in ISO-8601 format."""
    return datetime.now(timezone.utc).isoformat()


class ResearchRun(BaseModel):
    """Represents a niche research or chart-scan execution run."""

    id: int | None = None
    seed_query: str
    country: str = "us"
    platforms: list[Platform] = Field(default_factory=lambda: ["ios", "android"])
    sources: list[CommunitySource] = Field(
        default_factory=lambda: ["reddit", "hackernews", "stackexchange"]
    )
    subreddits: list[str] = Field(default_factory=list)
    status: Literal["pending", "running", "completed", "failed"] = "pending"
    progress_message: str = ""
    error_message: str | None = None
    created_at: str = Field(default_factory=utc_now_iso)
    completed_at: str | None = None


class KeywordOpportunity(BaseModel):
    """ASO keyword expansion candidate with cross-store gap metrics."""

    id: int | None = None
    run_id: int | None = None
    keyword: str
    source: str
    country: str = "us"
    ios_app_count: int = 0
    android_app_count: int = 0
    avg_top_rating: float = 0.0
    stale_app_count: int = 0
    low_rating_app_count: int = 0
    monetized_app_count: int = 0
    opportunity_score: float = 0.0
    notes: str = ""


class AppRecord(BaseModel):
    """App Store or Google Play app metadata and weakness signals."""

    id: int | None = None
    run_id: int | None = None
    platform: Platform
    store_id: str
    name: str
    developer: str = ""
    category: str = ""
    rating: float = 0.0
    rating_count: int = 0
    price: float = 0.0
    currency: str = "USD"
    has_iap: bool = False
    iap_summary: str = ""
    installs: str = ""
    last_updated: str | None = None
    url: str = ""
    description: str = ""
    matched_keyword: str = ""
    weakness_score: float = 0.0


class AppReview(BaseModel):
    """App Store or Google Play customer review with pain scoring."""

    id: int | None = None
    run_id: int | None = None
    platform: Platform
    app_store_id: str
    app_name: str = ""
    review_id: str
    rating: int
    title: str = ""
    body: str
    author: str = ""
    reviewed_at: str | None = None
    pain_score: float = 0.0
    pain_tags: list[str] = Field(default_factory=list)


class CommunityPost(BaseModel):
    """Community thread or comment expressing user frustration or unsolved needs."""

    id: int | None = None
    run_id: int | None = None
    source: CommunitySource
    external_id: str
    community: str
    title: str
    body: str = ""
    url: str = ""
    author: str = ""
    score: int = 0
    num_comments: int = 0
    created_at: str | None = None
    matched_query: str = ""
    pain_score: float = 0.0
    pain_tags: list[str] = Field(default_factory=list)
    is_unsolved_request: bool = False


class PainCluster(BaseModel):
    """Synthesized pain-point cluster and corresponding MVP opportunity."""

    id: int | None = None
    run_id: int | None = None
    title: str
    problem_summary: str
    unsolved_gap: str
    target_audience: str = ""
    severity_score: float = 0.0
    willingness_to_pay_score: float = 0.0
    opportunity_score: float = 0.0
    mention_count: int = 1
    suggested_mvp: str = ""
    evidence: list[dict[str, str]] = Field(default_factory=list)
    generated_by: Literal["llm", "heuristic", "antigravity"] = "heuristic"


__all__ = [
    "Platform",
    "CommunitySource",
    "ResearchRun",
    "KeywordOpportunity",
    "AppRecord",
    "AppReview",
    "CommunityPost",
    "PainCluster",
    "utc_now_iso",
]
