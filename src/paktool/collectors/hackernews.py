"""Hacker News pain-point and Ask HN collector via Algolia Search API."""

from __future__ import annotations

import asyncio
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

HN_ALGOLIA_SEARCH_URL = "https://hn.algolia.com/api/v1/search"


def _build_hn_queries(seed: str) -> list[str]:
    return [
        f"{seed} app",
        f"is there an app {seed}",
        f"{seed} alternative",
        f"Ask HN {seed}",
    ]


def _detect_hn_community(raw_tags: Any, search_tag: str) -> str:
    tags = set(raw_tags) if isinstance(raw_tags, list) else set()
    if "ask_hn" in tags:
        return "ask_hn"
    if "show_hn" in tags:
        return "show_hn"
    if search_tag == "comment" or "comment" in tags:
        return "comment"
    return "hackernews"


def _parse_hn_hit(hit: dict[str, Any], search_tag: str, query: str) -> CommunityPost | None:
    object_id = str(hit.get("objectID") or hit.get("story_id") or "").strip()
    if not object_id:
        return None

    is_comment = search_tag == "comment" or hit.get("comment_text") is not None
    if is_comment:
        body = clean_html_text(hit.get("comment_text"))
        raw_title = hit.get("story_title") or hit.get("title") or ""
        title = clean_html_text(raw_title)
        if not title and body:
            title = body[:90] + ("..." if len(body) > 90 else "")
    else:
        title = clean_html_text(hit.get("title") or hit.get("story_title") or "")
        body = clean_html_text(hit.get("story_text"))

    if not title and not body:
        return None

    hn_item_url = f"https://news.ycombinator.com/item?id={object_id}"
    url = str(hit.get("url") or "").strip() or hn_item_url
    author = str(hit.get("author") or "").strip()
    score = safe_int(hit.get("points"))
    num_comments = safe_int(hit.get("num_comments"))
    created_at = str(hit.get("created_at") or "").strip() or epoch_to_iso(hit.get("created_at_i"))
    community = _detect_hn_community(hit.get("_tags"), search_tag)

    pain_score, pain_tags, is_unsolved = score_pain_text(
        title=title,
        body=body,
        engagement=max(0, score) + max(0, num_comments),
    )

    return CommunityPost(
        source="hackernews",
        external_id=object_id,
        community=community,
        title=title,
        body=body,
        url=url,
        author=author,
        score=score,
        num_comments=num_comments,
        created_at=created_at,
        matched_query=query,
        pain_score=pain_score,
        pain_tags=pain_tags,
        is_unsolved_request=is_unsolved,
    )


async def _fetch_hn_batch(
    client: AsyncRateLimitedClient,
    query: str,
    tag: str,
    hits_per_page: int,
) -> tuple[str, str, Any]:
    try:
        payload = await client.get_json(
            HN_ALGOLIA_SEARCH_URL,
            params={
                "query": query,
                "tags": tag,
                "hitsPerPage": hits_per_page,
            },
        )
        return query, tag, payload
    except Exception:
        return query, tag, None


async def search_hn_pain_posts(
    client: AsyncRateLimitedClient,
    seed: str,
    limit: int = 30,
) -> list[CommunityPost]:
    """Search Hacker News stories and comments via Algolia for pain signals around ``seed``."""
    clean_seed = (seed or "").strip()
    if not clean_seed or limit <= 0:
        return []

    hits_per_page = min(30, max(10, limit))
    queries = _build_hn_queries(clean_seed)
    tasks = [
        _fetch_hn_batch(client, query, tag, hits_per_page)
        for query in queries
        for tag in ("story", "comment")
    ]
    responses = await asyncio.gather(*tasks, return_exceptions=True)

    posts: list[CommunityPost] = []
    for item in responses:
        if isinstance(item, Exception):
            continue
        query, tag, payload = item
        if not isinstance(payload, dict):
            continue
        hits = payload.get("hits")
        if not isinstance(hits, list):
            continue
        for hit in hits:
            if not isinstance(hit, dict):
                continue
            post = _parse_hn_hit(hit, tag, query)
            if post is not None:
                posts.append(post)

    return finalize_community_posts(posts, limit)
