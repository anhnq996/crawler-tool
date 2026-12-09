"""Unit tests for community pain-point scoring and Reddit/HN/StackExchange collectors."""

from __future__ import annotations

import base64
import json
from urllib.parse import parse_qs

import httpx
import pytest

from paktool.collectors.hackernews import search_hn_pain_posts
from paktool.collectors.pain_scorer import score_pain_text
from paktool.collectors.reddit import (
    DEFAULT_PAIN_SUBREDDITS,
    _build_pain_queries,
    search_reddit_pain_posts,
)
from paktool.collectors.stackexchange import search_stackexchange_pain_posts
from paktool.config import Settings
from paktool.http_client import AsyncRateLimitedClient


# ---------------------------------------------------------------------------
# pain_scorer tests
# ---------------------------------------------------------------------------


def test_score_pain_text_unsolved_and_all_tags() -> None:
    title = "Is there an app for offline invoicing without subscription?"
    body = (
        "I am tired of bloated apps with annoying ads and a paywall. "
        "I would pay $15 one-time if it wasn't missing CSV export, didn't crash, "
        "and worked offline with privacy and cross-platform sync."
    )
    score, tags, is_unsolved = score_pain_text(title, body, engagement=45)

    assert is_unsolved is True
    assert 60.0 <= score <= 100.0
    expected_tags = {
        "unsolved_request",
        "willingness_to_pay",
        "pricing",
        "ads_paywall",
        "missing_feature",
        "bug_crash",
        "ux_friction",
        "privacy_offline",
        "sync_export",
    }
    assert expected_tags.issubset(set(tags))


@pytest.mark.parametrize(
    "phrase",
    [
        "Is there an app that tracks receipts?",
        "Is there any app for shift workers?",
        "I wish there was a clean budget app.",
        "I wish there were an easier way to log mileage.",
        "Looking for an app to manage freelance invoices.",
        "Does anyone know an app for offline notes?",
        "Anyone know of an app without ads?",
        "Why is there no decent meal planner?",
        "No good app exists for niche bookkeeping.",
        "Need an app that exports Markdown cleanly.",
        "App recommendation for PDF annotation?",
        "Looking for an alternative to Notion.",
        "Switched from Evernote last week.",
        "Stopped using Todoist because of pricing.",
        "Tired of complicated project trackers.",
        "Cần tìm app ghi chú ngoại tuyến",
        "Có app nào quản lý thu chi không quảng cáo?",
    ],
)
def test_score_pain_text_unsolved_request_patterns(phrase: str) -> None:
    score, tags, is_unsolved = score_pain_text(phrase, "")
    assert is_unsolved is True
    assert "unsolved_request" in tags
    assert score > 20.0


def test_score_pain_text_rating_boost_and_bounds() -> None:
    s1, _, u1 = score_pain_text("Keeps crashing", "App freezes and loses data", rating=1)
    s2, _, _ = score_pain_text("Keeps crashing", "App freezes and loses data", rating=2)
    s3, _, _ = score_pain_text("Keeps crashing", "App freezes and loses data", rating=3)
    s5, _, _ = score_pain_text("Keeps crashing", "App freezes and loses data", rating=5)

    assert u1 is False
    assert s1 > s2 > s3 > s5
    assert s1 - s5 >= 30.0

    # Empty text edge case.
    empty_score, empty_tags, empty_unsolved = score_pain_text("", "")
    assert empty_score == 0.0
    assert empty_tags == []
    assert empty_unsolved is False

    # Extreme input stays clamped in 0..100.
    max_score, _, _ = score_pain_text(
        "Is there an app? Wish there was, tired of bugs, crashes, paywall, expensive!",
        "I would pay, willing to pay, happy to pay, missing export, privacy offline, clunky UI!",
        rating=1,
        engagement=100_000,
    )
    assert 0.0 <= max_score <= 100.0


def test_score_pain_text_engagement_and_neutral_text() -> None:
    neutral_score, neutral_tags, neutral_unsolved = score_pain_text(
        "Weekly photography showcase",
        "Shared my favorite landscape shots from the weekend hike.",
        rating=5,
        engagement=10,
    )
    assert neutral_unsolved is False
    assert neutral_tags == []
    assert neutral_score < 10.0

    low_eng, _, _ = score_pain_text("Crashes on launch", "Broken login screen", engagement=0)
    high_eng, _, _ = score_pain_text("Crashes on launch", "Broken login screen", engagement=200)
    assert high_eng > low_eng


