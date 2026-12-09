"""Pain-point clustering and MVP opportunity synthesis (heuristic + optional LLM)."""

from __future__ import annotations

import asyncio
import json
import logging
import math
import re
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from typing import Any

from paktool.collectors.pain_scorer import score_pain_text
from paktool.config import Settings
from paktool.models import (
    AppRecord,
    AppReview,
    CommunityPost,
    KeywordOpportunity,
    PainCluster,
)

logger = logging.getLogger(__name__)

# Priority order when picking a cluster's primary tag (actionable domain pain first).
PRIMARY_TAG_PRIORITY: tuple[str, ...] = (
    "pricing",
    "ads_paywall",
    "privacy_offline",
    "sync_export",
    "missing_feature",
    "bug_crash",
    "ux_friction",
    "unsolved_request",
    "willingness_to_pay",
)

STOPWORDS: frozenset[str] = frozenset(
    {
        "a",
        "about",
        "above",
        "after",
        "again",
        "against",
        "all",
        "also",
        "am",
        "an",
        "and",
        "any",
        "anyone",
        "app",
        "apps",
        "application",
        "are",
        "around",
        "as",
        "at",
        "away",
        "back",
        "bad",
        "be",
        "because",
        "been",
        "before",
        "being",
        "best",
        "better",
        "between",
        "both",
        "but",
        "by",
        "can",
        "cannot",
        "cant",
        "could",
        "day",
        "days",
        "did",
        "didn",
        "do",
        "does",
        "doesn",
        "doing",
        "don",
        "done",
        "down",
        "each",
        "even",
        "ever",
        "every",
        "everyone",
        "everything",
        "few",
        "find",
        "first",
        "for",
        "from",
        "get",
        "getting",
        "give",
        "go",
        "going",
        "good",
        "got",
        "great",
        "had",
        "has",
        "have",
        "having",
        "he",
        "help",
        "her",
        "here",
        "hers",
        "him",
        "his",
        "how",
        "however",
        "i",
        "if",
        "in",
        "into",
        "is",
        "isn",
        "it",
        "its",
        "itself",
        "just",
        "keep",
        "know",
        "last",
        "like",
        "little",
        "looking",
        "lot",
        "made",
        "make",
        "makes",
        "many",
        "may",
        "me",
        "might",
        "more",
        "most",
        "much",
        "must",
        "my",
        "myself",
        "need",
        "needed",
        "needs",
        "never",
        "new",
        "no",
        "none",
        "nor",
        "not",
        "now",
        "of",
        "off",
        "often",
        "on",
        "once",
        "one",
        "only",
        "open",
        "or",
        "other",
        "our",
        "ours",
        "out",
        "over",
        "own",
        "people",
        "please",
        "put",
        "quite",
        "really",
        "right",
        "said",
        "same",
        "say",
        "see",
        "seem",
        "she",
        "should",
        "since",
        "so",
        "some",
        "someone",
        "something",
        "still",
        "such",
        "sure",
        "take",
        "than",
        "that",
        "the",
        "their",
        "theirs",
        "them",
        "then",
        "there",
        "these",
        "they",
        "thing",
        "things",
        "think",
        "this",
        "those",
        "though",
        "through",
        "time",
        "to",
        "too",
        "try",
        "trying",
        "two",
        "under",
        "until",
        "up",
        "use",
        "used",
        "user",
        "users",
        "using",
        "very",
        "want",
        "wanted",
        "wants",
        "was",
        "wasn",
        "way",
        "we",
        "well",
        "were",
        "what",
        "when",
        "where",
        "which",
        "while",
        "who",
        "why",
        "will",
        "wish",
        "with",
        "without",
        "won",
        "work",
        "worked",
        "working",
        "works",
        "would",
        "year",
        "years",
        "yet",
        "you",
        "your",
        "yours",
        "https",
        "http",
        "www",
        "com",
        "org",
        "net",
        "io",
        "github",
        "google",
        "launch",
        "show",
        "ask",
        "amp",
        "href",
        "quot",
    }
)

WTP_PHRASE_RE = re.compile(
    r"\b(?:would pay|i'?d pay|willing to pay|happy to pay|gladly pay|pay for|"
    r"worth paying|one[- ]time|lifetime|subscription|monthly fee|yearly fee|"
    r"paywall|overpriced|expensive)\b",
    re.IGNORECASE,
)

