"""Unit tests for PakTool core contracts: models, config, http_client, and db."""

from __future__ import annotations

import asyncio
import sqlite3
import time
from pathlib import Path

import httpx
import pytest
from pydantic import ValidationError

from paktool.config import Settings, get_settings
from paktool.db import Database
from paktool.http_client import AsyncRateLimitedClient
from paktool.models import (
    AppRecord,
    AppReview,
    CommunityPost,
    KeywordOpportunity,
    PainCluster,
    ResearchRun,
)


# ---------------------------------------------------------------------------
# Models tests
# ---------------------------------------------------------------------------


def test_research_run_defaults_and_mutable_isolation() -> None:
    run1 = ResearchRun(seed_query="invoice maker")
    run2 = ResearchRun(seed_query="habit tracker")

    assert run1.country == "us"
    assert run1.platforms == ["ios", "android"]
    assert run1.sources == ["reddit", "hackernews", "stackexchange"]
    assert run1.subreddits == []
    assert run1.status == "pending"
    assert run1.created_at.endswith("+00:00") or run1.created_at.endswith("Z")
    assert run1.completed_at is None

    run1.platforms.pop()
    run1.subreddits.append("freelance")
    assert run2.platforms == ["ios", "android"]
    assert run2.subreddits == []


def test_models_validation_and_mutable_defaults() -> None:
    kw = KeywordOpportunity(keyword="invoice pdf", source="apple_hints")
    assert kw.opportunity_score == 0.0

    app = AppRecord(platform="ios", store_id="12345", name="Simple Invoice")
    assert app.currency == "USD"
    assert app.has_iap is False

    rev1 = AppReview(
        platform="android",
        app_store_id="com.example.inv",
        review_id="r1",
        rating=1,
        body="Too expensive subscription",
    )
    rev2 = AppReview(
        platform="android",
        app_store_id="com.example.inv",
        review_id="r2",
        rating=2,
        body="Crashes on export",
    )
    rev1.pain_tags.append("pricing")
    assert rev2.pain_tags == []

    post = CommunityPost(
        source="reddit",
        external_id="abc123",
        community="smallbusiness",
        title="Is there an app for offline invoices?",
        is_unsolved_request=True,
    )
    assert post.pain_tags == []

    cluster1 = PainCluster(
        title="Paywall Fatigue",
        problem_summary="Users hate forced weekly subscriptions",
        unsolved_gap="One-time purchase offline invoice app",
        evidence=[{"source": "reddit", "author": "u1", "rating_or_score": "42", "quote": "hate subs", "url": "https://example.com"}],
    )
    cluster2 = PainCluster(
        title="Export Bugs",
        problem_summary="PDF export crashes",
        unsolved_gap="Reliable PDF export",
    )
    cluster1.evidence.append({"source": "ios", "author": "u2", "rating_or_score": "1", "quote": "broken", "url": ""})
    assert cluster2.evidence == []
    assert cluster1.generated_by == "heuristic"

    with pytest.raises(ValidationError):
        AppRecord(platform="windows", store_id="1", name="Bad")  # type: ignore[arg-type]

    with pytest.raises(ValidationError):
        CommunityPost(source="twitter", external_id="1", community="x", title="t")  # type: ignore[arg-type]


# ---------------------------------------------------------------------------
# Config tests
# ---------------------------------------------------------------------------


