"""Apple App Store collectors: Search Hints, Search API, Top Charts RSS, and Web Enrichment."""

from __future__ import annotations

import asyncio
import json
import logging
import plistlib
import re
from typing import Any, Literal

from bs4 import BeautifulSoup

from paktool.http_client import AsyncRateLimitedClient
from paktool.models import AppRecord, AppReview

logger = logging.getLogger(__name__)

IOS_GENRE_IDS: dict[str, int] = {
    "all": 0,
    "business": 6000,
    "productivity": 6007,
    "utilities": 6002,
    "finance": 6015,
    "health": 6013,
    "education": 6017,
    "lifestyle": 6012,
    "photo": 6008,
    "shopping": 6024,
    "travel": 6003,
    "social": 6005,
}

APPLE_STOREFRONTS: dict[str, str] = {
    "us": "143441-1,29",
    "gb": "143444-1,29",
    "vn": "143471-2,29",
    "au": "143460-1,29",
    "ca": "143455-1,29",
}

_BROWSER_HEADERS: dict[str, str] = {
    "User-Agent": (
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    ),
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
    "Accept-Language": "en-US,en;q=0.9",
}

_IAP_DESCRIPTION_PATTERN = re.compile(
    r"\b(?:in-app purchases?|subscriptions?|auto-renew(?:ing|al)?|free trial|"
    r"upgrade to pro|pro version|pro plan|premium version|premium plan)\b",
    re.IGNORECASE,
)

_RSS_ID_PATTERN = re.compile(r"/id(\d+)")


def _description_suggests_iap(description: str) -> bool:
    return bool(description and _IAP_DESCRIPTION_PATTERN.search(description))


def _safe_float(value: Any, default: float = 0.0) -> float:
    if value is None or isinstance(value, bool):
        return default
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def _safe_int(value: Any, default: int = 0) -> int:
    if value is None or isinstance(value, bool):
        return default
    try:
        return int(float(value))
    except (TypeError, ValueError):
        return default


def _build_itunes_app_record(
    item: dict[str, Any],
    *,
    matched_keyword: str = "",
    force_iap: bool = False,
) -> AppRecord | None:
    """Convert an iTunes Search/Lookup JSON item into a scored ``AppRecord``."""
    from paktool.collectors.keywords import score_app_weakness

    raw_id = item.get("trackId")
    name = str(item.get("trackName") or item.get("trackCensoredName") or "").strip()
    if raw_id is None or not name:
        return None

    description = str(item.get("description") or "")
    price = _safe_float(item.get("price"), 0.0)
    has_iap = bool(
        force_iap
        or item.get("hasInAppPurchases")
        or _description_suggests_iap(description)
    )

    record = AppRecord(
        platform="ios",
        store_id=str(raw_id),
        name=name,
        developer=str(item.get("artistName") or item.get("sellerName") or ""),
        category=str(item.get("primaryGenreName") or ""),
        rating=round(_safe_float(item.get("averageUserRating"), 0.0), 2),
        rating_count=_safe_int(item.get("userRatingCount"), 0),
        price=price,
        currency=str(item.get("currency") or "USD"),
        has_iap=has_iap,
        last_updated=item.get("currentVersionReleaseDate") or item.get("releaseDate"),
        url=str(item.get("trackViewUrl") or ""),
        description=description,
        matched_keyword=matched_keyword,
    )
    record.weakness_score = score_app_weakness(record)
    return record


async def fetch_apple_hints(
    client: AsyncRateLimitedClient,
    term: str,
    country: str = "us",
) -> list[str]:
    """Fetch App Store autocomplete hints from Apple's XML plist endpoint."""
    if not term or not term.strip():
        return []

    storefront = APPLE_STOREFRONTS.get(country.lower().strip(), "143441-1,29")
    url = "https://search.itunes.apple.com/WebObjects/MZSearchHints.woa/wa/hints"
    params = {"clientApplication": "Software", "term": term}
    headers = {
        "User-Agent": _BROWSER_HEADERS["User-Agent"],
        "X-Apple-Store-Front": storefront,
    }

    try:
        response = await client.get(url, params=params, headers=headers)
        if response.status_code != 200 or not response.content:
            return []
        data = plistlib.loads(response.content)
    except Exception as exc:
        logger.debug("Apple hints failed for %r (%s): %s", term, country, exc)
        return []

    if not isinstance(data, dict):
        return []

    hints: list[str] = []
    for entry in data.get("hints", []):
        if isinstance(entry, dict) and entry.get("term"):
            cleaned = str(entry["term"]).strip()
            if cleaned:
                hints.append(cleaned)
    return hints