TAG_METADATA: dict[str, dict[str, str]] = {
    "pricing": {
        "label": "Subscription Fatigue & Pricing Friction",
        "gap": "Incumbents lock basic workflows behind expensive recurring subscriptions instead of transparent one-time or fair-tier pricing.",
        "mvp": "Launch a lightweight, focused alternative with a fair one-time unlock or low-friction tier covering the core workflow cleanly.",
    },
    "ads_paywall": {
        "label": "Intrusive Ads & Aggressive Paywalls",
        "gap": "Users abandon existing apps due to unskippable ads and premature paywalls blocking core daily tasks.",
        "mvp": "Build an ad-free, fast-loading core utility with generous free daily limits and an honest pro upgrade.",
    },
    "privacy_offline": {
        "label": "Offline-First & Privacy-Preserving Alternative",
        "gap": "Existing solutions force account creation, cloud tracking, or fail completely without reliable internet access.",
        "mvp": "Ship a local-first, zero-account app with full offline support and optional encrypted local backup.",
    },
    "sync_export": {
        "label": "Data Export, Backup & Cross-Device Sync Gaps",
        "gap": "Users feel trapped by vendor lock-in, broken cloud sync, or missing CSV/PDF/JSON export formats.",
        "mvp": "Prioritize reliable multi-format export (CSV/PDF/JSON) and conflict-free iCloud/Drive or cross-platform sync from day one.",
    },
    "missing_feature": {
        "label": "Missing Core Workflow Capabilities",
        "gap": "Popular incumbents omit high-demand workflow features that power users and niche segments repeatedly ask for.",
        "mvp": "Focus the MVP directly on the top requested missing capabilities with clean defaults and zero feature bloat.",
    },
    "bug_crash": {
        "label": "Reliability, Crashes & Data-Loss Pain",
        "gap": "Top-ranking competitors suffer from crashes, freezes, broken updates, and silent data loss.",
        "mvp": "Differentiate on rock-solid stability, instant startup, automated local snapshots, and regression-tested core flows.",
    },
    "ux_friction": {
        "label": "Bloated UX & Steep Learning Curve",
        "gap": "Existing tools feel cluttered, overly complex, and require too many taps to finish simple tasks.",
        "mvp": "Design an opinionated, 2-tap mobile-first workflow that solves the primary job in under 30 seconds.",
    },
    "unsolved_request": {
        "label": "Unmet Demand & Active App Searches",
        "gap": "Users actively ask communities for a dedicated tool because current alternatives do not fit their exact workflow.",
        "mvp": "Build a purpose-built tool tailored directly to the exact workflow described in community request threads.",
    },
    "willingness_to_pay": {
        "label": "High Willingness-to-Pay Niche Pain",
        "gap": "Users explicitly express readiness to pay for a reliable solution that removes recurring manual workarounds.",
        "mvp": "Ship a polished, time-saving MVP targeting these high-intent users with clear ROI and straightforward paid tiers.",
    },
    "general_pain": {
        "label": "Recurring Competitor Dissatisfaction",
        "gap": "Multiple users report recurring friction and broken expectations with current store incumbents.",
        "mvp": "Deliver a streamlined, reliable alternative focused on the highest-frequency user complaints.",
    },
}


@dataclass
class _PainItem:
    """Internal normalized representation of a review or community post."""

    kind: str  # "review" or "post"
    source: str
    author: str
    rating_or_score: str
    quote: str
    url: str
    pain_score: float
    tags: list[str]
    primary_tag: str
    is_unsolved: bool
    is_low_rating: bool
    has_wtp: bool
    tokens: list[str]
    bigrams: list[str]
    target_hint: str = ""
    topic_key: str = "_general"
    extra_keywords: set[str] = field(default_factory=set)


def _clamp(value: float, low: float = 0.0, high: float = 100.0) -> float:
    return round(max(low, min(high, value)), 2)


def _clean_snippet(title: str, body: str, max_len: int = 220) -> str:
    title_clean = re.sub(r"\s+", " ", (title or "").strip())
    body_clean = re.sub(r"\s+", " ", (body or "").strip())
    if title_clean and body_clean:
        if body_clean.lower().startswith(title_clean.lower()):
            combined = body_clean
        else:
            combined = f"{title_clean} — {body_clean}"
    else:
        combined = title_clean or body_clean
    if len(combined) <= max_len:
        return combined
    return combined[: max_len - 1].rstrip() + "…"


URL_STRIP_RE = re.compile(r"https?://\S+|www\.\S+", re.IGNORECASE)


