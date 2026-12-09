"""Google Play Store collectors using google-play-scraper wrapped for asyncio."""

from __future__ import annotations

import asyncio
import logging
import re
from datetime import datetime, timezone
from typing import Any

import google_play_scraper

from paktool.models import AppRecord, AppReview

logger = logging.getLogger(__name__)

_PRICE_NUM_PATTERN = re.compile(r"(\d+(?:\.\d+)?)")
_MAX_CONCURRENCY = 4


def _parse_price(raw: Any) -> float:
    if raw is None or isinstance(raw, bool):
        return 0.0
    if isinstance(raw, (int, float)):
        return max(0.0, float(raw))
    text = str(raw).strip()
    if not text or text.lower() == "free":
        return 0.0
    match = _PRICE_NUM_PATTERN.search(text.replace(",", ""))
    if match:
        try:
            return max(0.0, float(match.group(1)))
        except ValueError:
            return 0.0
    return 0.0


def _safe_int(raw: Any, default: int = 0) -> int:
    if raw is None or isinstance(raw, bool):
        return default
    try:
        return int(float(raw))
    except (TypeError, ValueError):
        return default


def _safe_float(raw: Any, default: float = 0.0) -> float:
    if raw is None or isinstance(raw, bool):
        return default
    try:
        return float(raw)
    except (TypeError, ValueError):
        return default


def _format_updated_timestamp(updated: Any, last_updated_on: Any = None) -> str | None:
    from paktool.collectors.keywords import parse_iso_datetime

    if isinstance(updated, (int, float)) and not isinstance(updated, bool) and updated > 0:
        ts = float(updated)
        if ts > 1_000_000_000_000:
            ts /= 1000.0
        try:
            return datetime.fromtimestamp(ts, tz=timezone.utc).isoformat()
        except (OSError, OverflowError, ValueError):
            pass

    if isinstance(updated, datetime):
        dt = updated if updated.tzinfo else updated.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc).isoformat()

    if isinstance(updated, str) and updated.strip():
        parsed = parse_iso_datetime(updated)
        return parsed.isoformat() if parsed else updated.strip()

    if isinstance(last_updated_on, str) and last_updated_on.strip():
        parsed = parse_iso_datetime(last_updated_on)
        return parsed.isoformat() if parsed else last_updated_on.strip()

    return None


def _format_review_datetime(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, datetime):
        dt = value if value.tzinfo else value.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc).isoformat()
    text = str(value).strip()
    return text or None


async def search_android_apps(
    term: str,
    country: str = "us",
    lang: str = "en",
    limit: int = 10,
) -> list[AppRecord]:
    """Search Google Play apps and enrich metadata via ``google_play_scraper.app``."""
    from paktool.collectors.keywords import score_app_weakness

    clean_term = " ".join(term.split())
    if not clean_term or limit <= 0:
        return []

    cc = country.lower().strip() or "us"
    hl = lang.lower().strip() or "en"

    try:
        raw_hits = await asyncio.to_thread(
            google_play_scraper.search,
            clean_term,
            n_hits=limit,
            lang=hl,
            country=cc,
        )
    except Exception as exc:
        logger.warning("Google Play search failed for %r (%s/%s): %s", clean_term, cc, hl, exc)
        return []

    if not isinstance(raw_hits, list) or not raw_hits:
        return []

    hits: list[dict[str, Any]] = [
        item for item in raw_hits[:limit] if isinstance(item, dict) and item.get("appId")
    ]
    if not hits:
        return []

    semaphore = asyncio.Semaphore(_MAX_CONCURRENCY)

    async def fetch_detail(app_id: str) -> dict[str, Any] | None:
        async with semaphore:
            try:
                detail = await asyncio.to_thread(
                    google_play_scraper.app,
                    app_id,
                    lang=hl,
                    country=cc,
                )
                return detail if isinstance(detail, dict) else None
            except Exception as exc:
                logger.debug("Google Play detail lookup failed for %s: %s", app_id, exc)
                return None

    details = await asyncio.gather(
        *(fetch_detail(str(item["appId"])) for item in hits),
        return_exceptions=False,
    )

    records: list[AppRecord] = []
    for item, detail in zip(hits, details):
        app_id = str(item["appId"]).strip()
        info = detail or {}
        name = str(info.get("title") or item.get("title") or app_id).strip()
        price_raw = info.get("price") if info.get("price") is not None else item.get("price")
        score_raw = info.get("score") if info.get("score") is not None else item.get("score")
        iap_summary = str(info.get("inAppProductPrice") or "").strip()

        record = AppRecord(
            platform="android",
            store_id=app_id,
            name=name,
            developer=str(info.get("developer") or item.get("developer") or ""),
            category=str(info.get("genre") or item.get("genre") or ""),
            rating=round(_safe_float(score_raw, 0.0), 2),
            rating_count=_safe_int(info.get("ratings") or info.get("reviews"), 0),
            price=_parse_price(price_raw),
            currency=str(info.get("currency") or item.get("currency") or "USD"),
            has_iap=bool(info.get("offersIAP") or iap_summary),
            iap_summary=iap_summary,
            installs=str(info.get("installs") or item.get("installs") or ""),
            last_updated=_format_updated_timestamp(info.get("updated"), info.get("lastUpdatedOn")),
            url=str(
                info.get("url")
                or f"https://play.google.com/store/apps/details?id={app_id}&hl={hl}&gl={cc}"
            ),
            description=str(info.get("description") or item.get("description") or ""),
            matched_keyword=clean_term,
        )
        record.weakness_score = score_app_weakness(record)
        records.append(record)

    return records