def test_settings_env_loading_and_directories(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.chdir(tmp_path)
    env_file = tmp_path / ".env"
    env_file.write_text(
        "\n".join(
            [
                f"DB_PATH={tmp_path / 'nested' / 'db' / 'radar.db'}",
                f"EXPORT_DIR={tmp_path / 'nested' / 'exports'}",
                "DEFAULT_COUNTRY=gb",
                "HTTP_TIMEOUT=22.5",
                "HTTP_MAX_CONCURRENCY=4",
                "LLM_PROVIDER=openai",
                "GEMINI_API_KEY=",
                "OPENAI_API_KEY=sk-test-123",
                "UNKNOWN_EXTRA_VAR=ignored",
            ]
        ),
        encoding="utf-8",
    )

    settings = get_settings()
    assert settings.default_country == "gb"
    assert settings.http_timeout == 22.5
    assert settings.http_max_concurrency == 4
    assert settings.llm_provider == "openai"
    assert settings.gemini_api_key is None
    assert settings.openai_api_key == "sk-test-123"
    assert (tmp_path / "nested" / "db").is_dir()
    assert (tmp_path / "nested" / "exports").is_dir()

    monkeypatch.setenv("LLM_PROVIDER", "none")
    env_settings = Settings(_env_file=None)
    assert env_settings.llm_provider == "none"


# ---------------------------------------------------------------------------
# AsyncRateLimitedClient tests
# ---------------------------------------------------------------------------


@pytest.mark.asyncio
async def test_http_client_get_post_get_json_and_close() -> None:
    captured: list[tuple[str, str, dict[str, str]]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        captured.append((request.method, str(request.url), dict(request.headers)))
        if request.method == "POST":
            return httpx.Response(200, json={"posted": request.content.decode("utf-8")})
        return httpx.Response(200, json={"ok": True, "q": request.url.params.get("q")})

    transport = httpx.MockTransport(handler)
    client = AsyncRateLimitedClient(
        timeout=5.0,
        max_concurrency=4,
        min_interval_per_host=0.0,
        max_retries=2,
        backoff_base=0.01,
        transport=transport,
    )
    async with client:
        data = await client.get_json(
            "https://example.com/search",
            params={"q": "invoice"},
            headers={"X-Custom": "abc"},
        )
        assert data == {"ok": True, "q": "invoice"}

        post_resp = await client.post(
            "https://example.com/token",
            data={"grant_type": "client_credentials"},
            auth=("cid", "csec"),
        )
        assert post_resp.status_code == 200
        assert "client_credentials" in post_resp.json()["posted"]

    assert client._client is None
    assert captured[0][2]["x-custom"] == "abc"
    assert "authorization" in captured[1][2]


@pytest.mark.asyncio
async def test_http_client_retries_429_5xx_and_timeouts() -> None:
    attempts = {"retry_endpoint": 0, "timeout_endpoint": 0, "always_500": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        path = request.url.path
        if path == "/flaky":
            attempts["retry_endpoint"] += 1
            if attempts["retry_endpoint"] == 1:
                return httpx.Response(429, headers={"Retry-After": "0.01"})
            if attempts["retry_endpoint"] == 2:
                return httpx.Response(503, text="Service Unavailable")
            return httpx.Response(200, json={"recovered": True})
        if path == "/timeout":
            attempts["timeout_endpoint"] += 1
            if attempts["timeout_endpoint"] < 3:
                raise httpx.ReadTimeout("timed out", request=request)
            return httpx.Response(200, json={"slow_ok": True})
        if path == "/always-fail":
            attempts["always_500"] += 1
            return httpx.Response(500, text="boom")
        if path == "/always-timeout":
            raise httpx.ReadTimeout("still timed out", request=request)
        return httpx.Response(404)

    async with AsyncRateLimitedClient(
        min_interval_per_host=0.0,
        max_retries=3,
        backoff_base=0.01,
        transport=httpx.MockTransport(handler),
    ) as client:
        assert await client.get_json("https://api.example.com/flaky") == {"recovered": True}
        assert attempts["retry_endpoint"] == 3

        assert await client.get_json("https://api.example.com/timeout", timeout=1.0) == {
            "slow_ok": True
        }
        assert attempts["timeout_endpoint"] == 3

        fail_resp = await client.get("https://api.example.com/always-fail")
        assert fail_resp.status_code == 500
        assert attempts["always_500"] == 4

        with pytest.raises(httpx.HTTPStatusError):
            await client.get_json("https://api.example.com/always-fail")

        with pytest.raises(httpx.ReadTimeout):
            await client.get("https://api.example.com/always-timeout")


@pytest.mark.asyncio
async def test_http_client_concurrency_and_per_host_rate_limit() -> None:
    in_flight = 0
    max_seen = 0
    host_timestamps: list[float] = []

    async def handler(request: httpx.Request) -> httpx.Response:
        nonlocal in_flight, max_seen
        in_flight += 1
        max_seen = max(max_seen, in_flight)
        if request.url.host == "same.example.com":
            host_timestamps.append(time.monotonic())
        await asyncio.sleep(0.02)
        in_flight -= 1
        return httpx.Response(200, json={"host": request.url.host})

    async with AsyncRateLimitedClient(
        max_concurrency=2,
        min_interval_per_host=0.05,
        max_retries=0,
        transport=httpx.MockTransport(handler),
    ) as client:
        await asyncio.gather(
            client.get_json("https://same.example.com/1"),
            client.get_json("https://same.example.com/2"),
            client.get_json("https://same.example.com/3"),
            client.get_json("https://other1.example.com/1"),
            client.get_json("https://other2.example.com/1"),
        )

    assert max_seen <= 2
    assert len(host_timestamps) == 3
    assert host_timestamps[1] - host_timestamps[0] >= 0.04
    assert host_timestamps[2] - host_timestamps[1] >= 0.04


# ---------------------------------------------------------------------------
# Database tests
# ---------------------------------------------------------------------------


def test_db_init_wal_foreign_keys_and_run_lifecycle(tmp_path: Path) -> None:
    db_file = tmp_path / "sub" / "dir" / "niche.db"
    db = Database(db_file)
    db.init_db()
    assert db_file.exists()

    with sqlite3.connect(db_file) as conn:
        mode = conn.execute("PRAGMA journal_mode;").fetchone()[0]
        assert str(mode).lower() == "wal"

    run1_id = db.create_run(ResearchRun(seed_query="invoice maker", country="us"))
    run2_id = db.create_run(
        ResearchRun(
            seed_query="habit tracker",
            country="gb",
            platforms=["ios"],
            sources=["reddit"],
            subreddits=["productivity"],
        )
    )
    assert run2_id > run1_id

    run1 = db.get_run(run1_id)
    assert run1 is not None
    assert run1.status == "pending"
    assert run1.completed_at is None

    db.update_run_status(run1_id, "running", progress_message="Searching stores...")
    run1 = db.get_run(run1_id)
    assert run1 is not None
    assert run1.status == "running"
    assert run1.progress_message == "Searching stores..."
    assert run1.completed_at is None

    db.update_run_status(run1_id, "completed", progress_message="Done", completed=True)
    run1 = db.get_run(run1_id)
    assert run1 is not None
    assert run1.status == "completed"
    assert run1.completed_at is not None

    runs = db.list_runs(limit=10)
    assert [r.id for r in runs] == [run2_id, run1_id]
    assert runs[0].subreddits == ["productivity"]
    assert db.get_run(99999) is None


def test_db_save_dedup_query_replace_summary_and_cascade_delete(tmp_path: Path) -> None:
    db = Database(tmp_path / "test.db")
    db.init_db()

    run_id = db.create_run(ResearchRun(seed_query="receipt scanner"))
    other_run_id = db.create_run(ResearchRun(seed_query="other niche"))

    # Empty run summary
    assert db.get_run_summary(run_id) == {
        "keywords": 0,
        "ios_apps": 0,
        "android_apps": 0,
        "reviews": 0,
        "low_star_reviews": 0,
        "community_posts": 0,
        "unsolved_posts": 0,
        "pain_clusters": 0,
    }

    # Keywords upsert & dedup by (run_id, keyword)
    db.save_keywords(
        run_id,
        [
            KeywordOpportunity(
                keyword="receipt scanner",
                source="seed",
                opportunity_score=62.5,
                notes="initial",
            ),
            KeywordOpportunity(
                keyword="offline receipt scanner",
                source="google_suggest",
                opportunity_score=84.0,
                notes="high gap",
            ),
        ],
    )
    db.save_keywords(
        run_id,
        [
            KeywordOpportunity(
                keyword="receipt scanner",
                source="seed",
                opportunity_score=70.0,
                notes="updated",
            )
        ],
    )
    kws = db.get_keywords(run_id)
    assert len(kws) == 2
    assert kws[0].keyword == "offline receipt scanner"
    assert kws[1].opportunity_score == 70.0
    assert kws[1].notes == "updated"

    # Apps upsert & platform filter
    db.save_apps(
        run_id,
        [
            AppRecord(
                platform="ios",
                store_id="111",
                name="ReceiptPro",
                rating=3.5,
                weakness_score=75.0,
            ),
            AppRecord(
                platform="android",
                store_id="com.receipt.app",
                name="ReceiptDroid",
                rating=4.1,
                weakness_score=52.0,
            ),
        ],
    )
    db.save_apps(
        run_id,
        [
            AppRecord(
                platform="ios",
                store_id="111",
                name="ReceiptPro",
                rating=3.5,
                has_iap=True,
                iap_summary="Weekly: $9.99",
                weakness_score=80.0,
            )
        ],
    )
    all_apps = db.get_apps(run_id)
    assert len(all_apps) == 2
    ios_apps = db.get_apps(run_id, platform="ios")
    assert len(ios_apps) == 1
    assert ios_apps[0].has_iap is True
    assert ios_apps[0].iap_summary == "Weekly: $9.99"
    assert len(db.get_apps(run_id, platform="android")) == 1

    # Reviews upsert & filters
    db.save_reviews(
        run_id,
        [
            AppReview(
                platform="ios",
                app_store_id="111",
                app_name="ReceiptPro",
                review_id="rev-1",
                rating=1,
                body="Crashes on CSV export",
                pain_score=85.0,
                pain_tags=["bug_crash", "sync_export"],
            ),
            AppReview(
                platform="android",
                app_store_id="com.receipt.app",
                app_name="ReceiptDroid",
                review_id="rev-2",
                rating=4,
                body="Pretty good overall",
                pain_score=10.0,
                pain_tags=[],
            ),
            AppReview(
                platform="android",
                app_store_id="com.receipt.app",
                app_name="ReceiptDroid",
                review_id="rev-3",
                rating=2,
                body="Forced subscription",
                pain_score=72.0,
                pain_tags=["pricing"],
            ),
        ],
    )
    db.save_reviews(
        run_id,
        [
            AppReview(
                platform="ios",
                app_store_id="111",
                app_name="ReceiptPro",
                review_id="rev-1",
                rating=1,
                body="Crashes on CSV export (updated)",
                pain_score=90.0,
                pain_tags=["bug_crash"],
            )
        ],
    )
    assert len(db.get_reviews(run_id)) == 3
    low_android = db.get_reviews(run_id, max_rating=3, platform="android")
    assert len(low_android) == 1
    assert low_android[0].review_id == "rev-3"

    # Community posts upsert & filters
    db.save_community_posts(
        run_id,
        [
            CommunityPost(
                source="reddit",
                external_id="t3_1",
                community="smallbusiness",
                title="Is there an app to scan receipts offline?",
                pain_score=88.0,
                pain_tags=["unsolved_request", "privacy_offline"],
                is_unsolved_request=True,
            ),
            CommunityPost(
                source="hackernews",
                external_id="hn_1",
                community="hackernews",
                title="Show HN: Receipt OCR",
                pain_score=20.0,
                is_unsolved_request=False,
            ),
        ],
    )
    db.save_community_posts(
        run_id,
        [
            CommunityPost(
                source="reddit",
                external_id="t3_1",
                community="smallbusiness",
                title="Is there an app to scan receipts offline?",
                score=45,
                pain_score=92.0,
                pain_tags=["unsolved_request"],
                is_unsolved_request=True,
            )
        ],
    )
    assert len(db.get_community_posts(run_id)) == 2
    unsolved_reddit = db.get_community_posts(run_id, source="reddit", only_unsolved=True)
    assert len(unsolved_reddit) == 1
    assert unsolved_reddit[0].score == 45

    # Pain clusters replace
    db.replace_pain_clusters(
        other_run_id,
        [
            PainCluster(
                title="Other Run Cluster",
                problem_summary="Should remain untouched",
                unsolved_gap="Other gap",
            )
        ],
    )
    db.replace_pain_clusters(
        run_id,
        [
            PainCluster(
                title="Temporary Cluster",
                problem_summary="Old",
                unsolved_gap="Old gap",
                opportunity_score=10.0,
            )
        ],
    )
    db.replace_pain_clusters(
        run_id,
        [
            PainCluster(
                title="Offline No-Sub Scanner",
                problem_summary="Users want one-time local OCR",
                unsolved_gap="Privacy-first receipt scanner",
                severity_score=85.0,
                willingness_to_pay_score=78.0,
                opportunity_score=83.0,
                mention_count=12,
                suggested_mvp="Local OCR + CSV export",
                evidence=[{"source": "reddit", "author": "u1", "rating_or_score": "45", "quote": "need offline", "url": ""}],
                generated_by="heuristic",
            )
        ],
    )
    clusters = db.get_pain_clusters(run_id)
    assert len(clusters) == 1
    assert clusters[0].title == "Offline No-Sub Scanner"
    assert len(db.get_pain_clusters(other_run_id)) == 1

    # Summary check
    assert db.get_run_summary(run_id) == {
        "keywords": 2,
        "ios_apps": 1,
        "android_apps": 1,
        "reviews": 3,
        "low_star_reviews": 2,
        "community_posts": 2,
        "unsolved_posts": 1,
        "pain_clusters": 1,
    }

    # Delete run cascades to all child tables while leaving other_run_id intact
    assert db.delete_run(run_id) is True
    assert db.delete_run(run_id) is False
    assert db.get_run(run_id) is None
    assert db.get_keywords(run_id) == []
    assert db.get_apps(run_id) == []
    assert db.get_reviews(run_id) == []
    assert db.get_community_posts(run_id) == []
    assert db.get_pain_clusters(run_id) == []
    assert len(db.get_pain_clusters(other_run_id)) == 1


def test_db_failed_status_and_memory_mode() -> None:
    db = Database(":memory:")
    db.init_db()
    run_id = db.create_run(ResearchRun(seed_query="bad query"))
    db.update_run_status(
        run_id,
        "failed",
        progress_message="Aborted",
        error_message="Network failure",
        completed=True,
    )
    run = db.get_run(run_id)
    assert run is not None
    assert run.status == "failed"
    assert run.error_message == "Network failure"
    assert run.completed_at is not None

    # In-batch duplicate deduplication check
    db.save_keywords(
        run_id,
        [
            KeywordOpportunity(keyword="dup kw", source="seed", opportunity_score=10.0),
            KeywordOpportunity(keyword="dup kw", source="hints", opportunity_score=55.0),
        ],
    )
    kws = db.get_keywords(run_id)
    assert len(kws) == 1
    assert kws[0].opportunity_score == 55.0
