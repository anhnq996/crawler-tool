"""ASO keyword expansion, app weakness scoring, and keyword opportunity scoring."""

from __future__ import annotations

import asyncio
import logging
from datetime import datetime, timezone

from paktool.collectors.ios_store import fetch_apple_hints
from paktool.http_client import AsyncRateLimitedClient
from paktool.models import AppRecord, KeywordOpportunity

logger = logging.getLogger(__name__)

PAIN_QUERY_TEMPLATES: list[str] = [
    "{seed}",
    "{seed} app",
    "best {seed} app",
    "{seed} without subscription",
    "simple {seed} app",
    "offline {seed} app",
    "{seed} alternative",
    "free {seed} tracker",
]

COUNTRY_TO_LANG: dict[str, str] = {
    "us": "en",
    "gb": "en",
    "au": "en",
    "ca": "en",
    "vn": "vi",
    "de": "de",
    "fr": "fr",
    "es": "es",
    "jp": "ja",
    "kr": "ko",
}

_INITIAL_APPLE_SUFFIXES: tuple[str, ...] = ("", "a", "b", "c")
_EXTRA_APPLE_SUFFIXES: tuple[str, ...] = ("f", "m", "p", "s", "t", "w")


def parse_iso_datetime(value: str | None) -> datetime | None:
    """Parse an ISO-8601 or common store date string into a UTC-aware datetime."""
    if not value or not isinstance(value, str):
        return None
    text = value.strip()
    if not text:
        return None
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    try:
        dt = datetime.fromisoformat(text)
    except ValueError:
        for fmt in ("%Y-%m-%d", "%b %d, %Y", "%B %d, %Y", "%d %b %Y"):
            try:
                dt = datetime.strptime(text, fmt)
                break
            except ValueError:
                continue
        else:
            return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def days_since_update(last_updated: str | None, *, now: datetime | None = None) -> int | None:
    """Return non-negative days elapsed since ``last_updated``, or None if unparseable."""
    dt = parse_iso_datetime(last_updated)
    if dt is None:
        return None
    ref = now or datetime.now(timezone.utc)
    if ref.tzinfo is None:
        ref = ref.replace(tzinfo=timezone.utc)
    return max(0, (ref - dt).days)


def score_review_text(
    title: str,
    body: str,
    rating: int | None = None,
    engagement: int = 0,
) -> tuple[float, list[str]]:
    """Score an app store review using ``pain_scorer`` with a safe fallback."""
    try:
        from paktool.collectors.pain_scorer import score_pain_text

        pain_score, pain_tags, _ = score_pain_text(
            title,
            body,
            rating=rating,
            engagement=engagement,
        )
        return pain_score, pain_tags
    except Exception:
        fallback_scores = {1: 35.0, 2: 25.0, 3: 15.0}
        return fallback_scores.get(rating or 0, 0.0), []


def score_app_weakness(app: AppRecord) -> float:
    """Compute a 0..100 vulnerability/weakness score for an incumbent app.

    Higher scores indicate weaker incumbents that are ripe for competition:
    low ratings (<4.3), stale updates (>180 / >365 days), low review count
    barriers (<1000), and proven monetization (paid or IAP).
    """
    score = 0.0

    # 1. Low rating vulnerability (0..35 pts)
    if 0.0 < app.rating < 4.3:
        score += min(35.0, 8.0 + (4.3 - app.rating) * 18.0)
    elif app.rating == 0.0 and app.rating_count == 0:
        score += 10.0

    # 2. Staleness (>180 / >365 days since last update) (0..30 pts)
    age_days = days_since_update(app.last_updated)
    if age_days is not None:
        if age_days > 730:
            score += 30.0
        elif age_days > 365:
            score += 25.0
        elif age_days > 180:
            score += 15.0
        elif age_days > 90:
            score += 5.0

    # 3. Low review count barrier (<1000 reviews) (0..20 pts)
    if app.rating_count < 50:
        score += 20.0
    elif app.rating_count < 200:
        score += 15.0
    elif app.rating_count < 1000:
        score += 10.0
    elif app.rating_count < 5000:
        score += 4.0

    # 4. Monetization signal (0..15 pts)
    if app.price > 0.0 or app.has_iap or bool(app.iap_summary.strip()):
        score += 15.0

    return round(min(100.0, max(0.0, score)), 2)