async def fetch_android_reviews(
    app_id: str,
    app_name: str = "",
    country: str = "us",
    lang: str = "en",
    max_rating: int = 3,
    count_per_star: int = 25,
) -> list[AppReview]:
    """Fetch 1★..``max_rating``★ Google Play reviews sorted by newest."""
    from paktool.collectors.keywords import score_review_text

    clean_id = app_id.strip()
    if not clean_id or max_rating < 1 or count_per_star <= 0:
        return []

    cc = country.lower().strip() or "us"
    hl = lang.lower().strip() or "en"
    clamped_max_rating = min(5, max(1, int(max_rating)))
    semaphore = asyncio.Semaphore(_MAX_CONCURRENCY)

    async def fetch_star(star: int) -> list[dict[str, Any]]:
        async with semaphore:
            try:
                result = await asyncio.to_thread(
                    google_play_scraper.reviews,
                    clean_id,
                    lang=hl,
                    country=cc,
                    sort=google_play_scraper.Sort.NEWEST,
                    count=count_per_star,
                    filter_score_with=star,
                )
            except Exception as exc:
                logger.debug("Google Play reviews failed for %s (%d★): %s", clean_id, star, exc)
                return []

        items = result[0] if isinstance(result, tuple) and result else result
        return items if isinstance(items, list) else []

    stars = list(range(1, clamped_max_rating + 1))
    star_batches = await asyncio.gather(*(fetch_star(star) for star in stars))

    reviews: list[AppReview] = []
    seen_ids: set[str] = set()
    for star, batch in zip(stars, star_batches):
        for item in batch:
            if not isinstance(item, dict):
                continue
            review_id = str(item.get("reviewId") or "").strip()
            body = str(item.get("content") or "").strip()
            if not review_id or not body or review_id in seen_ids:
                continue

            rating = _safe_int(item.get("score"), star)
            if rating < 1 or rating > clamped_max_rating:
                continue

            seen_ids.add(review_id)
            thumbs_up = _safe_int(item.get("thumbsUpCount"), 0)
            pain_score, pain_tags = score_review_text(
                "",
                body,
                rating=rating,
                engagement=thumbs_up,
            )
            reviews.append(
                AppReview(
                    platform="android",
                    app_store_id=clean_id,
                    app_name=app_name,
                    review_id=review_id,
                    rating=rating,
                    title="",
                    body=body,
                    author=str(item.get("userName") or "").strip(),
                    reviewed_at=_format_review_datetime(item.get("at")),
                    pain_score=pain_score,
                    pain_tags=pain_tags,
                )
            )

    reviews.sort(key=lambda r: (-r.pain_score, r.rating))
    return reviews


__all__ = ["search_android_apps", "fetch_android_reviews"]
