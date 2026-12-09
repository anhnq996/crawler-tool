"""Unit and integration tests for analyzer, pipeline, exporter, CLI, and FastAPI web UI."""

from __future__ import annotations

import io
import zipfile
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

import pytest
from fastapi.testclient import TestClient
from typer.testing import CliRunner

from paktool.analyzer import analyze_pain_points, heuristic_cluster_pain_points
from paktool.cli import app as cli_app
from paktool.config import Settings
from paktool.db import Database
from paktool.exporter import export_run_csv, export_run_markdown
from paktool.models import (
    AppRecord,
    AppReview,
    CommunityPost,
    KeywordOpportunity,
    PainCluster,
    ResearchRun,
)
from paktool.pipeline import run_chart_scan_pipeline, run_research_pipeline
from paktool.web.app import app as web_app


def _sample_dataset() -> tuple[
    list[KeywordOpportunity],
    list[AppRecord],
    list[AppReview],
    list[CommunityPost],
]:
    keywords = [
        KeywordOpportunity(
            keyword="invoice maker",
            source="seed",
            country="us",
            ios_app_count=3,
            android_app_count=2,
            avg_top_rating=3.8,
            stale_app_count=2,
            low_rating_app_count=2,
            monetized_app_count=4,
            opportunity_score=74.5,
            notes="Monetized: 4/5 | Weak (<4.2★): 2",
        ),
        KeywordOpportunity(
            keyword="offline invoice app",
            source="google_suggest",
            country="us",
            ios_app_count=2,
            android_app_count=1,
            avg_top_rating=3.9,
            stale_app_count=1,
            low_rating_app_count=1,
            monetized_app_count=2,
            opportunity_score=68.0,
            notes="Monetized: 2/3",
        ),
    ]
    apps = [
        AppRecord(
            platform="ios",
            store_id="1001",
            name="InvoicePro",
            developer="Acme Mobile",
            category="Business",
            rating=3.6,
            rating_count=420,
            price=0.0,
            has_iap=True,
            iap_summary="Monthly Pro: $14.99",
            last_updated="2023-05-01T00:00:00+00:00",
            url="https://apps.apple.com/us/app/id1001",
            matched_keyword="invoice maker",
            weakness_score=72.0,
        ),
        AppRecord(
            platform="android",
            store_id="com.acme.invoice",
            name="QuickBill Android",
            developer="Acme Mobile",
            category="Business",
            rating=3.9,
            rating_count=850,
            price=4.99,
            has_iap=False,
            last_updated="2024-01-15T00:00:00+00:00",
            url="https://play.google.com/store/apps/details?id=com.acme.invoice",
            matched_keyword="invoice maker",
            weakness_score=58.0,
        ),
    ]
    reviews = [
        AppReview(
            platform="ios",
            app_store_id="1001",
            app_name="InvoicePro",
            review_id="r1",
            rating=1,
            title="Too expensive subscription",
            body="Requires $15/month subscription just to export PDF invoices. I would pay a one-time fee instead.",
            author="Alice",
            pain_score=78.0,
            pain_tags=["pricing", "willingness_to_pay", "sync_export"],
        ),
        AppReview(
            platform="ios",
            app_store_id="1001",
            app_name="InvoicePro",
            review_id="r2",
            rating=2,
            title="Monthly fee is ridiculous",
            body="Overpriced subscription and paywall blocks basic PDF invoice export.",
            author="Bob",
            pain_score=66.0,
            pain_tags=["pricing", "ads_paywall", "sync_export"],
        ),
        AppReview(
            platform="android",
            app_store_id="com.acme.invoice",
            app_name="QuickBill Android",
            review_id="r3",
            rating=1,
            title="Crashes offline",
            body="App crashes when creating client estimates offline without internet access.",
            author="Charlie",
            pain_score=72.0,
            pain_tags=["bug_crash", "privacy_offline"],
        ),
        AppReview(
            platform="android",
            app_store_id="com.acme.invoice",
            app_name="QuickBill Android",
            review_id="r4",
            rating=2,
            title="Forced login and no offline mode",
            body="Requires login and internet even for local client drafts, then freezes.",
            author="Dana",
            pain_score=64.0,
            pain_tags=["privacy_offline", "bug_crash"],
        ),
    ]
    posts = [
        CommunityPost(
            source="reddit",
            external_id="red1",
            community="smallbusiness",
            title="Is there an app for simple offline invoice PDF export without subscription?",
            body="Tired of expensive monthly fees. Happy to pay $20 one-time for clean PDF invoices.",
            url="https://reddit.com/r/smallbusiness/comments/red1",
            author="freelancer99",
            score=48,
            num_comments=19,
            matched_query="invoice maker",
            pain_score=84.0,
            pain_tags=["unsolved_request", "willingness_to_pay", "pricing", "privacy_offline"],
            is_unsolved_request=True,
        ),
        CommunityPost(
            source="hackernews",
            external_id="hn1",
            community="ask_hn",
            title="Ask HN: Looking for an app to send contractor invoices without vendor lock-in",
            body="Need CSV and PDF export without cloud account.",
            url="https://news.ycombinator.com/item?id=hn1",
            author="indie_dev",
            score=32,
            num_comments=14,
            matched_query="invoice maker",
            pain_score=71.0,
            pain_tags=["unsolved_request", "sync_export", "privacy_offline"],
            is_unsolved_request=True,
        ),
    ]
    return keywords, apps, reviews, posts