def _extract_tokens_and_bigrams(
    text: str, seed_tokens: set[str]
) -> tuple[list[str], list[str]]:
    cleaned_text = URL_STRIP_RE.sub(" ", text)
    raw_words = re.findall(r"[a-z0-9]{3,}", cleaned_text.lower())
    filtered = [
        w
        for w in raw_words
        if w not in STOPWORDS and w not in seed_tokens and not w.isdigit()
    ]
    bigrams = [f"{filtered[i]} {filtered[i + 1]}" for i in range(len(filtered) - 1)]
    return filtered, bigrams


def _pick_primary_tag(tags: list[str], is_unsolved: bool) -> str:
    tag_set = set(tags)
    for candidate in PRIMARY_TAG_PRIORITY:
        if candidate in tag_set:
            return candidate
    if is_unsolved:
        return "unsolved_request"
    return "general_pain"


def _build_pain_items(
    seed_query: str,
    apps: list[AppRecord],
    reviews: list[AppReview],
    posts: list[CommunityPost],
) -> list[_PainItem]:
    seed_tokens = set(re.findall(r"[a-z0-9]{2,}", seed_query.lower()))
    app_lookup: dict[tuple[str, str], AppRecord] = {
        (app.platform, app.store_id): app for app in apps
    }

    items: list[_PainItem] = []

    # Filter high-pain reviews; fallback to all reviews if few qualify.
    high_pain_reviews = [
        r for r in reviews if r.rating <= 3 or r.pain_score >= 20.0 or r.pain_tags
    ]
    selected_reviews = high_pain_reviews if high_pain_reviews else list(reviews)

    for r in selected_reviews:
        pain_score = r.pain_score
        tags = list(r.pain_tags)
        is_unsolved = "unsolved_request" in tags
        if pain_score <= 0 and not tags:
            pain_score, tags, is_unsolved = score_pain_text(
                r.title, r.body, rating=r.rating
            )
        text = f"{r.title} {r.body}".strip()
        tokens, bigrams = _extract_tokens_and_bigrams(text, seed_tokens)
        app = app_lookup.get((r.platform, r.app_store_id))
        app_label = r.app_name or (app.name if app else r.app_store_id)
        items.append(
            _PainItem(
                kind="review",
                source=f"{r.platform}:{app_label}",
                author=r.author or "Store Reviewer",
                rating_or_score=f"{r.rating}★ (pain {pain_score:.0f})",
                quote=_clean_snippet(r.title, r.body),
                url=app.url if app else "",
                pain_score=max(pain_score, 35.0 if r.rating == 1 else (25.0 if r.rating == 2 else 15.0)),
                tags=tags,
                primary_tag=_pick_primary_tag(tags, is_unsolved),
                is_unsolved=is_unsolved,
                is_low_rating=r.rating <= 3,
                has_wtp=("willingness_to_pay" in tags) or bool(WTP_PHRASE_RE.search(text)),
                tokens=tokens,
                bigrams=bigrams,
                target_hint=app.category if app and app.category else f"{seed_query} mobile users",
                extra_keywords=set(tokens[:8]),
            )
        )

    high_pain_posts = [
        p
        for p in posts
        if p.is_unsolved_request or p.pain_score >= 15.0 or bool(p.pain_tags)
    ]
    selected_posts = high_pain_posts if high_pain_posts else list(posts)

    for p in selected_posts:
        pain_score = p.pain_score
        tags = list(p.pain_tags)
        is_unsolved = p.is_unsolved_request
        if pain_score <= 0 and not tags:
            pain_score, tags, is_unsolved = score_pain_text(
                p.title, p.body, engagement=p.score + p.num_comments
            )
        text = f"{p.title} {p.body}".strip()
        tokens, bigrams = _extract_tokens_and_bigrams(text, seed_tokens)
        items.append(
            _PainItem(
                kind="post",
                source=f"{p.source}:{p.community}",
                author=p.author or "community_user",
                rating_or_score=f"score {p.score}, {p.num_comments} comments",
                quote=_clean_snippet(p.title, p.body),
                url=p.url,
                pain_score=max(pain_score, 30.0 if is_unsolved else 15.0),
                tags=tags,
                primary_tag=_pick_primary_tag(tags, is_unsolved),
                is_unsolved=is_unsolved,
                is_low_rating=False,
                has_wtp=("willingness_to_pay" in tags) or bool(WTP_PHRASE_RE.search(text)),
                tokens=tokens,
                bigrams=bigrams,
                target_hint=f"{p.community} community users" if p.community else f"{seed_query} seekers",
                extra_keywords=set(tokens[:8]),
            )
        )

    return items


