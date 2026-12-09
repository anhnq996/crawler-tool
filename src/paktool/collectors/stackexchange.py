"""StackExchange pain-point and software-recommendation collector."""

from __future__ import annotations

import asyncio
import html
from typing import Any

from paktool.collectors.pain_scorer import (
    clean_html_text,
    epoch_to_iso,
    finalize_community_posts,
    safe_int,
    score_pain_text,
)
from paktool.http_client import AsyncRateLimitedClient
from paktool.models import CommunityPost

STACKEXCHANGE_SEARCH_URL = "https://api.stackexchange.com/2.3/search/advanced"
DEFAULT_STACKEXCHANGE_SITES: list[str] = ["softwarerecs", "apple", "android"]


def _parse_stackexchange_item(
    item: dict[str, Any],
    site: str,
    seed: str,
) -> CommunityPost | None:
    qid = item.get("question_id")
    if qid is None or str(qid).strip() == "":
        return None

    external_id = f"{site}:{str(qid).strip()}"
    title = clean_html_text(item.get("title"))
    body = clean_html_text(item.get("body"))
    if not title and not body:
        return None

    owner = item.get("owner") if isinstance(item.get("owner"), dict) else {}
    author = html.unescape(str(owner.get("display_name") or "").strip())
    score = safe_int(item.get("score"))
    num_comments = safe_int(item.get("answer_count"))
    created_at = epoch_to_iso(item.get("creation_date"))
    url = str(item.get("link") or "").strip()

    pain_score, pain_tags, is_unsolved = score_pain_text(
        title=title,
        body=body,
        engagement=max(0, score) + max(0, num_comments),
    )

    return CommunityPost(
        source="stackexchange",
        external_id=external_id,
        community=site,
        title=title,
        body=body,
        url=url,
        author=author,
        score=score,
        num_comments=num_comments,
        created_at=created_at,
        matched_query=seed,
        pain_score=pain_score,
        pain_tags=pain_tags,
        is_unsolved_request=is_unsolved,
    )


async def _fetch_site_questions(
    client: AsyncRateLimitedClient,
    site: str,
    seed: str,
) -> tuple[str, Any]:
    try:
        payload = await client.get_json(
            STACKEXCHANGE_SEARCH_URL,
            params={
                "q": seed,
                "site": site,
                "order": "desc",
                "sort": "relevance",
                "filter": "withbody",
                "pagesize": 15,
            },
        )
        return site, payload
    except Exception:
        return site, None


async def search_stackexchange_pain_posts(
    client: AsyncRateLimitedClient,
    seed: str,
    sites: list[str] | None = None,
    limit: int = 30,
) -> list[CommunityPost]:
    """Search StackExchange sites (e.g. softwarerecs, apple, android) for pain points."""
    clean_seed = (seed or "").strip()
    if not clean_seed or limit <= 0:
        return []

    target_sites = [s.strip() for s in (sites or DEFAULT_STACKEXCHANGE_SITES) if s and s.strip()]
    if not target_sites:
        return []

    responses = await asyncio.gather(
        *(_fetch_site_questions(client, site, clean_seed) for site in target_sites),
        return_exceptions=True,
    )

    posts: list[CommunityPost] = []
    for entry in responses:
        if isinstance(entry, Exception):
            continue
        site, payload = entry
        if not isinstance(payload, dict):
            continue
        items = payload.get("items")
        if not isinstance(items, list):
            continue
        for item in items:
            if not isinstance(item, dict):
                continue
            post = _parse_stackexchange_item(item, site, clean_seed)
            if post is not None:
                posts.append(post)

    return finalize_community_posts(posts, limit)