async def fetch_google_suggest(
    client: AsyncRateLimitedClient,
    query: str,
    lang: str = "en",
) -> list[str]:
    """Fetch autocomplete suggestions from Google Suggest (Firefox client endpoint)."""
    clean_query = " ".join(query.split())
    if not clean_query:
        return []
    url = "https://suggestqueries.google.com/complete/search"
    params = {"client": "firefox", "hl": lang, "q": clean_query}
    headers = {
        "User-Agent": (
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
            "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
        )
    }
    try:
        data = await client.get_json(url, params=params, headers=headers)
    except Exception as exc:
        logger.debug("Google Suggest failed for %r: %s", clean_query, exc)
        return []

    if not isinstance(data, list) or len(data) < 2 or not isinstance(data[1], list):
        return []

    suggestions: list[str] = []
    seen: set[str] = set()
    for item in data[1]:
        if not isinstance(item, str):
            continue
        text = " ".join(item.split())
        key = text.lower()
        if text and key not in seen:
            seen.add(key)
            suggestions.append(text)
    return suggestions


def _append_unique_keywords(
    target: list[tuple[str, str]],
    seen: set[str],
    candidates: list[str],
    source: str,
    limit: int,
) -> None:
    for raw in candidates:
        if len(target) >= limit:
            break
        cleaned = " ".join(raw.split())
        key = cleaned.lower()
        if cleaned and key not in seen:
            seen.add(key)
            target.append((cleaned, source))


def _interleave_lists(lists: list[list[str]]) -> list[str]:
    """Flatten lists round-robin so every template contributes top candidates first."""
    out: list[str] = []
    if not lists:
        return out
    max_len = max((len(items) for items in lists), default=0)
    for idx in range(max_len):
        for items in lists:
            if idx < len(items):
                out.append(items[idx])
    return out