def _assign_topic_keys(items: list[_PainItem]) -> None:
    """Assign recurring topic keyword/bigram keys to items for fine-grained grouping."""
    bigram_df: Counter[str] = Counter()
    token_df: Counter[str] = Counter()
    for item in items:
        bigram_df.update(set(item.bigrams))
        token_df.update(set(item.tokens))

    for item in items:
        best_bigram = max(
            set(item.bigrams),
            key=lambda bg: bigram_df[bg],
            default="",
        )
        if best_bigram and bigram_df[best_bigram] >= 2:
            item.topic_key = best_bigram
            continue
        best_token = max(
            set(item.tokens),
            key=lambda tok: token_df[tok],
            default="",
        )
        if best_token and token_df[best_token] >= 2:
            item.topic_key = best_token
        else:
            item.topic_key = "_general"


def _jaccard(a: set[str], b: set[str]) -> float:
    if not a or not b:
        return 0.0
    union = a | b
    return len(a & b) / len(union) if union else 0.0


def _merge_buckets(
    buckets: dict[tuple[str, str], list[_PainItem]],
    max_clusters: int,
) -> list[list[_PainItem]]:
    """Merge small or topically similar buckets while keeping distinct pain themes."""
    grouped_by_tag: dict[str, list[list[_PainItem]]] = defaultdict(list)
    for (tag, _topic), group in buckets.items():
        grouped_by_tag[tag].append(group)

    merged: list[list[_PainItem]] = []
    for tag, tag_groups in grouped_by_tag.items():
        # Sort largest first so small buckets absorb into strongest related buckets.
        tag_groups.sort(key=lambda g: len(g), reverse=True)
        tag_merged: list[list[_PainItem]] = []
        for group in tag_groups:
            group_tokens = set().union(*(item.extra_keywords for item in group))
            absorbed = False
            for existing in tag_merged:
                existing_tokens = set().union(*(item.extra_keywords for item in existing))
                # Merge if either bucket is a singleton or topic overlap is meaningful.
                if (
                    len(group) == 1
                    or _jaccard(group_tokens, existing_tokens) >= 0.22
                    or group[0].topic_key == "_general"
                ):
                    if len(tag_merged) >= 2 or len(group) == 1 or _jaccard(group_tokens, existing_tokens) >= 0.22:
                        existing.extend(group)
                        absorbed = True
                        break
            if not absorbed:
                tag_merged.append(list(group))
        merged.extend(tag_merged)

    # If a single large bucket exists and we have room, try splitting by top subtopic.
    if len(merged) == 1 and len(merged[0]) >= 5 and max_clusters >= 2:
        sole = merged[0]
        sub_counter: Counter[str] = Counter()
        for item in sole:
            sub_counter.update(set(item.tokens))
        top_terms = [tok for tok, cnt in sub_counter.most_common(6) if cnt >= 2]
        if len(top_terms) >= 2:
            split_groups: dict[str, list[_PainItem]] = defaultdict(list)
            for item in sole:
                chosen = next((t for t in top_terms if t in item.tokens), "other")
                split_groups[chosen].append(item)
            viable = [g for g in split_groups.values() if len(g) >= 2]
            if len(viable) >= 2:
                remainder = [item for k, g in split_groups.items() if len(g) < 2 for item in g]
                if remainder:
                    viable[0].extend(remainder)
                merged = viable

    # If still exceeding max_clusters, merge smallest clusters into same-tag or top clusters.
    while len(merged) > max_clusters:
        merged.sort(
            key=lambda g: (
                len(g),
                sum(i.pain_score for i in g) / max(1, len(g)),
            ),
            reverse=True,
        )
        smallest = merged.pop()
        smallest_tag = smallest[0].primary_tag
        target = next(
            (g for g in reversed(merged) if g[0].primary_tag == smallest_tag),
            merged[-1],
        )
        target.extend(smallest)

    return merged


