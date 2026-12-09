"""Reddit pain-point collector with OAuth2 primary and PullPush + Arctic Shift fallbacks."""

from __future__ import annotations

import asyncio
import html
import re
from typing import Any

from paktool.collectors.pain_scorer import (
    epoch_to_iso,
    finalize_community_posts,
    safe_int,
    score_pain_text,
)
from paktool.config import Settings
from paktool.http_client import AsyncRateLimitedClient
from paktool.models import CommunityPost

DEFAULT_PAIN_SUBREDDITS: list[str] = [
    "apps",
    "ios",
    "iphone",
    "androidapps",
    "productivity",
    "SideProject",
    "SaaS",
    "Entrepreneur",
    "smallbusiness",
    "SomebodyMakeThis",
    "AppIdeas",
]

REDDIT_TOKEN_URL = "https://www.reddit.com/api/v1/access_token"
REDDIT_OAUTH_SEARCH_URL = "https://oauth.reddit.com/search"
REDDIT_OAUTH_SUB_SEARCH_URL = "https://oauth.reddit.com/r/{subreddit}/search"
PULLPUSH_SEARCH_URL = "https://api.pullpush.io/reddit/search/submission/"
ARCTIC_SHIFT_SEARCH_URL = "https://arctic-shift.photon-reddit.com/api/posts/search"

_DELETED_MARKERS = {"[deleted]", "[removed]"}
_GENERIC_SEED_TOKENS = {
    "a",
    "an",
    "and",
    "app",
    "apps",
    "assistant",
    "builder",
    "creator",
    "editor",
    "for",
    "free",
    "generator",
    "helper",
    "in",
    "maker",
    "manager",
    "of",
    "on",
    "or",
    "planner",
    "reader",
    "scanner",
    "software",
    "the",
    "to",
    "tool",
    "tools",
    "tracker",
    "viewer",
    "with",
    "without",
}


def _build_pain_queries(seed: str) -> list[str]:
    return [
        f'"{seed}" app',
        f'"{seed}" "is there an app"',
        f'"{seed}" alternative',
        f'"{seed}" (frustrated OR wish)',
    ]


def _extract_seed_tokens(seed: str) -> tuple[list[str], list[str]]:
    raw_tokens = [tok for tok in re.findall(r"\w+", seed.lower()) if len(tok) >= 2]
    specific = [tok for tok in raw_tokens if tok not in _GENERIC_SEED_TOKENS]
    return raw_tokens, specific


def _seed_token_patterns(seed: str) -> list[re.Pattern[str]]:
    raw_tokens, specific = _extract_seed_tokens(seed)
    targets = specific if specific else raw_tokens
    patterns: list[re.Pattern[str]] = []
    for tok in targets:
        if len(tok) >= 5 and tok.endswith("e"):
            patterns.append(re.compile(rf"\b{re.escape(tok[:-1])}"))
        elif len(tok) >= 4:
            patterns.append(re.compile(rf"\b{re.escape(tok)}"))
        else:
            patterns.append(re.compile(rf"\b{re.escape(tok)}s?\b"))
    return patterns


def _matches_seed_tokens(title: str, body: str, seed_patterns: list[re.Pattern[str]]) -> bool:
    if not seed_patterns:
        return True
    haystack = f"{title}\n{body}".lower()
    return any(pat.search(haystack) for pat in seed_patterns)


def _arctic_title_query(seed: str) -> str:
    """Use core domain token for Arctic Shift title search when seed is multi-word."""
    raw_tokens, specific = _extract_seed_tokens(seed)
    if len(specific) == 1 and len(raw_tokens) > 1:
        return specific[0]
    return seed