async def search_ios_apps(
    client: AsyncRateLimitedClient,
    term: str,
    country: str = "us",
    limit: int = 10,
) -> list[AppRecord]:
    """Search the Apple App Store via the iTunes Search API."""
    clean_term = " ".join(term.split())
    if not clean_term or limit <= 0:
        return []

    url = "https://itunes.apple.com/search"
    params = {
        "term": clean_term,
        "entity": "software",
        "country": country.lower().strip() or "us",
        "limit": limit,
    }
    try:
        data = await client.get_json(
            url,
            params=params,
            headers={"User-Agent": _BROWSER_HEADERS["User-Agent"]},
        )
    except Exception as exc:
        logger.warning("iTunes search failed for %r (%s): %s", clean_term, country, exc)
        return []

    if not isinstance(data, dict):
        return []

    apps: list[AppRecord] = []
    for item in data.get("results", []):
        if not isinstance(item, dict):
            continue
        record = _build_itunes_app_record(item, matched_keyword=clean_term)
        if record is not None:
            apps.append(record)
    return apps


def _extract_serialized_server_data(html: str) -> list[Any]:
    if not html:
        return []
    soup = BeautifulSoup(html, "html.parser")
    payloads: list[Any] = []
    for script in soup.find_all("script", id="serialized-server-data"):
        raw = script.string or script.get_text()
        if not raw or not raw.strip():
            continue
        try:
            payloads.append(json.loads(raw))
        except json.JSONDecodeError as exc:
            logger.debug("Failed parsing serialized-server-data JSON: %s", exc)
    return payloads


def _format_text_pair(item: dict[str, Any]) -> str | None:
    leading = str(item.get("leadingText") or "").strip()
    trailing = str(item.get("trailingText") or "").strip()
    if leading and trailing:
        return f"{leading}: {trailing}"
    return leading or trailing or None


def _collect_iap_and_reviews(
    payloads: list[Any],
    *,
    app_id: str,
    app_name: str,
    max_rating: int,
) -> tuple[list[str], list[AppReview]]:
    from paktool.collectors.keywords import score_review_text

    iap_items: list[str] = []
    seen_iaps: set[str] = set()
    fallback_iaps: list[str] = []
    seen_fallback_iaps: set[str] = set()
    found_iap_section = False

    reviews: list[AppReview] = []
    seen_review_ids: set[str] = set()

    def add_iap(target: list[str], seen: set[str], value: str | None) -> None:
        if value and value not in seen:
            seen.add(value)
            target.append(value)

    def walk(node: Any, *, inside_iap: bool = False) -> None:
        nonlocal found_iap_section
        if isinstance(node, dict):
            kind = node.get("$kind")
            title_lower = str(node.get("title") or "").lower()
            is_iap_node = (
                inside_iap
                or "in-app purchase" in title_lower
                or "inapppurchase" in str(node.get("id") or "").lower()
            )
            if is_iap_node and not inside_iap:
                found_iap_section = True

            if kind == "textPair":
                formatted = _format_text_pair(node)
                if inside_iap:
                    add_iap(iap_items, seen_iaps, formatted)
                else:
                    add_iap(fallback_iaps, seen_fallback_iaps, formatted)

            if kind == "Review" and node.get("id") is not None:
                review_id = str(node["id"]).strip()
                raw_rating = node.get("rating")
                if review_id and review_id not in seen_review_ids and raw_rating is not None:
                    try:
                        rating = int(float(raw_rating))
                    except (TypeError, ValueError):
                        rating = 0
                    if 1 <= rating <= max_rating:
                        title = str(node.get("title") or "").strip()
                        body = str(node.get("contents") or "").strip() or title
                        if body:
                            seen_review_ids.add(review_id)
                            pain_score, pain_tags = score_review_text(title, body, rating=rating)
                            reviews.append(
                                AppReview(
                                    platform="ios",
                                    app_store_id=app_id,
                                    app_name=app_name,
                                    review_id=review_id,
                                    rating=rating,
                                    title=title,
                                    body=body,
                                    author=str(node.get("reviewerName") or "").strip(),
                                    reviewed_at=str(node.get("date") or "").strip() or None,
                                    pain_score=pain_score,
                                    pain_tags=pain_tags,
                                )
                            )

            for key, value in node.items():
                child_iap = is_iap_node or ("inapppurchase" in str(key).lower())
                if child_iap and not inside_iap and "inapppurchase" in str(key).lower():
                    found_iap_section = True
                walk(value, inside_iap=child_iap)

        elif isinstance(node, list):
            for item in node:
                walk(item, inside_iap=inside_iap)

    for payload in payloads:
        walk(payload)

    final_iaps = iap_items if found_iap_section else fallback_iaps
    reviews.sort(key=lambda r: (-r.pain_score, r.rating))
    return final_iaps, reviews