def _build_cluster_from_items(
    seed_query: str,
    group: list[_PainItem],
    apps: list[AppRecord],
    keywords: list[KeywordOpportunity],
) -> PainCluster:
    tag_counts: Counter[str] = Counter()
    topic_counts: Counter[str] = Counter()
    for item in group:
        tag_counts[item.primary_tag] += 1
        topic_counts.update(set(item.tokens[:6]))
        if item.topic_key != "_general":
            topic_counts[item.topic_key] += 2

    primary_tag = tag_counts.most_common(1)[0][0]
    meta = TAG_METADATA.get(primary_tag, TAG_METADATA["general_pain"])
    raw_topics = [
        tok for tok, _ in topic_counts.most_common(12) if tok not in {"_general"}
    ]
    top_topics: list[str] = []
    covered_words: set[str] = set()
    for tok in raw_topics:
        if " " in tok:
            top_topics.append(tok)
            covered_words.update(tok.split())
        elif tok not in covered_words:
            top_topics.append(tok)
        if len(top_topics) >= 4:
            break
    topic_phrase = ", ".join(top_topics[:3])

    mention_count = len(group)
    avg_pain = sum(i.pain_score for i in group) / max(1, mention_count)
    unsolved_ratio = sum(1 for i in group if i.is_unsolved) / max(1, mention_count)
    low_rating_ratio = sum(1 for i in group if i.is_low_rating) / max(1, mention_count)
    wtp_ratio = sum(1 for i in group if i.has_wtp) / max(1, mention_count)

    severity_score = _clamp(
        avg_pain * 0.72
        + math.log1p(mention_count) * 9.5
        + low_rating_ratio * 10.0
        + unsolved_ratio * 12.0
    )

    # Market willingness to pay: store monetization + item WTP/pricing phrases.
    monetized_apps = sum(1 for a in apps if a.has_iap or a.price > 0)
    app_monetize_ratio = monetized_apps / len(apps) if apps else 0.0
    kw_monetize_bonus = (
        min(15.0, sum(k.monetized_app_count for k in keywords[:5]) * 1.5)
        if keywords
        else 0.0
    )
    pricing_tag_bonus = 16.0 if primary_tag in ("pricing", "ads_paywall", "willingness_to_pay") else 4.0
    willingness_to_pay_score = _clamp(
        14.0
        + app_monetize_ratio * 32.0
        + kw_monetize_bonus
        + wtp_ratio * 36.0
        + pricing_tag_bonus
    )

    avg_app_weakness = (
        sum(a.weakness_score for a in apps[:10]) / min(len(apps), 10)
        if apps
        else 30.0
    )
    avg_kw_opp = (
        sum(k.opportunity_score for k in keywords[:5]) / min(len(keywords), 5)
        if keywords
        else 35.0
    )
    market_gap_signal = 0.5 * avg_app_weakness + 0.5 * avg_kw_opp + unsolved_ratio * 25.0
    opportunity_score = _clamp(
        severity_score * 0.45
        + willingness_to_pay_score * 0.35
        + min(100.0, market_gap_signal) * 0.20
    )

    if top_topics:
        focus = " / ".join(t.title() for t in top_topics[:2])
        title = f"{seed_query.strip().title()}: {meta['label']} ({focus})"
    else:
        title = f"{seed_query.strip().title()}: {meta['label']}"

    sources_seen = list(dict.fromkeys(i.source for i in group))[:3]
    review_count = sum(1 for i in group if i.kind == "review")
    post_count = sum(1 for i in group if i.kind == "post")
    source_desc = f"{review_count} store reviews and {post_count} community posts"
    topic_clause = f" centering on {topic_phrase}" if topic_phrase else ""
    problem_summary = (
        f"Across {source_desc} ({', '.join(sources_seen)}), users consistently report "
        f"{primary_tag.replace('_', ' ')} issues{topic_clause} when searching for {seed_query}."
    )

    unsolved_gap = meta["gap"]
    if topic_phrase:
        unsolved_gap = f"{unsolved_gap} Key recurring terms: {topic_phrase}."

    audience_hints = [i.target_hint for i in group if i.target_hint]
    if audience_hints:
        top_audience = Counter(audience_hints).most_common(1)[0][0]
        target_audience = f"Users seeking better {seed_query} tools ({top_audience})"
    else:
        target_audience = f"Frustrated {seed_query} users seeking a focused alternative"

    suggested_mvp = meta["mvp"]
    if top_topics:
        suggested_mvp = f"{suggested_mvp} Prioritize workflows around: {topic_phrase}."

    # Up to 5 real evidence records ordered by highest pain score.
    sorted_items = sorted(group, key=lambda i: i.pain_score, reverse=True)
    evidence: list[dict[str, str]] = []
    seen_quotes: set[str] = set()
    for item in sorted_items:
        if item.quote in seen_quotes:
            continue
        seen_quotes.add(item.quote)
        evidence.append(
            {
                "source": str(item.source),
                "author": str(item.author),
                "rating_or_score": str(item.rating_or_score),
                "quote": str(item.quote),
                "url": str(item.url),
            }
        )
        if len(evidence) >= 5:
            break

    return PainCluster(
        title=title[:140],
        problem_summary=problem_summary,
        unsolved_gap=unsolved_gap,
        target_audience=target_audience,
        severity_score=severity_score,
        willingness_to_pay_score=willingness_to_pay_score,
        opportunity_score=opportunity_score,
        mention_count=mention_count,
        suggested_mvp=suggested_mvp,
        evidence=evidence,
        generated_by="heuristic",
    )