async def expand_keywords(
    client: AsyncRateLimitedClient,
    seed: str,
    country: str = "us",
    max_keywords: int = 25,
) -> list[tuple[str, str]]:
    """Expand a seed query using Apple Search Hints and Google Suggest pain templates.

    Returns an ordered, deduplicated list of ``(keyword, source)`` pairs.
    """
    seed_clean = " ".join(seed.split())
    if not seed_clean or max_keywords <= 0:
        return []

    country_code = country.lower().strip() or "us"
    lang = COUNTRY_TO_LANG.get(country_code, "en")

    # Preserve trailing space for the empty-suffix query so Apple returns space-completed hints.
    hint_queries = [seed_clean] + [
        f"{seed_clean} " if suffix == "" else f"{seed_clean} {suffix}"
        for suffix in _INITIAL_APPLE_SUFFIXES
    ]
    suggest_queries = [tmpl.format(seed=seed_clean) for tmpl in PAIN_QUERY_TEMPLATES]

    hint_tasks = [fetch_apple_hints(client, q, country=country_code) for q in hint_queries]
    suggest_tasks = [fetch_google_suggest(client, q, lang=lang) for q in suggest_queries]

    gathered = await asyncio.gather(*hint_tasks, *suggest_tasks, return_exceptions=True)
    hint_results = [
        res if isinstance(res, list) else [] for res in gathered[: len(hint_tasks)]
    ]
    suggest_results = [
        res if isinstance(res, list) else [] for res in gathered[len(hint_tasks) :]
    ]

    results: list[tuple[str, str]] = [(seed_clean, "seed")]
    seen: set[str] = {seed_clean.lower()}

    # 1. Top direct Apple hints (reserve room for Google Suggest pain templates too).
    direct_hints = hint_results[0] if hint_results else []
    direct_cap = min(max_keywords, max(2, max_keywords // 3) + 1)
    _append_unique_keywords(results, seen, direct_hints, "apple_hints", direct_cap)

    # 2. Round-robin Google Suggest pain-template results so every template is represented.
    interleaved_suggest = _interleave_lists(suggest_results)
    suggest_cap = min(max_keywords, max(len(results), (max_keywords * 3) // 4))
    _append_unique_keywords(results, seen, interleaved_suggest, "google_suggest", suggest_cap)

    # 3. Alphabet/space Apple hints, then remaining direct Apple & Google Suggest items.
    interleaved_alpha = _interleave_lists(hint_results[1:])
    _append_unique_keywords(results, seen, interleaved_alpha, "apple_hints_alpha", max_keywords)
    _append_unique_keywords(results, seen, direct_hints, "apple_hints", max_keywords)
    _append_unique_keywords(results, seen, interleaved_suggest, "google_suggest", max_keywords)

    if len(results) < max_keywords:
        extra_tasks = [
            fetch_apple_hints(client, f"{seed_clean} {suffix}", country=country_code)
            for suffix in _EXTRA_APPLE_SUFFIXES
        ]
        extra_results = await asyncio.gather(*extra_tasks, return_exceptions=True)
        extra_lists = [res if isinstance(res, list) else [] for res in extra_results]
        _append_unique_keywords(
            results,
            seen,
            _interleave_lists(extra_lists),
            "apple_hints_alpha",
            max_keywords,
        )

    return results[:max_keywords]


def score_keyword_opportunity(
    keyword: str,
    source: str,
    country: str,
    ios_apps: list[AppRecord],
    android_apps: list[AppRecord],
) -> KeywordOpportunity:
    """Compute a 0..100 ASO opportunity score across iOS and Android search results."""
    all_apps = list(ios_apps) + list(android_apps)
    ios_count = len(ios_apps)
    android_count = len(android_apps)
    total_apps = len(all_apps)

    if total_apps == 0:
        base_score = 18.0 if source == "google_suggest" else 12.0
        return KeywordOpportunity(
            keyword=keyword,
            source=source,
            country=country,
            ios_app_count=0,
            android_app_count=0,
            avg_top_rating=0.0,
            stale_app_count=0,
            low_rating_app_count=0,
            monetized_app_count=0,
            opportunity_score=base_score,
            notes="No store results returned; potential uncrowded long-tail query.",
        )

    rated = [app.rating for app in all_apps if app.rating and app.rating > 0.0]
    avg_top_rating = round(sum(rated) / len(rated), 2) if rated else 0.0

    stale_count = sum(
        1
        for app in all_apps
        if (age := days_since_update(app.last_updated)) is not None and age > 365
    )
    low_rating_count = sum(1 for app in all_apps if 0.0 < app.rating < 4.2)
    monetized_count = sum(
        1 for app in all_apps if app.price > 0.0 or app.has_iap or bool(app.iap_summary.strip())
    )
    low_barrier_count = sum(1 for app in all_apps if app.rating_count < 1000)

    monetization_pts = min(25.0, (monetized_count / total_apps) * 30.0)
    weak_ratio_pts = (low_rating_count / total_apps) * 20.0
    avg_rating_pts = (
        min(12.0, (4.2 - avg_top_rating) * 15.0) if 0.0 < avg_top_rating < 4.2 else 0.0
    )
    weakness_pts = min(30.0, weak_ratio_pts + avg_rating_pts)
    stale_pts = min(20.0, (stale_count / total_apps) * 30.0)
    barrier_pts = min(15.0, (low_barrier_count / total_apps) * 15.0)
    presence_pts = (5.0 if ios_count > 0 else 0.0) + (5.0 if android_count > 0 else 0.0)

    opportunity_score = round(
        min(100.0, max(0.0, monetization_pts + weakness_pts + stale_pts + barrier_pts + presence_pts)),
        2,
    )

    notes_parts = [
        f"Monetized: {monetized_count}/{total_apps}",
        f"Weak (<4.2★): {low_rating_count}",
        f"Stale (>365d): {stale_count}",
        f"Low reviews (<1k): {low_barrier_count}",
    ]
    if avg_top_rating > 0:
        notes_parts.append(f"Avg rating: {avg_top_rating:.2f}★")

    return KeywordOpportunity(
        keyword=keyword,
        source=source,
        country=country,
        ios_app_count=ios_count,
        android_app_count=android_count,
        avg_top_rating=avg_top_rating,
        stale_app_count=stale_count,
        low_rating_app_count=low_rating_count,
        monetized_app_count=monetized_count,
        opportunity_score=opportunity_score,
        notes=" | ".join(notes_parts),
    )


__all__ = [
    "PAIN_QUERY_TEMPLATES",
    "fetch_google_suggest",
    "expand_keywords",
    "score_app_weakness",
    "score_keyword_opportunity",
    "score_review_text",
    "parse_iso_datetime",
    "days_since_update",
]