async def fetch_ios_app_enrichment(
    client: AsyncRateLimitedClient,
    app_id: str,
    app_name: str = "",
    country: str = "us",
    max_rating: int = 3,
) -> tuple[list[str], list[AppReview]]:
    """Scrape App Store web pages for IAP tiers and customer reviews via serialized JSON."""
    raw_id = str(app_id).strip()
    clean_id = raw_id[2:] if raw_id.startswith("id") and raw_id[2:].isdigit() else raw_id
    if not clean_id:
        return [], []

    cc = country.lower().strip() or "us"
    urls = [
        f"https://apps.apple.com/{cc}/app/id{clean_id}",
        f"https://apps.apple.com/{cc}/app/id{clean_id}?see-all=reviews",
    ]
    responses = await asyncio.gather(
        *(client.get(url, headers=_BROWSER_HEADERS) for url in urls),
        return_exceptions=True,
    )

    payloads: list[Any] = []
    for url, resp in zip(urls, responses):
        if isinstance(resp, Exception):
            logger.debug("App Store page fetch failed for %s: %s", url, resp)
            continue
        if resp.status_code != 200 or not resp.text:
            logger.debug("App Store page returned %s for %s", resp.status_code, url)
            continue
        payloads.extend(_extract_serialized_server_data(resp.text))

    if not payloads:
        return [], []

    return _collect_iap_and_reviews(
        payloads,
        app_id=clean_id,
        app_name=app_name,
        max_rating=max_rating,
    )


def _extract_rss_entry_id(entry: dict[str, Any]) -> str:
    id_block = entry.get("id")
    if isinstance(id_block, dict):
        attrs = id_block.get("attributes")
        if isinstance(attrs, dict) and attrs.get("im:id"):
            return str(attrs["im:id"]).strip()
        label = str(id_block.get("label") or "")
        match = _RSS_ID_PATTERN.search(label)
        if match:
            return match.group(1)
    return ""


def _extract_rss_fallback_record(
    entry: dict[str, Any],
    *,
    store_id: str,
    matched_keyword: str,
    force_iap: bool,
) -> AppRecord | None:
    from paktool.collectors.keywords import score_app_weakness

    name = str((entry.get("im:name") or {}).get("label") or "").strip()
    if not name:
        return None

    price_attrs = (entry.get("im:price") or {}).get("attributes") or {}
    cat_attrs = (entry.get("category") or {}).get("attributes") or {}
    links = entry.get("link")
    url = ""
    if isinstance(links, list) and links:
        first_attrs = links[0].get("attributes") if isinstance(links[0], dict) else {}
        url = str((first_attrs or {}).get("href") or "")
    elif isinstance(links, dict):
        url = str((links.get("attributes") or {}).get("href") or "")
    if not url:
        url = str((entry.get("id") or {}).get("label") or "")

    description = str((entry.get("summary") or {}).get("label") or "")
    record = AppRecord(
        platform="ios",
        store_id=store_id,
        name=name,
        developer=str((entry.get("im:artist") or {}).get("label") or ""),
        category=str(cat_attrs.get("label") or cat_attrs.get("term") or ""),
        price=_safe_float(price_attrs.get("amount"), 0.0),
        currency=str(price_attrs.get("currency") or "USD"),
        has_iap=bool(force_iap or _description_suggests_iap(description)),
        url=url,
        description=description,
        matched_keyword=matched_keyword,
    )
    record.weakness_score = score_app_weakness(record)
    return record