def _fallback_app_gap_clusters(
    seed_query: str,
    keywords: list[KeywordOpportunity],
    apps: list[AppRecord],
    max_clusters: int,
) -> list[PainCluster]:
    """Generate gap clusters from app weakness and keyword data when no reviews/posts exist."""
    if not apps and not keywords:
        return []

    weak_apps = sorted(apps, key=lambda a: a.weakness_score, reverse=True)[:5]
    monetized_count = sum(1 for a in apps if a.has_iap or a.price > 0)
    avg_weakness = (
        sum(a.weakness_score for a in weak_apps) / len(weak_apps) if weak_apps else 35.0
    )
    top_kw = sorted(keywords, key=lambda k: k.opportunity_score, reverse=True)[:3]
    kw_names = ", ".join(k.keyword for k in top_kw) or seed_query

    evidence = [
        {
            "source": f"{a.platform}:{a.name}",
            "author": a.developer or "Developer",
            "rating_or_score": f"{a.rating:.1f}★ ({a.rating_count} ratings)",
            "quote": _clean_snippet(
                a.name,
                f"Weakness {a.weakness_score:.0f}/100, updated {a.last_updated or 'unknown'}, "
                f"{'IAP/Paid' if (a.has_iap or a.price > 0) else 'Free'}",
            ),
            "url": a.url,
        }
        for a in weak_apps
    ]
    wtp = _clamp(20.0 + (monetized_count / max(1, len(apps))) * 55.0)
    sev = _clamp(avg_weakness * 0.85)
    opp = _clamp(sev * 0.5 + wtp * 0.35 + (top_kw[0].opportunity_score * 0.15 if top_kw else 10.0))

    cluster = PainCluster(
        title=f"{seed_query.strip().title()}: Store Gap & Vulnerable Incumbents",
        problem_summary=(
            f"Store scan for {seed_query} surfaced {len(apps)} competing apps across "
            f"keywords ({kw_names}) with average top weakness score {avg_weakness:.1f}/100."
        ),
        unsolved_gap=(
            "Incumbents show aging updates or sub-4.3 ratings despite clear monetization signals."
        ),
        target_audience=f"Users searching store keywords like {kw_names}",
        severity_score=sev,
        willingness_to_pay_score=wtp,
        opportunity_score=opp,
        mention_count=max(1, len(weak_apps)),
        suggested_mvp=(
            f"Build a modern, actively maintained {seed_query} app targeting '{kw_names}' "
            "with crisp UX and fair pricing."
        ),
        evidence=evidence[:5],
        generated_by="heuristic",
    )
    return [cluster][:max_clusters]


def heuristic_cluster_pain_points(
    seed_query: str,
    keywords: list[KeywordOpportunity],
    apps: list[AppRecord],
    reviews: list[AppReview],
    posts: list[CommunityPost],
    max_clusters: int = 8,
) -> list[PainCluster]:
    """Group reviews and community posts into PainClusters using zero-API heuristics."""
    if max_clusters <= 0:
        return []

    items = _build_pain_items(seed_query, apps, reviews, posts)
    if not items:
        return _fallback_app_gap_clusters(seed_query, keywords, apps, max_clusters)

    _assign_topic_keys(items)

    buckets: dict[tuple[str, str], list[_PainItem]] = defaultdict(list)
    for item in items:
        buckets[(item.primary_tag, item.topic_key)].append(item)

    merged_groups = _merge_buckets(buckets, max_clusters=max_clusters)
    clusters = [
        _build_cluster_from_items(seed_query, group, apps, keywords)
        for group in merged_groups
        if group
    ]
    clusters.sort(
        key=lambda c: (c.opportunity_score, c.severity_score, c.mention_count),
        reverse=True,
    )
    return clusters[:max_clusters]