# ---------------------------------------------------------------------------
# Reddit collector tests
# ---------------------------------------------------------------------------


def test_default_pain_subreddits_present() -> None:
    for sub in ("apps", "ios", "androidapps", "productivity", "SaaS", "SomebodyMakeThis"):
        assert sub in DEFAULT_PAIN_SUBREDDITS


async def test_reddit_oauth_primary_flow() -> None:
    seen_auth_headers: list[str] = []
    seen_bearer_headers: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if url == "https://www.reddit.com/api/v1/access_token":
            seen_auth_headers.append(request.headers.get("Authorization", ""))
            assert request.headers.get("User-Agent") == "test-agent/1.0"
            return httpx.Response(200, json={"access_token": "tok_123", "token_type": "bearer"})

        if request.url.host == "oauth.reddit.com":
            seen_bearer_headers.append(request.headers.get("Authorization", ""))
            if request.url.path == "/search":
                return httpx.Response(
                    200,
                    json={
                        "data": {
                            "children": [
                                {
                                    "data": {
                                        "id": "r1",
                                        "subreddit": "freelance",
                                        "title": "Is there an app for simple invoicing without subscription?",
                                        "selftext": "I would pay one-time, tired of clunky bloated tools.",
                                        "permalink": "/r/freelance/comments/r1/invoice/",
                                        "author": "alice",
                                        "score": 42,
                                        "num_comments": 15,
                                        "created_utc": 1700000000,
                                    }
                                },
                                {
                                    "data": {
                                        "id": "r_deleted",
                                        "subreddit": "freelance",
                                        "title": "[deleted]",
                                        "selftext": "[removed]",
                                        "author": "[deleted]",
                                    }
                                },
                            ]
                        }
                    },
                )
            return httpx.Response(
                200,
                json={
                    "data": {
                        "children": [
                            {
                                "data": {
                                    "id": "r2",
                                    "subreddit": "apps",
                                    "title": "Invoice tracker thoughts",
                                    "selftext": "Nice design",
                                    "permalink": "/r/apps/comments/r2/thoughts/",
                                    "author": "bob",
                                    "score": 5,
                                    "num_comments": 1,
                                    "created_utc": 1700000100,
                                }
                            }
                        ]
                    }
                },
            )

        raise AssertionError(f"Unexpected fallback URL called when OAuth succeeded: {url}")

    settings = Settings(
        reddit_client_id="cid",
        reddit_client_secret="csec",
        reddit_user_agent="test-agent/1.0",
    )
    async with AsyncRateLimitedClient(
        transport=httpx.MockTransport(handler),
        min_interval_per_host=0.0,
        max_retries=0,
    ) as client:
        posts = await search_reddit_pain_posts(
            client,
            seed="invoice",
            settings=settings,
            subreddits=["apps"],
            limit=10,
        )

    expected_basic = base64.b64encode(b"cid:csec").decode("ascii")
    assert seen_auth_headers == [f"Basic {expected_basic}"]
    assert all(h == "Bearer tok_123" for h in seen_bearer_headers)
    assert [p.external_id for p in posts] == ["r1", "r2"]
    assert posts[0].is_unsolved_request is True
    assert posts[0].url == "https://www.reddit.com/r/freelance/comments/r1/invoice/"
    assert "willingness_to_pay" in posts[0].pain_tags