def _populate_db_run(db: Database, seed_query: str = "invoice maker") -> int:
    keywords, apps, reviews, posts = _sample_dataset()
    run_id = db.create_run(
        ResearchRun(
            seed_query=seed_query,
            country="us",
            platforms=["ios", "android"],
            sources=["reddit", "hackernews", "stackexchange"],
            status="completed",
            progress_message="Completed test run",
        )
    )
    db.save_keywords(run_id, keywords)
    db.save_apps(run_id, apps)
    db.save_reviews(run_id, reviews)
    db.save_community_posts(run_id, posts)
    clusters = heuristic_cluster_pain_points(
        seed_query, keywords, apps, reviews, posts
    )
    db.replace_pain_clusters(run_id, clusters)
    return run_id


def test_heuristic_clustering_zero_api_keys() -> None:
    keywords, apps, reviews, posts = _sample_dataset()
    clusters = heuristic_cluster_pain_points(
        "invoice maker", keywords, apps, reviews, posts, max_clusters=6
    )

    assert len(clusters) >= 2
    assert all(c.generated_by == "heuristic" for c in clusters)
    assert all(0.0 <= c.severity_score <= 100.0 for c in clusters)
    assert all(0.0 <= c.willingness_to_pay_score <= 100.0 for c in clusters)
    assert all(0.0 <= c.opportunity_score <= 100.0 for c in clusters)
    assert clusters == sorted(
        clusters,
        key=lambda c: (c.opportunity_score, c.severity_score, c.mention_count),
        reverse=True,
    )

    top_cluster = clusters[0]
    assert top_cluster.problem_summary
    assert top_cluster.unsolved_gap
    assert top_cluster.suggested_mvp
    assert top_cluster.mention_count >= 1
    assert 1 <= len(top_cluster.evidence) <= 5
    for ev in top_cluster.evidence:
        assert set(ev.keys()) >= {"source", "author", "rating_or_score", "quote", "url"}
        assert all(isinstance(v, str) for v in ev.values())

    # Empty inputs return empty list cleanly
    assert heuristic_cluster_pain_points("empty", [], [], [], []) == []

    # URLs and HN boilerplate tokens must not leak into cluster titles or suggested MVPs
    noisy_posts = [
        CommunityPost(
            source="hackernews",
            external_id="hn-url-1",
            community="show_hn",
            title="Show HN: Launch HN billing demo https://www.github.com/acme/billing",
            body="Check https://www.google.com/search?q=billing — subscription billing sucks without pdf export",
            pain_score=65.0,
            pain_tags=["pricing", "sync_export"],
            is_unsolved_request=False,
        ),
        CommunityPost(
            source="hackernews",
            external_id="hn-url-2",
            community="ask_hn",
            title="Ask HN: Launch alternative via https://www.github.com/acme/other",
            body="See www.google.com/docs for pdf export issues and subscription pricing pain",
            pain_score=60.0,
            pain_tags=["pricing", "sync_export"],
            is_unsolved_request=False,
        ),
    ]
    cleaned_clusters = heuristic_cluster_pain_points(
        "billing", [], [], [], noisy_posts, max_clusters=4
    )
    assert cleaned_clusters
    for cl in cleaned_clusters:
        title_lower = cl.title.lower()
        tail_mvp = cl.suggested_mvp.split("around:")[-1].lower()
        tail_gap = cl.unsolved_gap.split("terms:")[-1].lower()
        for bad_tok in ("https", "www", "github", "google", "launch", "show", "ask"):
            for section in (title_lower, tail_mvp, tail_gap):
                assert bad_tok not in section.replace("/", " ").replace(",", " ").split()