def _parse_reddit_submission(item: dict[str, Any], matched_query: str) -> CommunityPost | None:
    if item.get("removed_by_category") or item.get("over_18"):
        return None

    post_id = str(item.get("id") or "").strip()
    if not post_id:
        return None

    title = re.sub(r"\s+", " ", html.unescape(str(item.get("title") or ""))).strip()
    body = html.unescape(str(item.get("selftext") or "").strip())

    if not title or title.lower() in _DELETED_MARKERS:
        return None
    if body.lower() in _DELETED_MARKERS:
        return None

    author = str(item.get("author") or "").strip()
    if author.lower() == "[deleted]" and not body:
        return None

    subreddit = str(item.get("subreddit") or "").strip() or "reddit"
    permalink = str(item.get("permalink") or "").strip()
    raw_url = str(item.get("url") or "").strip()

    if permalink:
        if permalink.startswith("http"):
            url = permalink
        else:
            prefix = "" if permalink.startswith("/") else "/"
            url = f"https://www.reddit.com{prefix}{permalink}"
    else:
        url = raw_url or f"https://www.reddit.com/r/{subreddit}/comments/{post_id}/"

    score = safe_int(item.get("score"))
    num_comments = safe_int(item.get("num_comments"))
    created_at = epoch_to_iso(item.get("created_utc"))

    pain_score, pain_tags, is_unsolved = score_pain_text(
        title=title,
        body=body,
        engagement=max(0, score) + max(0, num_comments),
    )

    return CommunityPost(
        source="reddit",
        external_id=post_id,
        community=subreddit,
        title=title,
        body=body,
        url=url,
        author=author,
        score=score,
        num_comments=num_comments,
        created_at=created_at,
        matched_query=matched_query,
        pain_score=pain_score,
        pain_tags=pain_tags,
        is_unsolved_request=is_unsolved,
    )


async def _fetch_json_safe(
    client: AsyncRateLimitedClient,
    url: str,
    params: dict[str, Any],
    headers: dict[str, str] | None = None,
    timeout: float | None = None,
) -> tuple[bool, Any]:
    try:
        payload = await client.get_json(url, params=params, headers=headers, timeout=timeout)
        return True, payload
    except Exception:
        return False, None


async def _search_via_oauth(
    client: AsyncRateLimitedClient,
    seed: str,
    settings: Settings,
    subreddits: list[str],
) -> tuple[list[CommunityPost], bool]:
    try:
        token_resp = await client.post(
            REDDIT_TOKEN_URL,
            data={"grant_type": "client_credentials"},
            auth=(settings.reddit_client_id or "", settings.reddit_client_secret or ""),
            headers={"User-Agent": settings.reddit_user_agent},
        )
        token_resp.raise_for_status()
        token_data = token_resp.json()
    except Exception:
        return [], False

    access_token = token_data.get("access_token") if isinstance(token_data, dict) else None
    if not access_token:
        return [], False

    headers = {
        "Authorization": f"Bearer {access_token}",
        "User-Agent": settings.reddit_user_agent,
    }

    requests: list[tuple[str, Any]] = []
    for query in _build_pain_queries(seed):
        requests.append(
            (
                query,
                _fetch_json_safe(
                    client,
                    REDDIT_OAUTH_SEARCH_URL,
                    params={
                        "q": query,
                        "sort": "relevance",
                        "t": "year",
                        "limit": 25,
                        "type": "link",
                    },
                    headers=headers,
                ),
            )
        )

    for sub in subreddits[:6]:
        requests.append(
            (
                f"r/{sub}:{seed}",
                _fetch_json_safe(
                    client,
                    REDDIT_OAUTH_SUB_SEARCH_URL.format(subreddit=sub),
                    params={
                        "q": seed,
                        "restrict_sr": 1,
                        "sort": "relevance",
                        "t": "year",
                        "limit": 20,
                    },
                    headers=headers,
                ),
            )
        )

    results = await asyncio.gather(*(coro for _, coro in requests), return_exceptions=True)

    posts: list[CommunityPost] = []
    any_ok = False
    for (matched_query, _), result in zip(requests, results):
        if isinstance(result, Exception):
            continue
        ok, payload = result
        if not ok or not isinstance(payload, dict):
            continue
        any_ok = True
        children = (payload.get("data") or {}).get("children")
        if not isinstance(children, list):
            continue
        for child in children:
            if not isinstance(child, dict):
                continue
            item = child.get("data")
            if isinstance(item, dict):
                post = _parse_reddit_submission(item, matched_query)
                if post is not None:
                    posts.append(post)

    return posts, any_ok