def _resolve_llm_provider(settings: Settings, use_llm: bool) -> str:
    if not use_llm or settings.llm_provider == "none":
        return "heuristic"
    if settings.llm_provider == "auto":
        if settings.gemini_api_key:
            return "gemini"
        if settings.openai_api_key:
            return "openai"
        return "heuristic"
    if settings.llm_provider == "gemini":
        return "gemini" if settings.gemini_api_key else "heuristic"
    if settings.llm_provider == "openai":
        return "openai" if settings.openai_api_key else "heuristic"
    return "heuristic"


def _build_llm_prompt(
    seed_query: str,
    keywords: list[KeywordOpportunity],
    apps: list[AppRecord],
    reviews: list[AppReview],
    posts: list[CommunityPost],
) -> str:
    app_lookup = {(a.platform, a.store_id): a for a in apps}

    top_keywords = [
        {
            "keyword": k.keyword,
            "opportunity_score": k.opportunity_score,
            "ios_apps": k.ios_app_count,
            "android_apps": k.android_app_count,
            "avg_rating": k.avg_top_rating,
            "monetized": k.monetized_app_count,
        }
        for k in sorted(keywords, key=lambda x: x.opportunity_score, reverse=True)[:10]
    ]

    top_apps = [
        {
            "platform": a.platform,
            "name": a.name,
            "rating": a.rating,
            "rating_count": a.rating_count,
            "price": a.price,
            "has_iap": a.has_iap,
            "iap_summary": a.iap_summary[:120],
            "weakness_score": a.weakness_score,
            "url": a.url,
        }
        for a in sorted(apps, key=lambda x: x.weakness_score, reverse=True)[:12]
    ]

    top_reviews = []
    for r in sorted(reviews, key=lambda x: (x.pain_score, -x.rating), reverse=True)[:25]:
        app = app_lookup.get((r.platform, r.app_store_id))
        top_reviews.append(
            {
                "source": f"{r.platform}:{r.app_name or (app.name if app else r.app_store_id)}",
                "author": r.author or "Reviewer",
                "rating_or_score": f"{r.rating}★",
                "tags": r.pain_tags,
                "quote": _clean_snippet(r.title, r.body, max_len=240),
                "url": app.url if app else "",
            }
        )

    top_posts = [
        {
            "source": f"{p.source}:{p.community}",
            "author": p.author or "user",
            "rating_or_score": f"score {p.score}, {p.num_comments} comments",
            "unsolved": p.is_unsolved_request,
            "tags": p.pain_tags,
            "quote": _clean_snippet(p.title, p.body, max_len=240),
            "url": p.url,
        }
        for p in sorted(
            posts, key=lambda x: (x.is_unsolved_request, x.pain_score, x.score), reverse=True
        )[:25]
    ]

    context = {
        "seed_query": seed_query,
        "keywords": top_keywords,
        "apps": top_apps,
        "low_star_reviews": top_reviews,
        "community_posts": top_posts,
    }

    return (
        "You are a senior SaaS/mobile product strategist analyzing app store and community pain signals.\n"
        "Cluster the real user complaints and unsolved requests below into 3 to 8 distinct, actionable MVP opportunities.\n"
        "Return ONLY valid JSON: an object {\"clusters\": [...]} where each item has exact fields:\n"
        "- title (string)\n"
        "- problem_summary (string, concise 1-2 sentences)\n"
        "- unsolved_gap (string, concrete gap incumbents miss)\n"
        "- target_audience (string)\n"
        "- severity_score (number 0-100)\n"
        "- willingness_to_pay_score (number 0-100)\n"
        "- opportunity_score (number 0-100)\n"
        "- mention_count (integer >= 1)\n"
        "- suggested_mvp (string, concrete focused MVP feature set)\n"
        "- evidence (list of up to 5 objects copied/quoted from the provided reviews/posts, each with keys: "
        "source, author, rating_or_score, quote, url)\n\n"
        "Do NOT invent evidence URLs or quotes not grounded in the input.\n\n"
        f"INPUT DATA:\n{json.dumps(context, ensure_ascii=False)}"
    )