@pytest.mark.asyncio
async def test_analyze_pain_points_llm_and_graceful_fallback(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    keywords, apps, reviews, posts = _sample_dataset()

    # 1. Auto without keys -> heuristic
    no_key_settings = Settings(db_path=":memory:", llm_provider="auto")
    clusters_auto = await analyze_pain_points(
        "invoice maker", keywords, apps, reviews, posts, no_key_settings, use_llm=True
    )
    assert clusters_auto
    assert all(c.generated_by == "heuristic" for c in clusters_auto)

    # 2. Gemini mocked success
    gemini_json = (
        '{"clusters": [{"title": "One-Time Offline Invoice Tool", '
        '"problem_summary": "Users hate recurring fees for basic PDF export.", '
        '"unsolved_gap": "No simple one-time offline invoice app.", '
        '"target_audience": "Freelancers", "severity_score": 82, '
        '"willingness_to_pay_score": 88, "opportunity_score": 85, '
        '"mention_count": 4, "suggested_mvp": "Offline PDF generator with one-time price", '
        '"evidence": [{"source": "ios:InvoicePro", "author": "Alice", '
        '"rating_or_score": "1★", "quote": "Requires $15/month subscription", "url": ""}]}]}'
    )
    fake_genai_client = MagicMock()
    fake_genai_client.models.generate_content.return_value = SimpleNamespace(text=gemini_json)
    monkeypatch.setattr("google.genai.Client", lambda api_key: fake_genai_client)

    gemini_settings = Settings(
        db_path=":memory:", llm_provider="auto", gemini_api_key="fake-gemini-key"
    )
    clusters_gemini = await analyze_pain_points(
        "invoice maker", keywords, apps, reviews, posts, gemini_settings, use_llm=True
    )
    assert len(clusters_gemini) == 1
    assert clusters_gemini[0].generated_by == "llm"
    assert clusters_gemini[0].title == "One-Time Offline Invoice Tool"

    # 3. Gemini error -> falls back gracefully to heuristic
    broken_genai_client = MagicMock()
    broken_genai_client.models.generate_content.side_effect = RuntimeError("quota exceeded")
    monkeypatch.setattr("google.genai.Client", lambda api_key: broken_genai_client)

    clusters_fallback = await analyze_pain_points(
        "invoice maker", keywords, apps, reviews, posts, gemini_settings, use_llm=True
    )
    assert clusters_fallback
    assert all(c.generated_by == "heuristic" for c in clusters_fallback)

    # 4. OpenAI mocked invalid JSON -> falls back gracefully to heuristic
    fake_oai = MagicMock()
    fake_oai.__aenter__ = AsyncMock(return_value=fake_oai)
    fake_oai.__aexit__ = AsyncMock(return_value=None)
    fake_oai.chat.completions.create = AsyncMock(
        return_value=SimpleNamespace(
            choices=[SimpleNamespace(message=SimpleNamespace(content="not json"))]
        )
    )
    monkeypatch.setattr("openai.AsyncOpenAI", lambda **kwargs: fake_oai)

    openai_settings = Settings(
        db_path=":memory:", llm_provider="openai", openai_api_key="fake-oai-key"
    )
    clusters_oai_fb = await analyze_pain_points(
        "invoice maker", keywords, apps, reviews, posts, openai_settings, use_llm=True
    )
    assert clusters_oai_fb
    assert all(c.generated_by == "heuristic" for c in clusters_oai_fb)


@pytest.mark.asyncio
async def test_run_research_and_chart_scan_pipelines_mocked(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    db = Database(tmp_path / "pipeline.db")
    db.init_db()
    settings = Settings(db_path=str(db.db_path), llm_provider="none")

    ios_app = AppRecord(
        platform="ios",
        store_id="1001",
        name="InvoicePro",
        rating=3.7,
        rating_count=200,
        has_iap=False,
        url="https://apps.apple.com/us/app/id1001",
        matched_keyword="invoice maker",
        weakness_score=65.0,
    )
    android_app = AppRecord(
        platform="android",
        store_id="com.acme.invoice",
        name="QuickBill Android",
        rating=3.9,
        rating_count=300,
        price=2.99,
        url="https://play.google.com/store/apps/details?id=com.acme.invoice",
        matched_keyword="invoice maker",
        weakness_score=55.0,
    )
    ios_rev = AppReview(
        platform="ios",
        app_store_id="1001",
        app_name="InvoicePro",
        review_id="ios-rev-1",
        rating=1,
        title="Expensive paywall",
        body="Too expensive subscription and crashes on PDF export.",
        author="Sam",
        pain_score=0.0,
        pain_tags=[],
    )
    android_rev = AppReview(
        platform="android",
        app_store_id="com.acme.invoice",
        app_name="QuickBill Android",
        review_id="and-rev-1",
        rating=2,
        title="",
        body="Needs offline mode and crashes when exporting.",
        author="Lee",
        pain_score=0.0,
        pain_tags=[],
    )
    hn_post = CommunityPost(
        source="hackernews",
        external_id="hn-99",
        community="ask_hn",
        title="Is there an app for simple offline invoicing?",
        body="Tired of bloated subscription tools.",
        url="https://news.ycombinator.com/item?id=99",
        score=21,
        num_comments=9,
        pain_score=70.0,
        pain_tags=["unsolved_request", "pricing", "privacy_offline"],
        is_unsolved_request=True,
    )

    monkeypatch.setattr(
        "paktool.pipeline.expand_keywords",
        AsyncMock(return_value=[("invoice maker", "seed"), ("offline invoice", "apple_hints")]),
    )
    monkeypatch.setattr(
        "paktool.pipeline.search_ios_apps",
        AsyncMock(return_value=[ios_app]),
    )
    monkeypatch.setattr(
        "paktool.pipeline.search_android_apps",
        AsyncMock(return_value=[android_app]),
    )
    monkeypatch.setattr(
        "paktool.pipeline.fetch_ios_app_enrichment",
        AsyncMock(return_value=(["Monthly Pro: $14.99"], [ios_rev])),
    )
    monkeypatch.setattr(
        "paktool.pipeline.fetch_android_reviews",
        AsyncMock(return_value=[android_rev]),
    )
    # Simulate Reddit raising while HN succeeds and StackExchange returns empty
    monkeypatch.setattr(
        "paktool.pipeline.search_reddit_pain_posts",
        AsyncMock(side_effect=RuntimeError("reddit temporary timeout")),
    )
    monkeypatch.setattr(
        "paktool.pipeline.search_hn_pain_posts",
        AsyncMock(return_value=[hn_post]),
    )
    monkeypatch.setattr(
        "paktool.pipeline.search_stackexchange_pain_posts",
        AsyncMock(return_value=[]),
    )

    run_id = await run_research_pipeline(
        seed_query="invoice maker",
        db=db,
        settings=settings,
        max_keywords=2,
        max_apps_per_keyword=3,
        max_apps_for_reviews=4,
        use_llm=False,
    )

    run = db.get_run(run_id)
    assert run is not None
    assert run.status == "completed"
    summary = db.get_run_summary(run_id)
    assert summary["keywords"] == 2
    assert summary["ios_apps"] == 1
    assert summary["android_apps"] == 1
    assert summary["reviews"] == 2
    assert summary["community_posts"] == 1
    assert summary["pain_clusters"] >= 1

    # Verify iOS app IAP enrichment updated has_iap + iap_summary in SQLite
    saved_ios = db.get_apps(run_id, platform="ios")
    assert saved_ios[0].has_iap is True
    assert "Monthly Pro: $14.99" in saved_ios[0].iap_summary

    # Verify score_pain_text was applied to raw reviews
    saved_reviews = db.get_reviews(run_id)
    assert all(r.pain_score > 0 for r in saved_reviews)
    assert any("pricing" in r.pain_tags for r in saved_reviews)

    # Also test chart scan pipeline
    monkeypatch.setattr(
        "paktool.pipeline.fetch_ios_top_charts",
        AsyncMock(return_value=[ios_app]),
    )
    chart_run_id = await run_chart_scan_pipeline(
        category="productivity",
        chart="topgrossing",
        db=db,
        settings=settings,
        limit=5,
        max_apps_for_reviews=2,
        use_llm=False,
    )
    chart_run = db.get_run(chart_run_id)
    assert chart_run is not None
    assert chart_run.seed_query == "[chart:topgrossing:productivity]"
    assert chart_run.status == "completed"
    assert db.get_run_summary(chart_run_id)["pain_clusters"] >= 1


def test_exporters_markdown_and_csv(tmp_path: Path) -> None:
    db = Database(tmp_path / "export.db")
    db.init_db()
    run_id = _populate_db_run(db)

    md_path = export_run_markdown(db, run_id, output_path=tmp_path / "report.md")
    assert md_path.exists()
    md_text = md_path.read_text(encoding="utf-8")
    assert "# PakTool Niche & Pain-Point Report: invoice maker" in md_text
    assert "## 1. Overview" in md_text
    assert "## 2. Top Pain Clusters & App Ideas" in md_text
    assert "## 3. Top Keyword & ASO Gaps" in md_text
    assert "## 4. Weakest Monetized Apps" in md_text
    assert "## 5. Top Unsolved Community Pain Posts" in md_text
    assert "## 6. Sample 1★–3★ Store Reviews" in md_text
    assert "InvoicePro" in md_text

    csv_dir = tmp_path / "csv_out"
    csv_paths = export_run_csv(db, run_id, output_dir=csv_dir)
    expected_names = {
        "keywords.csv",
        "apps.csv",
        "reviews.csv",
        "community_posts.csv",
        "pain_clusters.csv",
    }
    assert {p.name for p in csv_paths} == expected_names
    assert all(p.exists() and p.stat().st_size > 0 for p in csv_paths)

    # Also verify empty review titles (like Android reviews) omit malformed ****:
    db.save_reviews(
        run_id,
        [
            AppReview(
                platform="android",
                app_store_id="com.acme.invoice",
                app_name="QuickBill Android",
                review_id="r-empty-title",
                rating=1,
                title="",
                body="Very disappointing export failure.",
                author="Eve",
                pain_score=55.0,
                pain_tags=["bug_crash"],
            )
        ],
    )
    md_path2 = export_run_markdown(db, run_id, output_path=tmp_path / "report2.md")
    md_text2 = md_path2.read_text(encoding="utf-8")
    assert "****:" not in md_text2
    assert "> Very disappointing export failure." in md_text2

    with pytest.raises(ValueError):
        export_run_markdown(db, 99999, output_path=tmp_path / "missing.md")


def test_cli_help_list_runs_and_export(tmp_path: Path) -> None:
    runner = CliRunner()
    db_file = tmp_path / "cli.db"
    db = Database(db_file)
    db.init_db()
    run_id = _populate_db_run(db)

    for args in (
        ["--help"],
        ["research", "--help"],
        ["scan-charts", "--help"],
        ["analyze", "--help"],
        ["export", "--help"],
        ["list-runs", "--help"],
        ["serve", "--help"],
    ):
        res = runner.invoke(cli_app, args)
        assert res.exit_code == 0, res.output

    list_res = runner.invoke(cli_app, ["list-runs", "--db", str(db_file)])
    assert list_res.exit_code == 0
    assert "invoice maker" in list_res.output

    md_out = tmp_path / "cli_report.md"
    exp_md = runner.invoke(
        cli_app,
        ["export", str(run_id), "--format", "md", "--out", str(md_out), "--db", str(db_file)],
    )
    assert exp_md.exit_code == 0, exp_md.output
    assert md_out.exists()

    csv_out = tmp_path / "cli_csv"
    exp_csv = runner.invoke(
        cli_app,
        ["export", str(run_id), "--format", "csv", "--out", str(csv_out), "--db", str(db_file)],
    )
    assert exp_csv.exit_code == 0, exp_csv.output
    assert (csv_out / "pain_clusters.csv").exists()

    reanalyze = runner.invoke(
        cli_app,
        ["analyze", str(run_id), "--no-llm", "--db", str(db_file)],
    )
    assert reanalyze.exit_code == 0, reanalyze.output


def test_web_dashboard_routes(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    db_file = tmp_path / "web.db"
    monkeypatch.setenv("DB_PATH", str(db_file))
    db = Database(db_file)
    db.init_db()
    run_id = _populate_db_run(db)

    # Clear explicit override if any
    if hasattr(web_app.state, "db"):
        delattr(web_app.state, "db")

    with TestClient(web_app) as client:
        # GET /
        home_resp = client.get("/")
        assert home_resp.status_code == 200
        assert "New Niche Research" in home_resp.text
        assert "Category Chart Scan" in home_resp.text
        assert "invoice maker" in home_resp.text

        # GET /runs/{id}
        detail_resp = client.get(f"/runs/{run_id}")
        assert detail_resp.status_code == 200
        assert "Pain Clusters" in detail_resp.text
        assert "InvoicePro" in detail_resp.text

        # Filter community tab for unsolved requests on reddit
        filtered_resp = client.get(
            f"/runs/{run_id}?tab=community&source=reddit&unsolved_only=true"
        )
        assert filtered_resp.status_code == 200
        assert "smallbusiness" in filtered_resp.text

        # GET /api/runs/{id}/status
        status_resp = client.get(f"/api/runs/{run_id}/status")
        assert status_resp.status_code == 200
        payload = status_resp.json()
        assert payload["status"] == "completed"
        assert payload["summary"]["keywords"] == 2
        assert payload["summary"]["pain_clusters"] >= 1

        # GET /api/runs/{id}/export?format=md
        md_resp = client.get(f"/api/runs/{run_id}/export?format=md")
        assert md_resp.status_code == 200
        assert "text/markdown" in md_resp.headers["content-type"]
        assert "# PakTool Niche & Pain-Point Report: invoice maker" in md_resp.text

        # GET /api/runs/{id}/export?format=csv
        csv_resp = client.get(f"/api/runs/{run_id}/export?format=csv")
        assert csv_resp.status_code == 200
        assert "application/zip" in csv_resp.headers["content-type"]
        with zipfile.ZipFile(io.BytesIO(csv_resp.content)) as zf:
            assert set(zf.namelist()) == {
                "keywords.csv",
                "apps.csv",
                "reviews.csv",
                "community_posts.csv",
                "pain_clusters.csv",
            }

        # POST /runs validation error on empty seed
        bad_post = client.post("/runs", data={"seed_query": "   "})
        assert bad_post.status_code == 400

        # POST /runs valid creates pending run & redirects (mocking pipeline)
        async def _fake_research(**kwargs):
            rid = kwargs["existing_run_id"]
            kwargs["db"].update_run_status(rid, "completed", progress_message="Mock done", completed=True)
            return rid

        monkeypatch.setattr("paktool.web.app.run_research_pipeline", _fake_research)
        post_resp = client.post(
            "/runs",
            data={"seed_query": "habit tracker", "country": "us", "platforms": ["ios"]},
            follow_redirects=False,
        )
        assert post_resp.status_code == 303
        assert post_resp.headers["location"].startswith("/runs/")

        # POST /runs/scan-charts
        async def _fake_chart(**kwargs):
            rid = kwargs["existing_run_id"]
            kwargs["db"].update_run_status(rid, "completed", progress_message="Mock chart done", completed=True)
            return rid

        monkeypatch.setattr("paktool.web.app.run_chart_scan_pipeline", _fake_chart)
        chart_resp = client.post(
            "/runs/scan-charts",
            data={"category": "productivity", "chart": "topgrossing", "country": "us"},
            follow_redirects=False,
        )
        assert chart_resp.status_code == 303
        assert chart_resp.headers["location"].startswith("/runs/")

        # POST /runs/{id}/analyze
        reanalyze_resp = client.post(f"/runs/{run_id}/analyze", follow_redirects=False)
        assert reanalyze_resp.status_code == 303

        # POST /runs/{id}/delete
        del_resp = client.post(f"/runs/{run_id}/delete", follow_redirects=False)
        assert del_resp.status_code == 303
        assert del_resp.headers["location"] == "/"
        assert client.get(f"/runs/{run_id}").status_code == 404
        assert client.get("/api/runs/99999/status").status_code == 404
        assert client.get("/api/runs/99999/export?format=md").status_code == 404


@pytest.mark.asyncio
async def test_pipeline_fatal_error_marks_failed(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    db = Database(tmp_path / "fatal.db")
    db.init_db()
    settings = Settings(db_path=str(db.db_path), llm_provider="none")

    monkeypatch.setattr(
        "paktool.pipeline.expand_keywords",
        AsyncMock(side_effect=RuntimeError("boom fatal error")),
    )

    run_id = await run_research_pipeline(
        seed_query="broken niche",
        db=db,
        settings=settings,
        use_llm=False,
    )
    run = db.get_run(run_id)
    assert run is not None
    assert run.status == "failed"
    assert run.error_message is not None
    assert "boom fatal error" in run.error_message


def test_cli_research_and_scan_charts_mocked(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    runner = CliRunner()
    db_file = tmp_path / "cli_run.db"
    export_dir = tmp_path / "exports"
    monkeypatch.setenv("EXPORT_DIR", str(export_dir))

    async def _fake_research(**kwargs):
        db: Database = kwargs["db"]
        rid = db.create_run(
            ResearchRun(
                seed_query=kwargs["seed_query"],
                country=kwargs["country"],
                platforms=kwargs["platforms"],
                sources=kwargs["sources"],
                status="completed",
                progress_message="Mocked research complete",
            )
        )
        db.save_keywords(
            rid,
            [KeywordOpportunity(keyword=kwargs["seed_query"], source="seed", opportunity_score=77.0)],
        )
        db.replace_pain_clusters(
            rid,
            [
                PainCluster(
                    title="Mock Cluster",
                    problem_summary="Users dislike bloated tools.",
                    unsolved_gap="Need fast lightweight workflow.",
                    opportunity_score=80.0,
                    severity_score=75.0,
                    willingness_to_pay_score=70.0,
                    suggested_mvp="Lightweight offline app",
                )
            ],
        )
        return rid

    async def _fake_chart(**kwargs):
        db: Database = kwargs["db"]
        return db.create_run(
            ResearchRun(
                seed_query=f"[chart:{kwargs['chart']}:{kwargs['category']}]",
                country=kwargs["country"],
                status="completed",
                progress_message="Mocked chart complete",
            )
        )

    monkeypatch.setattr("paktool.cli.run_research_pipeline", _fake_research)
    monkeypatch.setattr("paktool.cli.run_chart_scan_pipeline", _fake_chart)

    res = runner.invoke(
        cli_app,
        [
            "research",
            "focus timer",
            "--platform",
            "ios,android",
            "--source",
            "reddit,hackernews",
            "--no-llm",
            "--export",
            "md",
            "--db",
            str(db_file),
        ],
    )
    assert res.exit_code == 0, res.output
    assert "focus timer" in res.output
    assert list(export_dir.glob("*.md"))

    chart_res = runner.invoke(
        cli_app,
        [
            "scan-charts",
            "--category",
            "productivity",
            "--chart",
            "topgrossing",
            "--no-llm",
            "--db",
            str(db_file),
        ],
    )
    assert chart_res.exit_code == 0, chart_res.output
    assert "[chart:topgrossing:productivity]" in chart_res.output


def test_antigravity_ai_pack_and_cluster_import_cli_and_web(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    import json
    from paktool.exporter import export_ai_pack, import_pain_clusters_json

    db_file = tmp_path / "ag_pack.db"
    export_dir = tmp_path / "exports"
    monkeypatch.setenv("DB_PATH", str(db_file))
    monkeypatch.setenv("EXPORT_DIR", str(export_dir))

    db = Database(db_file)
    db.init_db()
    run_id = _populate_db_run(db)

    # 1. export_ai_pack creates Antigravity-ready prompt + raw evidence Markdown
    pack_path = export_ai_pack(db, run_id)
    assert pack_path.exists()
    pack_text = pack_path.read_text(encoding="utf-8")
    assert "Antigravity Analysis Prompt" in pack_text
    assert f"paktool import-clusters {run_id}" in pack_text
    assert "invoice maker" in pack_text
    assert "Monthly Pro: $14.99" in pack_text
    assert "Requires $15/month subscription" in pack_text
    assert "[UNSOLVED]" in pack_text

    # 2. import_pain_clusters_json accepts array or {"clusters": [...]} and tags as antigravity
    clusters_json = tmp_path / "clusters_array.json"
    clusters_json.write_text(
        json.dumps(
            [
                {
                    "title": "Offline One-Time Invoice App",
                    "problem_summary": "Freelancers refuse forced monthly subscriptions for simple PDF invoices.",
                    "unsolved_gap": "No simple offline iOS/Android invoice app with one-time unlock.",
                    "target_audience": "Solo contractors",
                    "severity_score": 88,
                    "willingness_to_pay_score": 92,
                    "opportunity_score": 90,
                    "mention_count": 6,
                    "suggested_mvp": "Offline PDF generator with $19 lifetime unlock",
                    "evidence": [
                        {
                            "source": "reddit:smallbusiness",
                            "author": "freelancer99",
                            "rating_or_score": "score 48",
                            "quote": "Happy to pay $20 one-time for clean PDF invoices.",
                            "url": "https://reddit.com/r/smallbusiness/comments/red1",
                        }
                    ],
                }
            ]
        ),
        encoding="utf-8",
    )
    imported = import_pain_clusters_json(db, run_id, clusters_json)
    assert len(imported) == 1
    assert imported[0].generated_by == "antigravity"
    assert db.get_pain_clusters(run_id)[0].title == "Offline One-Time Invoice App"

    # Also verify dict wrapper {"clusters": [...]} via CLI
    wrapped_json = tmp_path / "clusters_wrapped.json"
    wrapped_json.write_text(
        json.dumps(
            {
                "clusters": [
                    {
                        "title": "No-Login Field Repair Invoicer",
                        "problem_summary": "On-site technicians need 10-second mobile PDF invoices without account friction.",
                        "unsolved_gap": "Existing apps require cloud login before creating drafts.",
                        "severity_score": 84,
                        "willingness_to_pay_score": 86,
                        "opportunity_score": 87,
                        "mention_count": 4,
                        "suggested_mvp": "Instant offline iPad/phone template builder",
                    }
                ]
            }
        ),
        encoding="utf-8",
    )

    runner = CliRunner()
    pack_cli_out = tmp_path / "cli_ai_pack.md"
    res_pack = runner.invoke(
        cli_app,
        ["ai-pack", str(run_id), "--out", str(pack_cli_out), "--db", str(db_file)],
    )
    assert res_pack.exit_code == 0, res_pack.output
    assert pack_cli_out.exists()

    res_imp = runner.invoke(
        cli_app,
        ["import-clusters", str(run_id), str(wrapped_json), "--db", str(db_file)],
    )
    assert res_imp.exit_code == 0, res_imp.output
    assert "Imported 1 Antigravity pain cluster" in res_imp.output
    assert db.get_pain_clusters(run_id)[0].title == "No-Login Field Repair Invoicer"

    # 3. Web endpoints for ai-pack export and JSON cluster import
    if hasattr(web_app.state, "db"):
        delattr(web_app.state, "db")

    with TestClient(web_app) as client:
        pack_resp = client.get(f"/api/runs/{run_id}/export?format=ai-pack")
        assert pack_resp.status_code == 200
        assert "text/markdown" in pack_resp.headers["content-type"]
        assert f"Antigravity AI Pack — Run #{run_id}" in pack_resp.text

        post_clusters = client.post(
            f"/api/runs/{run_id}/clusters",
            json={
                "clusters": [
                    {
                        "title": "Web Imported Antigravity Niche",
                        "problem_summary": "Verified via API POST.",
                        "unsolved_gap": "Gaps in current tools.",
                        "opportunity_score": 91,
                    }
                ]
            },
        )
        assert post_clusters.status_code == 200
        assert post_clusters.json() == {"run_id": run_id, "imported": 1}

        detail_resp = client.get(f"/runs/{run_id}")
        assert detail_resp.status_code == 200
        assert "Web Imported Antigravity Niche" in detail_resp.text
        assert "ANTIGRAVITY" in detail_resp.text
        assert "Export AI Pack (Antigravity)" in detail_resp.text