async def test_reddit_pullpush_and_arctic_fallback_with_failures() -> None:
    seen_arctic_params: list[dict[str, list[str]]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        host = request.url.host
        if host == "www.reddit.com":
            return httpx.Response(401, json={"error": "invalid_client"})

        if host == "api.pullpush.io":
            q = parse_qs(request.url.query.decode()).get("q", [""])[0]
            if "frustrated" in q:
                raise httpx.ReadTimeout("PullPush simulated timeout", request=request)
            return httpx.Response(
                200,
                json={
                    "data": [
                        {
                            "id": "pp1",
                            "subreddit": "smallbusiness",
                            "title": "Looking for an app to send offline PDF invoices",
                            "selftext": "Current ones have annoying ads and crash constantly.",
                            "permalink": "/r/smallbusiness/comments/pp1/offline_pdf/",
                            "author": "dana",
                            "score": 30,
                            "num_comments": 10,
                            "created_utc": 1700000200.0,
                            "removed_by_category": None,
                        },
                        {
                            "id": "pp_removed",
                            "subreddit": "smallbusiness",
                            "title": "Spam post",
                            "selftext": "Removed content",
                            "removed_by_category": "moderator",
                        },
                    ]
                },
            )

        if host == "arctic-shift.photon-reddit.com":
            params = parse_qs(request.url.query.decode())
            seen_arctic_params.append(params)
            sub = params.get("subreddit", [""])[0]
            if sub == "ios":
                return httpx.Response(422, json={"data": None, "error": "Timeout. Maybe slow down"})
            return httpx.Response(
                200,
                json={
                    "data": [
                        {
                            "id": "pp1",  # Duplicate across backends; dedupe must keep 1
                            "subreddit": "smallbusiness",
                            "title": "Looking for an app to send offline PDF invoices",
                            "selftext": "Duplicate lower score copy",
                            "score": 5,
                            "num_comments": 0,
                        },
                        {
                            "id": "arc1",
                            "subreddit": sub,
                            "title": "Simple invoice maker?",
                            "selftext": "Too expensive monthly subscription, missing CSV export.",
                            "permalink": f"/r/{sub}/comments/arc1/simple/",
                            "author": "eric",
                            "score": 12,
                            "num_comments": 4,
                            "created_utc": 1700000300,
                        },
                    ]
                },
            )

        return httpx.Response(404)

    # Even with broken OAuth creds, should smoothly fall back to PullPush + Arctic Shift.
    settings = Settings(reddit_client_id="bad", reddit_client_secret="bad")
    async with AsyncRateLimitedClient(
        transport=httpx.MockTransport(handler),
        min_interval_per_host=0.0,
        max_retries=0,
    ) as client:
        posts = await search_reddit_pain_posts(
            client,
            seed="invoice",
            settings=settings,
            subreddits=["apps", "ios"],
            limit=10,
        )

    assert len(posts) == 2
    assert {p.external_id for p in posts} == {"pp1", "arc1"}
    # pp1 is an unsolved request with higher pain score, so it must rank first.
    assert posts[0].external_id == "pp1"
    assert posts[0].score == 30  # Kept stronger duplicate
    assert posts[0].source == "reddit"
    assert posts[0].is_unsolved_request is True
    assert all("subreddit" in p and "title" in p for p in seen_arctic_params)


# ---------------------------------------------------------------------------
# Hacker News collector tests
# ---------------------------------------------------------------------------


async def test_hackernews_story_and_comment_parsing() -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        params = parse_qs(request.url.query.decode())
        tag = params.get("tags", [""])[0]
        query = params.get("query", [""])[0]

        if "alternative" in query:
            raise httpx.ConnectTimeout("HN simulated timeout", request=request)

        if tag == "story":
            return httpx.Response(
                200,
                json={
                    "hits": [
                        {
                            "objectID": "101",
                            "title": "Ask HN: Is there an app for offline time &amp; invoice tracking?",
                            "story_text": "<p>I&#x27;m tired of bloated SaaS tools.</p><p>Would pay for a desktop app.</p>",
                            "url": "",
                            "author": "pgfan",
                            "points": 55,
                            "num_comments": 24,
                            "created_at": "2024-05-01T10:00:00Z",
                            "_tags": ["story", "ask_hn"],
                        },
                        {
                            "objectID": "102",
                            "title": "Show HN: Minimal Ledger",
                            "story_text": None,
                            "url": "https://example.com/ledger",
                            "author": "maker",
                            "points": 12,
                            "num_comments": 3,
                            "created_at_i": 1700000000,
                            "_tags": ["story", "show_hn"],
                        },
                    ]
                },
            )

        return httpx.Response(
            200,
            json={
                "hits": [
                    {
                        "objectID": "201",
                        "story_id": 101,
                        "story_title": "Ask HN: Best invoicing tool",
                        "comment_text": "&gt; Switched from QuickBooks because of crashes &amp; no CSV export.<p>Really frustrating UX.</p>",
                        "author": "devuser",
                        "points": None,
                        "num_comments": None,
                        "created_at": "2024-05-02T12:00:00Z",
                        "_tags": ["comment"],
                    },
                    {
                        "objectID": "101",  # Duplicate ID with lower score; dedupe keeps stronger one
                        "story_title": "Duplicate",
                        "comment_text": "short",
                        "points": 0,
                        "_tags": ["comment"],
                    },
                ]
            },
        )

    async with AsyncRateLimitedClient(
        transport=httpx.MockTransport(handler),
        min_interval_per_host=0.0,
        max_retries=0,
    ) as client:
        posts = await search_hn_pain_posts(client, seed="invoice", limit=10)

    by_id = {p.external_id: p for p in posts}
    assert set(by_id.keys()) == {"101", "102", "201"}

    ask_post = by_id["101"]
    assert ask_post.source == "hackernews"
    assert ask_post.community == "ask_hn"
    assert ask_post.url == "https://news.ycombinator.com/item?id=101"
    assert "<p>" not in ask_post.body
    assert "I'm tired of bloated SaaS tools." in ask_post.body
    assert ask_post.is_unsolved_request is True
    assert "willingness_to_pay" in ask_post.pain_tags

    comment_post = by_id["201"]
    assert comment_post.community == "comment"
    assert comment_post.score == 0
    assert comment_post.url == "https://news.ycombinator.com/item?id=201"
    assert "&gt;" not in comment_post.body
    assert "Switched from QuickBooks" in comment_post.body
    assert "bug_crash" in comment_post.pain_tags
    assert "sync_export" in comment_post.pain_tags


# ---------------------------------------------------------------------------
# StackExchange collector tests
# ---------------------------------------------------------------------------


async def test_stackexchange_html_cleanup_and_resilience() -> None:
    seen_sites: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        params = parse_qs(request.url.query.decode())
        site = params.get("site", [""])[0]
        seen_sites.append(site)
        assert params.get("filter") == ["withbody"]
        assert params.get("pagesize") == ["15"]

        if site == "android":
            return httpx.Response(503, json={"error_message": "Service unavailable"})

        if site == "apple":
            return httpx.Response(
                200,
                json={
                    "items": [
                        {
                            "question_id": 1001,
                            "title": "App crashes when exporting PDF &amp; syncing",
                            "body": "<p>Every time I export, it <b>crashes</b> and loses my data.</p>",
                            "link": "https://apple.stackexchange.com/q/1001",
                            "owner": {"display_name": "Jane &amp; Co"},
                            "score": 8,
                            "answer_count": 2,
                            "creation_date": 1700000500,
                        }
                    ]
                },
            )

        return httpx.Response(
            200,
            json={
                "items": [
                    {
                        "question_id": 1001,  # Same numeric ID as apple, different site!
                        "title": "Looking for an app for offline invoicing &amp; privacy",
                        "body": "<ul><li>No subscription</li><li>Local-only backup</li></ul><p>Happy to pay one-time.</p>",
                        "link": "https://softwarerecs.stackexchange.com/q/1001",
                        "owner": {"display_name": "Sam"},
                        "score": 19,
                        "answer_count": 4,
                        "creation_date": 1700000400,
                    }
                ]
            },
        )

    async with AsyncRateLimitedClient(
        transport=httpx.MockTransport(handler),
        min_interval_per_host=0.0,
        max_retries=0,
    ) as client:
        posts = await search_stackexchange_pain_posts(client, seed="invoice", limit=10)

    assert set(seen_sites) == {"softwarerecs", "apple", "android"}
    assert len(posts) == 2

    # softwarerecs post is an unsolved request with higher pain, so ranked first.
    top = posts[0]
    assert top.source == "stackexchange"
    assert top.community == "softwarerecs"
    assert top.external_id == "softwarerecs:1001"
    assert "<" not in top.body
    assert "No subscription" in top.body
    assert "&amp;" not in top.title
    assert top.is_unsolved_request is True
    assert "willingness_to_pay" in top.pain_tags
    assert "privacy_offline" in top.pain_tags

    second = posts[1]
    assert second.community == "apple"
    assert second.external_id == "apple:1001"
    assert second.author == "Jane & Co"
    assert second.created_at is not None and second.created_at.endswith("+00:00")


async def test_collectors_empty_seed_limit_and_malformed_payloads() -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "www.reddit.com":
            return httpx.Response(200, json={"token_type": "bearer"})  # Missing access_token
        if request.url.host == "api.pullpush.io":
            return httpx.Response(
                200,
                json={
                    "data": [
                        {"id": "1", "title": "First invoice post", "score": 1},
                        {"id": "2", "title": "Is there an app for invoice PDF?", "score": 2},
                        {"id": "3", "title": "Wish there was a cheaper invoice app", "score": 5},
                    ]
                },
            )
        if request.url.host == "arctic-shift.photon-reddit.com":
            return httpx.Response(422, json={"data": None, "error": "Too broad"})
        if request.url.host == "hn.algolia.com":
            return httpx.Response(200, json={"hits": None})
        if request.url.host == "api.stackexchange.com":
            return httpx.Response(200, json=["unexpected", "list"])
        return httpx.Response(500)

    settings = Settings(reddit_client_id="cid", reddit_client_secret="csec")
    async with AsyncRateLimitedClient(
        transport=httpx.MockTransport(handler),
        min_interval_per_host=0.0,
        max_retries=0,
    ) as client:
        assert await search_reddit_pain_posts(client, "", settings) == []
        assert await search_reddit_pain_posts(client, "invoice", settings, limit=0) == []
        assert await search_hn_pain_posts(client, "   ") == []
        assert await search_stackexchange_pain_posts(client, "invoice", sites=[]) == []

        # OAuth missing access_token falls back to PullPush and respects limit=2
        limited = await search_reddit_pain_posts(client, "invoice", settings, limit=2)
        assert len(limited) == 2
        assert all(p.is_unsolved_request for p in limited)

        # Malformed payloads never raise
        assert await search_hn_pain_posts(client, "invoice") == []
        assert await search_stackexchange_pain_posts(client, "invoice") == []


async def test_reddit_filters_over18_and_offtopic_and_groups_queries() -> None:
    queries = _build_pain_queries("invoice maker")
    assert '"invoice maker" (frustrated OR wish)' in queries
    assert '"invoice maker" alternative' in queries
    assert all('"invoice maker"' in q for q in queries)

    seen_pullpush_queries: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.pullpush.io":
            q = parse_qs(request.url.query.decode()).get("q", [""])[0]
            seen_pullpush_queries.append(q)
            return httpx.Response(
                200,
                json={
                    "data": [
                        {
                            "id": "nsfw1",
                            "subreddit": "transformation",
                            "title": "Invoice wish NSFW",
                            "selftext": "Adult content",
                            "over_18": True,
                            "score": 99,
                        },
                        {
                            "id": "offtopic1",
                            "subreddit": "transformation",
                            "title": "Corporate Swine",
                            "selftext": "Completely unrelated story with wish",
                            "over_18": False,
                            "score": 50,
                        },
                        {
                            "id": "offtopic_generic",
                            "subreddit": "coffee",
                            "title": "Looking for a coffee maker app",
                            "selftext": "No relation to billing",
                            "over_18": False,
                            "score": 40,
                        },
                        {
                            "id": "relevant1",
                            "subreddit": "freelance",
                            "title": "Is there an app for simple invoicing without subscription?",
                            "selftext": "Tired of clunky tools",
                            "over_18": False,
                            "score": 25,
                        },
                    ]
                },
            )
        if request.url.host == "arctic-shift.photon-reddit.com":
            return httpx.Response(200, json={"data": []})
        return httpx.Response(404)

    settings = Settings()
    async with AsyncRateLimitedClient(
        transport=httpx.MockTransport(handler),
        min_interval_per_host=0.0,
        max_retries=0,
    ) as client:
        posts = await search_reddit_pain_posts(
            client,
            seed="invoice maker",
            settings=settings,
            limit=10,
        )

    assert len(seen_pullpush_queries) == 4
    assert '"invoice maker" (frustrated OR wish)' in seen_pullpush_queries
    assert [p.external_id for p in posts] == ["relevant1"]