def _parse_llm_clusters(raw_text: str) -> list[PainCluster]:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)

    parsed = json.loads(cleaned)
    raw_clusters: Any = parsed
    if isinstance(parsed, dict):
        raw_clusters = parsed.get("clusters") or parsed.get("pain_clusters") or []
    if not isinstance(raw_clusters, list):
        return []

    clusters: list[PainCluster] = []
    for item in raw_clusters:
        if not isinstance(item, dict):
            continue
        title = str(item.get("title") or "").strip()
        problem_summary = str(item.get("problem_summary") or "").strip()
        unsolved_gap = str(item.get("unsolved_gap") or "").strip()
        if not title or not problem_summary or not unsolved_gap:
            continue

        raw_evidence = item.get("evidence") or []
        evidence: list[dict[str, str]] = []
        if isinstance(raw_evidence, list):
            for ev in raw_evidence[:5]:
                if isinstance(ev, dict):
                    evidence.append(
                        {
                            "source": str(ev.get("source") or ""),
                            "author": str(ev.get("author") or ""),
                            "rating_or_score": str(ev.get("rating_or_score") or ""),
                            "quote": str(ev.get("quote") or ""),
                            "url": str(ev.get("url") or ""),
                        }
                    )

        clusters.append(
            PainCluster(
                title=title[:160],
                problem_summary=problem_summary,
                unsolved_gap=unsolved_gap,
                target_audience=str(item.get("target_audience") or ""),
                severity_score=_clamp(float(item.get("severity_score") or 50.0)),
                willingness_to_pay_score=_clamp(
                    float(item.get("willingness_to_pay_score") or 50.0)
                ),
                opportunity_score=_clamp(float(item.get("opportunity_score") or 50.0)),
                mention_count=max(1, int(item.get("mention_count") or len(evidence) or 1)),
                suggested_mvp=str(item.get("suggested_mvp") or ""),
                evidence=evidence,
                generated_by="llm",
            )
        )

    clusters.sort(
        key=lambda c: (c.opportunity_score, c.severity_score, c.mention_count),
        reverse=True,
    )
    return clusters[:8]


async def _call_gemini(prompt: str, settings: Settings) -> str:
    def _sync_call() -> str:
        from google import genai
        from google.genai import types

        client = genai.Client(api_key=settings.gemini_api_key)
        response = client.models.generate_content(
            model=settings.gemini_model,
            contents=prompt,
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                temperature=0.3,
            ),
        )
        return response.text or ""

    return await asyncio.to_thread(_sync_call)


async def _call_openai(prompt: str, settings: Settings) -> str:
    from openai import AsyncOpenAI

    kwargs: dict[str, Any] = {"api_key": settings.openai_api_key}
    if settings.openai_base_url:
        kwargs["base_url"] = settings.openai_base_url

    async with AsyncOpenAI(**kwargs) as client:
        response = await client.chat.completions.create(
            model=settings.openai_model,
            messages=[
                {
                    "role": "system",
                    "content": "You output strict JSON matching the requested schema.",
                },
                {"role": "user", "content": prompt},
            ],
            response_format={"type": "json_object"},
            temperature=0.3,
        )
        return response.choices[0].message.content or ""


async def analyze_pain_points(
    seed_query: str,
    keywords: list[KeywordOpportunity],
    apps: list[AppRecord],
    reviews: list[AppReview],
    posts: list[CommunityPost],
    settings: Settings,
    use_llm: bool = True,
) -> list[PainCluster]:
    """Synthesize pain clusters via Gemini/OpenAI when enabled, falling back to heuristics."""
    provider = _resolve_llm_provider(settings, use_llm)
    if provider == "heuristic":
        return heuristic_cluster_pain_points(
            seed_query=seed_query,
            keywords=keywords,
            apps=apps,
            reviews=reviews,
            posts=posts,
        )

    if not reviews and not posts and not apps and not keywords:
        return []

    prompt = _build_llm_prompt(seed_query, keywords, apps, reviews, posts)
    try:
        if provider == "gemini":
            raw_text = await _call_gemini(prompt, settings)
        else:
            raw_text = await _call_openai(prompt, settings)

        clusters = _parse_llm_clusters(raw_text)
        if clusters:
            return clusters
        logger.warning("LLM provider %s returned empty clusters; falling back to heuristic.", provider)
    except Exception as exc:
        logger.warning("LLM pain analysis via %s failed (%s); falling back to heuristic.", provider, exc)

    return heuristic_cluster_pain_points(
        seed_query=seed_query,
        keywords=keywords,
        apps=apps,
        reviews=reviews,
        posts=posts,
    )


__all__ = ["heuristic_cluster_pain_points", "analyze_pain_points"]