async def _search_via_public_fallbacks(
    client: AsyncRateLimitedClient,
    seed: str,
    target_subreddits: list[str],
    explicit_subreddits: bool,
) -> list[CommunityPost]:
    requests: list[tuple[str, Any]] = []

    for query in _build_pain_queries(seed):
        requests.append(
            (
                query,
                _fetch_json_safe(
                    client,
                    PULLPUSH_SEARCH_URL,
                    params={
                        "q": query,
                        "size": 25,
                        "sort": "desc",
                        "sort_type": "score",
                    },
                    timeout=20.0,
                ),
            )
        )

    if explicit_subreddits:
        for sub in target_subreddits[:5]:
            requests.append(
                (
                    f"r/{sub}:{seed}",
                    _fetch_json_safe(
                        client,
                        PULLPUSH_SEARCH_URL,
                        params={
                            "q": seed,
                            "subreddit": sub,
                            "size": 20,
                            "sort": "desc",
                            "sort_type": "score",
                        },
                        timeout=20.0,
                    ),
                )
            )

    # Keep Arctic Shift queries subreddit-scoped + title-constrained to avoid 400/422 errors.
    arctic_title = _arctic_title_query(seed)
    for sub in target_subreddits[:4]:
        requests.append(
            (
                f"r/{sub}:{seed}",
                _fetch_json_safe(
                    client,
                    ARCTIC_SHIFT_SEARCH_URL,
                    params={
                        "subreddit": sub,
                        "title": arctic_title,
                        "limit": 15,
                    },
                ),
            )
        )

    results = await asyncio.gather(*(coro for _, coro in requests), return_exceptions=True)

    posts: list[CommunityPost] = []
    for (matched_query, _), result in zip(requests, results):
        if isinstance(result, Exception):
            continue
        ok, payload = result
        if not ok or not isinstance(payload, dict):
            continue
        data = payload.get("data")
        if not isinstance(data, list):
            continue
        for item in data:
            if isinstance(item, dict):
                post = _parse_reddit_submission(item, matched_query)
                if post is not None:
                    posts.append(post)

    return posts


async def search_reddit_pain_posts(
    client: AsyncRateLimitedClient,
    seed: str,
    settings: Settings,
    subreddits: list[str] | None = None,
    limit: int = 40,
) -> list[CommunityPost]:
    """Search Reddit for pain points using OAuth2 primary or PullPush + Arctic Shift fallbacks."""
    clean_seed = (seed or "").strip()
    if not clean_seed or limit <= 0:
        return []

    explicit_subreddits = subreddits is not None and any(s.strip() for s in subreddits)
    target_subreddits = [
        s.strip() for s in (subreddits if explicit_subreddits else DEFAULT_PAIN_SUBREDDITS) if s and s.strip()
    ]
    if not target_subreddits:
        target_subreddits = list(DEFAULT_PAIN_SUBREDDITS)

    posts: list[CommunityPost] = []
    has_oauth = bool(settings.reddit_client_id and settings.reddit_client_secret)

    if has_oauth:
        oauth_posts, oauth_ok = await _search_via_oauth(
            client,
            clean_seed,
            settings,
            target_subreddits,
        )
        posts.extend(oauth_posts)
        if not oauth_ok or not oauth_posts:
            posts.extend(
                await _search_via_public_fallbacks(
                    client,
                    clean_seed,
                    target_subreddits,
                    explicit_subreddits,
                )
            )
    else:
        posts.extend(
            await _search_via_public_fallbacks(
                client,
                clean_seed,
                target_subreddits,
                explicit_subreddits,
            )
        )

    seed_patterns = _seed_token_patterns(clean_seed)
    posts = [
        post
        for post in posts
        if (explicit_subreddits and post.matched_query.startswith("r/"))
        or _matches_seed_tokens(post.title, post.body, seed_patterns)
    ]

    return finalize_community_posts(posts, limit)