async def _batch_lookup_ios_apps(
    client: AsyncRateLimitedClient,
    app_ids: list[str],
    country: str,
) -> dict[str, dict[str, Any]]:
    lookup_map: dict[str, dict[str, Any]] = {}
    if not app_ids:
        return lookup_map

    url = "https://itunes.apple.com/lookup"
    headers = {"User-Agent": _BROWSER_HEADERS["User-Agent"]}
    batches = [app_ids[i : i + 50] for i in range(0, len(app_ids), 50)]
    responses = await asyncio.gather(
        *(
            client.get_json(url, params={"id": ",".join(batch), "country": country}, headers=headers)
            for batch in batches
        ),
        return_exceptions=True,
    )
    for res in responses:
        if isinstance(res, Exception) or not isinstance(res, dict):
            continue
        for item in res.get("results", []):
            if isinstance(item, dict) and item.get("trackId") is not None:
                lookup_map[str(item["trackId"])] = item
    return lookup_map


async def fetch_ios_top_charts(
    client: AsyncRateLimitedClient,
    chart: Literal["topgrossing", "topfree", "toppaid"] = "topgrossing",
    category: str = "productivity",
    country: str = "us",
    limit: int = 25,
) -> list[AppRecord]:
    """Fetch Apple App Store Top Charts RSS feed and batch-enrich via Lookup API."""
    if chart not in ("topgrossing", "topfree", "toppaid"):
        raise ValueError(f"Unsupported iOS chart type: {chart!r}")

    cc = country.lower().strip() or "us"
    cat_key = category.lower().strip() or "productivity"
    if cat_key in IOS_GENRE_IDS:
        genre_id = IOS_GENRE_IDS[cat_key]
    elif cat_key.isdigit():
        genre_id = int(cat_key)
    else:
        genre_id = IOS_GENRE_IDS["productivity"]

    clamped_limit = max(1, min(int(limit), 200))
    rss_url = (
        f"https://itunes.apple.com/{cc}/rss/{chart}applications/"
        f"limit={clamped_limit}/genre={genre_id}/json"
    )
    try:
        rss_data = await client.get_json(
            rss_url,
            headers={"User-Agent": _BROWSER_HEADERS["User-Agent"]},
        )
    except Exception as exc:
        logger.warning("iOS top charts RSS failed (%s/%s/%s): %s", chart, category, cc, exc)
        return []

    if not isinstance(rss_data, dict):
        return []

    raw_entries = (rss_data.get("feed") or {}).get("entry", [])
    if isinstance(raw_entries, dict):
        raw_entries = [raw_entries]
    if not isinstance(raw_entries, list):
        return []

    ordered_entries: list[tuple[str, dict[str, Any]]] = []
    seen_ids: set[str] = set()
    for entry in raw_entries:
        if not isinstance(entry, dict):
            continue
        store_id = _extract_rss_entry_id(entry)
        if store_id and store_id not in seen_ids:
            seen_ids.add(store_id)
            ordered_entries.append((store_id, entry))

    lookup_map = await _batch_lookup_ios_apps(
        client,
        [store_id for store_id, _ in ordered_entries],
        cc,
    )

    matched_keyword = f"chart:{chart}:{cat_key}"
    force_iap = chart == "topgrossing"
    apps: list[AppRecord] = []
    for store_id, entry in ordered_entries:
        lookup_item = lookup_map.get(store_id)
        if lookup_item is not None:
            record = _build_itunes_app_record(
                lookup_item,
                matched_keyword=matched_keyword,
                force_iap=force_iap,
            )
        else:
            record = _extract_rss_fallback_record(
                entry,
                store_id=store_id,
                matched_keyword=matched_keyword,
                force_iap=force_iap,
            )
        if record is not None:
            apps.append(record)
    return apps


__all__ = [
    "IOS_GENRE_IDS",
    "APPLE_STOREFRONTS",
    "fetch_apple_hints",
    "search_ios_apps",
    "fetch_ios_app_enrichment",
    "fetch_ios_top_charts",
]
