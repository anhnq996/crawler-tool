"""Unit tests for iOS Store, Android Play Store, and ASO Keyword collectors."""

from __future__ import annotations

import json
import plistlib
from datetime import datetime, timedelta, timezone
from typing import Any

import httpx
import pytest

from paktool.collectors import (
    IOS_GENRE_IDS,
    PAIN_QUERY_TEMPLATES,
    expand_keywords,
    fetch_android_reviews,
    fetch_apple_hints,
    fetch_google_suggest,
    fetch_ios_app_enrichment,
    fetch_ios_top_charts,
    score_app_weakness,
    score_keyword_opportunity,
    search_android_apps,
    search_ios_apps,
)
from paktool.http_client import AsyncRateLimitedClient
from paktool.models import AppRecord


def _make_client(handler: Any) -> AsyncRateLimitedClient:
    return AsyncRateLimitedClient(
        timeout=5.0,
        max_concurrency=4,
        min_interval_per_host=0.0,
        max_retries=0,
        transport=httpx.MockTransport(handler),
    )


def _iso_days_ago(days: int) -> str:
    return (datetime.now(timezone.utc) - timedelta(days=days)).isoformat()


@pytest.mark.asyncio
async def test_fetch_apple_hints_parses_plist_and_storefront_header() -> None:
    captured: list[tuple[str, str, dict[str, str]]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        captured.append(
            (
                str(request.url),
                request.headers.get("X-Apple-Store-Front", ""),
                dict(request.url.params),
            )
        )
        if request.url.params.get("term") == "broken":
            return httpx.Response(500, content=b"error")
        payload = plistlib.dumps(
            {
                "hints": [
                    {"term": "invoice maker"},
                    {"term": "invoice simple"},
                    {"other": "ignored"},
                ]
            }
        )
        return httpx.Response(200, content=payload)

    async with _make_client(handler) as client:
        hints_vn = await fetch_apple_hints(client, "invoice", country="vn")
        hints_us = await fetch_apple_hints(client, "invoice", country="unknown")
        hints_err = await fetch_apple_hints(client, "broken", country="gb")

    assert hints_vn == ["invoice maker", "invoice simple"]
    assert hints_us == ["invoice maker", "invoice simple"]
    assert hints_err == []
    assert captured[0][1] == "143471-2,29"
    assert captured[1][1] == "143441-1,29"
    assert captured[2][1] == "143444-1,29"
    assert captured[0][2]["clientApplication"] == "Software"


@pytest.mark.asyncio
async def test_search_ios_apps_maps_records_and_weakness() -> None:
    stale_date = _iso_days_ago(500)
    fresh_date = _iso_days_ago(10)

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/search"
        assert request.url.params.get("entity") == "software"
        assert request.url.params.get("country") == "us"
        assert "Mozilla/5.0" in request.headers.get("User-Agent", "")
        return httpx.Response(
            200,
            json={
                "resultCount": 2,
                "results": [
                    {
                        "trackId": 101,
                        "trackName": "Stale Invoice Pro",
                        "artistName": "Acme Apps",
                        "primaryGenreName": "Business",
                        "averageUserRating": 3.4,
                        "userRatingCount": 120,
                        "price": 0.0,
                        "currency": "USD",
                        "currentVersionReleaseDate": stale_date,
                        "trackViewUrl": "https://apps.apple.com/us/app/id101",
                        "description": "Create PDFs with an optional monthly subscription.",
                    },
                    {
                        "trackId": 202,
                        "trackName": "Fresh Free Utility",
                        "artistName": "OSS Labs",
                        "primaryGenreName": "Utilities",
                        "averageUserRating": 4.9,
                        "userRatingCount": 25000,
                        "price": 0.0,
                        "currency": "USD",
                        "currentVersionReleaseDate": fresh_date,
                        "trackViewUrl": "https://apps.apple.com/us/app/id202",
                        "description": "Simple free calculator with zero tracking.",
                    },
                ],
            },
        )

    async with _make_client(handler) as client:
        apps = await search_ios_apps(client, "invoice", country="us", limit=5)

    assert len(apps) == 2
    weak_app, strong_app = apps
    assert weak_app.platform == "ios"
    assert weak_app.store_id == "101"
    assert weak_app.has_iap is True
    assert weak_app.matched_keyword == "invoice"
    assert weak_app.weakness_score > strong_app.weakness_score
    assert strong_app.has_iap is False
    assert strong_app.weakness_score == 0.0


@pytest.mark.asyncio
async def test_fetch_ios_app_enrichment_parses_serialized_data_mixed_ratings_and_iap() -> None:
    seen_urls: list[str] = []
    seen_uas: list[str] = []

    main_payload = {
        "data": [
            {
                "data": {
                    "shelfMapping": {
                        "information": {
                            "items": [
                                {
                                    "$kind": "Annotation",
                                    "title": "Compatibility",
                                    "items": [
                                        {
                                            "$kind": "textPair",
                                            "leadingText": "iPhone",
                                            "trailingText": "iOS 15+",
                                        }
                                    ],
                                },
                                {
                                    "$kind": "Annotation",
                                    "title": "In-App Purchases",
                                    "items": [
                                        {
                                            "$kind": "textPair",
                                            "leadingText": "Monthly subscription",
                                            "trailingText": "$13.49",
                                        },
                                        {
                                            "$kind": "textPair",
                                            "leadingText": "Yearly Pro",
                                            "trailingText": "$79.99",
                                        },
                                    ],
                                },
                            ]
                        },
                        "reviews": {
                            "items": [
                                {
                                    "$kind": "Review",
                                    "id": "r1",
                                    "title": "Too expensive",
                                    "contents": "Locked behind subscription and keeps crashing!",
                                    "rating": "1",
                                    "reviewerName": "Alice",
                                    "date": "2025-11-01T10:00:00Z",
                                },
                                {
                                    "$kind": "Review",
                                    "id": "r2",
                                    "title": "Great app",
                                    "contents": "Works well",
                                    "rating": 5,
                                    "reviewerName": "Bob",
                                    "date": "2025-11-02T10:00:00Z",
                                },
                            ]
                        },
                    }
                }
            }
        ]
    }

    see_all_payload = {
        "data": [
            {
                "items": [
                    {
                        "$kind": "Review",
                        "id": "r1",
                        "title": "Too expensive",
                        "contents": "Locked behind subscription and keeps crashing!",
                        "rating": "1",
                        "reviewerName": "Alice",
                        "date": "2025-11-01T10:00:00Z",
                    },
                    {
                        "$kind": "Review",
                        "id": "r3",
                        "title": "Missing PDF export",
                        "contents": "Wish there was an offline mode without account.",
                        "rating": 2,
                        "reviewerName": "Charlie",
                        "date": "2025-11-03T10:00:00Z",
                    },
                    {
                        "$kind": "Review",
                        "id": "r4",
                        "title": "Okay but clunky",
                        "contents": "UI is confusing and annoying popups.",
                        "rating": "3",
                        "reviewerName": "Dana",
                        "date": "2025-11-04T10:00:00Z",
                    },
                    {
                        "$kind": "Review",
                        "id": "r5",
                        "title": "Pretty good",
                        "contents": "Nice",
                        "rating": "4",
                        "reviewerName": "Eve",
                        "date": "2025-11-05T10:00:00Z",
                    },
                ]
            }
        ]
    }

    def html_page(payload: dict[str, Any]) -> str:
        encoded = json.dumps(payload)
        return (
            "<html><body>"
            f'<script id="serialized-server-data" type="application/json">{encoded}</script>'
            "</body></html>"
        )

    def handler(request: httpx.Request) -> httpx.Response:
        seen_urls.append(str(request.url))
        seen_uas.append(request.headers.get("User-Agent", ""))
        if request.url.params.get("see-all") == "reviews":
            return httpx.Response(200, text=html_page(see_all_payload))
        return httpx.Response(200, text=html_page(main_payload))

    async with _make_client(handler) as client:
        iap_items, reviews = await fetch_ios_app_enrichment(
            client,
            app_id="1314873764",
            app_name="Invoice App",
            country="us",
            max_rating=3,
        )

    assert len(seen_urls) == 2
    assert any("see-all=reviews" in u for u in seen_urls)
    assert all("Mozilla/5.0" in ua for ua in seen_uas)

    # Should only pull textPairs inside the In-App Purchases section, not Compatibility
    assert iap_items == ["Monthly subscription: $13.49", "Yearly Pro: $79.99"]

    # Should deduplicate r1, exclude 4★ and 5★, and coerce both string and int ratings
    review_ids = {r.review_id for r in reviews}
    assert review_ids == {"r1", "r3", "r4"}
    by_id = {r.review_id: r for r in reviews}
    assert by_id["r1"].rating == 1
    assert by_id["r3"].rating == 2
    assert by_id["r4"].rating == 3
    assert by_id["r1"].app_name == "Invoice App"
    assert by_id["r1"].pain_score > 0
    assert "pricing" in by_id["r1"].pain_tags or "bug_crash" in by_id["r1"].pain_tags
    assert "privacy_offline" in by_id["r3"].pain_tags


@pytest.mark.asyncio
async def test_fetch_ios_top_charts_and_lookup_enrichment() -> None:
    stale_date = _iso_days_ago(420)
    requested_paths: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        requested_paths.append(request.url.path)
        if "/rss/topgrossingapplications/" in request.url.path:
            return httpx.Response(
                200,
                json={
                    "feed": {
                        "entry": [
                            {
                                "id": {
                                    "label": "https://apps.apple.com/us/app/id501",
                                    "attributes": {"im:id": "501"},
                                },
                                "im:name": {"label": "Chart App One"},
                                "im:artist": {"label": "Dev One"},
                                "im:price": {"attributes": {"amount": "0.00", "currency": "USD"}},
                                "category": {"attributes": {"label": "Productivity"}},
                            },
                            {
                                "id": {
                                    "label": "https://apps.apple.com/us/app/id502",
                                    "attributes": {"im:id": "502"},
                                },
                                "im:name": {"label": "Chart App Two"},
                                "im:artist": {"label": "Dev Two"},
                                "im:price": {"attributes": {"amount": "4.99", "currency": "USD"}},
                                "category": {"attributes": {"label": "Productivity"}},
                            },
                        ]
                    }
                },
            )
        if request.url.path == "/lookup":
            assert request.url.params.get("id") == "501,502"
            assert request.url.params.get("country") == "us"
            return httpx.Response(
                200,
                json={
                    "resultCount": 1,
                    "results": [
                        {
                            "trackId": 501,
                            "trackName": "Chart App One",
                            "artistName": "Dev One",
                            "primaryGenreName": "Productivity",
                            "averageUserRating": 3.7,
                            "userRatingCount": 310,
                            "price": 0.0,
                            "currency": "USD",
                            "currentVersionReleaseDate": stale_date,
                            "trackViewUrl": "https://apps.apple.com/us/app/id501",
                            "description": "Productivity suite",
                        }
                    ],
                },
            )
        return httpx.Response(404)

    async with _make_client(handler) as client:
        apps = await fetch_ios_top_charts(
            client,
            chart="topgrossing",
            category="productivity",
            country="us",
            limit=10,
        )

    assert IOS_GENRE_IDS["productivity"] == 6007
    assert "/us/rss/topgrossingapplications/limit=10/genre=6007/json" in requested_paths
    assert "/lookup" in requested_paths
    assert len(apps) == 2

    # First item enriched via lookup, second falls back gracefully to RSS entry
    assert apps[0].store_id == "501"
    assert apps[0].rating == 3.7
    assert apps[0].rating_count == 310
    assert apps[0].last_updated == stale_date
    assert apps[0].has_iap is True
    assert apps[0].weakness_score > 0
    assert apps[1].store_id == "502"
    assert apps[1].price == 4.99
    assert apps[1].has_iap is True

    async with _make_client(handler) as client:
        with pytest.raises(ValueError):
            await fetch_ios_top_charts(client, chart="invalid")  # type: ignore[arg-type]


@pytest.mark.asyncio
async def test_search_android_apps_with_mocked_scraper(monkeypatch: pytest.MonkeyPatch) -> None:
    import google_play_scraper

    stale_epoch = int((datetime.now(timezone.utc) - timedelta(days=400)).timestamp())

    def fake_search(query: str, n_hits: int = 30, lang: str = "en", country: str = "us") -> list[dict[str, Any]]:
        assert query == "habit tracker"
        assert n_hits == 5
        return [
            {
                "appId": "com.example.stalehabit",
                "title": "Stale Habit",
                "developer": "Old Dev",
                "genre": "Productivity",
                "score": 3.5,
                "price": 0,
                "currency": "USD",
                "installs": "10,000+",
                "description": "Habit app",
            },
            {
                "appId": "com.example.fallback",
                "title": "Fallback Habit",
                "developer": "Fallback Dev",
                "genre": "Productivity",
                "score": 4.1,
                "price": "$2.99",
                "currency": "USD",
                "installs": "1,000+",
                "description": "Paid habit tracker",
            },
        ]

    def fake_app(app_id: str, lang: str = "en", country: str = "us") -> dict[str, Any]:
        if app_id == "com.example.fallback":
            raise RuntimeError("Transient scrape failure")
        return {
            "appId": app_id,
            "title": "Stale Habit Pro",
            "developer": "Old Dev",
            "genre": "Productivity",
            "score": 3.4,
            "ratings": 420,
            "price": 0,
            "currency": "USD",
            "offersIAP": True,
            "inAppProductPrice": "$4.99 - $29.99 per item",
            "installs": "10,000+",
            "updated": stale_epoch,
            "url": f"https://play.google.com/store/apps/details?id={app_id}",
            "description": "Track your habits",
        }

    monkeypatch.setattr(google_play_scraper, "search", fake_search)
    monkeypatch.setattr(google_play_scraper, "app", fake_app)

    apps = await search_android_apps("habit tracker", country="us", lang="en", limit=5)
    assert len(apps) == 2

    first, second = apps
    assert first.platform == "android"
    assert first.store_id == "com.example.stalehabit"
    assert first.name == "Stale Habit Pro"
    assert first.rating == 3.4
    assert first.rating_count == 420
    assert first.has_iap is True
    assert first.iap_summary == "$4.99 - $29.99 per item"
    assert first.last_updated is not None and "T" in first.last_updated
    assert first.weakness_score >= 60.0

    # Second app still returned via search-item fallback when detail fails
    assert second.store_id == "com.example.fallback"
    assert second.price == 2.99
    assert second.weakness_score > 0.0


@pytest.mark.asyncio
async def test_fetch_android_reviews_with_mocked_scraper(monkeypatch: pytest.MonkeyPatch) -> None:
    import google_play_scraper

    seen_stars: list[int] = []

    def fake_reviews(
        app_id: str,
        lang: str = "en",
        country: str = "us",
        sort: Any = None,
        count: int = 100,
        filter_score_with: int | None = None,
    ) -> tuple[list[dict[str, Any]], Any]:
        assert app_id == "com.example.app"
        assert sort == google_play_scraper.Sort.NEWEST
        assert count == 10
        assert filter_score_with is not None
        seen_stars.append(filter_score_with)
        if filter_score_with == 2:
            raise RuntimeError("2-star endpoint failed")
        if filter_score_with == 1:
            return (
                [
                    {
                        "reviewId": "gp-1",
                        "userName": "User One",
                        "content": "App crashes on startup and subscription is overpriced!",
                        "score": 1,
                        "thumbsUpCount": 14,
                        "at": datetime(2025, 10, 1, 12, 0, tzinfo=timezone.utc),
                    },
                    {
                        "reviewId": "gp-5",
                        "userName": "Wrong Star",
                        "content": "Actually love it",
                        "score": 5,
                        "thumbsUpCount": 0,
                        "at": None,
                    },
                ],
                None,
            )
        return (
            [
                {
                    "reviewId": "gp-1",
                    "userName": "Duplicate",
                    "content": "Duplicate review",
                    "score": 3,
                    "thumbsUpCount": 0,
                    "at": None,
                },
                {
                    "reviewId": "gp-3",
                    "userName": "User Three",
                    "content": "Missing export to CSV and no offline mode.",
                    "score": 3,
                    "thumbsUpCount": 3,
                    "at": "2025-10-05T08:00:00Z",
                },
            ],
            None,
        )

    monkeypatch.setattr(google_play_scraper, "reviews", fake_reviews)

    reviews = await fetch_android_reviews(
        "com.example.app",
        app_name="Example Android App",
        max_rating=3,
        count_per_star=10,
    )

    assert sorted(seen_stars) == [1, 2, 3]
    assert [r.review_id for r in reviews] == ["gp-1", "gp-3"]
    assert reviews[0].app_name == "Example Android App"
    assert reviews[0].rating == 1
    assert "bug_crash" in reviews[0].pain_tags
    assert "pricing" in reviews[0].pain_tags
    assert reviews[1].reviewed_at == "2025-10-05T08:00:00Z"


@pytest.mark.asyncio
async def test_keyword_expansion_and_google_suggest() -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "search.itunes.apple.com":
            term = request.url.params.get("term", "")
            if term == "invoice":
                data = {"hints": [{"term": "invoice maker"}, {"term": "invoice simple"}]}
            elif term == "invoice ":
                data = {"hints": [{"term": "invoice generator"}]}
            elif term == "invoice a":
                data = {"hints": [{"term": "invoice app free"}]}
            else:
                data = {"hints": []}
            return httpx.Response(200, content=plistlib.dumps(data))

        if request.url.host == "suggestqueries.google.com":
            q = request.url.params.get("q", "")
            return httpx.Response(
                200,
                json=[q, [q, f"{q} reddit", "Invoice Maker"]],
            )
        return httpx.Response(404)

    async with _make_client(handler) as client:
        suggest = await fetch_google_suggest(client, "invoice without subscription", lang="en")
        expanded = await expand_keywords(client, "  invoice  ", country="us", max_keywords=12)

    assert suggest == [
        "invoice without subscription",
        "invoice without subscription reddit",
        "Invoice Maker",
    ]
    assert len(PAIN_QUERY_TEMPLATES) >= 6
    assert expanded[0] == ("invoice", "seed")
    assert len(expanded) == 12
    lowered = [kw.lower() for kw, _ in expanded]
    assert len(lowered) == len(set(lowered))
    sources = {src for _, src in expanded}
    assert {"seed", "apple_hints", "google_suggest", "apple_hints_alpha"}.issubset(sources)


def test_score_app_weakness_and_keyword_opportunity() -> None:
    stale_iso = _iso_days_ago(500)
    fresh_iso = _iso_days_ago(5)

    weak_ios = AppRecord(
        platform="ios",
        store_id="1",
        name="Weak Paid App",
        rating=3.2,
        rating_count=90,
        price=4.99,
        has_iap=True,
        last_updated=stale_iso,
    )
    weak_android = AppRecord(
        platform="android",
        store_id="com.weak",
        name="Weak Android App",
        rating=3.6,
        rating_count=250,
        price=0.0,
        has_iap=True,
        iap_summary="$9.99",
        last_updated=stale_iso,
    )
    strong_ios = AppRecord(
        platform="ios",
        store_id="2",
        name="Strong Free App",
        rating=4.9,
        rating_count=50000,
        price=0.0,
        has_iap=False,
        last_updated=fresh_iso,
    )

    assert score_app_weakness(weak_ios) >= 75.0
    assert score_app_weakness(strong_ios) == 0.0

    opp = score_keyword_opportunity(
        keyword="invoice without subscription",
        source="google_suggest",
        country="us",
        ios_apps=[weak_ios],
        android_apps=[weak_android],
    )
    assert opp.ios_app_count == 1
    assert opp.android_app_count == 1
    assert opp.avg_top_rating == 3.4
    assert opp.stale_app_count == 2
    assert opp.low_rating_app_count == 2
    assert opp.monetized_app_count == 2
    assert opp.opportunity_score >= 80.0
    assert "Monetized: 2/2" in opp.notes

    empty_opp = score_keyword_opportunity(
        keyword="ultra niche tool",
        source="google_suggest",
        country="us",
        ios_apps=[],
        android_apps=[],
    )
    assert empty_opp.opportunity_score > 0.0
    assert empty_opp.avg_top_rating == 0.0
