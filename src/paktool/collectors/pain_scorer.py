"""Heuristic pain-point and unsolved-request scoring for community posts and store reviews."""

from __future__ import annotations

from datetime import datetime, timezone
import html
import math
import re
from typing import TYPE_CHECKING, Any

from bs4 import BeautifulSoup

if TYPE_CHECKING:
    from paktool.models import CommunityPost

# Ordered canonical pain tags supported across the analyzer and UI.
CANONICAL_PAIN_TAGS: tuple[str, ...] = (
    "unsolved_request",
    "willingness_to_pay",
    "pricing",
    "ads_paywall",
    "missing_feature",
    "bug_crash",
    "ux_friction",
    "privacy_offline",
    "sync_export",
)

UNSOLVED_REQUEST_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\bis there an? app\b"),
    re.compile(r"\bis there any app\b"),
    re.compile(r"\bis there a good app\b"),
    re.compile(r"\bis there (?:a|any) (?:tool|software|service|utility)\b"),
    re.compile(r"\bwish there was\b"),
    re.compile(r"\bi wish there were\b"),
    re.compile(r"\bwish there were\b"),
    re.compile(r"\bwish someone (?:would )?ma[dk]e\b"),
    re.compile(r"\blooking for (?:an?|the|any|some|good) app\b"),
    re.compile(r"\blooking for (?:a|an) (?:tool|alternative|software)\b"),
    re.compile(r"\bsearching for an? app\b"),
    re.compile(r"\bdoes anyone know (?:of )?an? app\b"),
    re.compile(r"\banyone know (?:of )?an? app\b"),
    re.compile(r"\bwhy is there (?:still )?no\b"),
    re.compile(r"\bwhy isn't there\b"),
    re.compile(r"\bno good app\b"),
    re.compile(r"\b(?:can't|cannot|cant|haven't|havent) find (?:a|an|any)(?: good)? app\b"),
    re.compile(r"\bneed an? app (?:that|for|to|which)\b"),
    re.compile(r"\bapp recommendations?\b"),
    re.compile(r"\brecommend (?:me )?an? app\b"),
    re.compile(r"\balternatives? to\b"),
    re.compile(r"\bswitched from\b"),
    re.compile(r"\bswitching from\b"),
    re.compile(r"\bstopped using\b"),
    re.compile(r"\btired of\b"),
    re.compile(r"\bsick of\b"),
    re.compile(r"\bfed up with\b"),
    re.compile(r"cần tìm app"),
    re.compile(r"có app nào"),
    re.compile(r"ứng dụng nào"),
)

WTP_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\bwould pay\b"),
    re.compile(r"\bi'?d pay\b"),
    re.compile(r"\bwilling to pay\b"),
    re.compile(r"\bhappy to pay\b"),
    re.compile(r"\bgladly pay\b"),
    re.compile(r"\bpay for (?:an? app|this|something|a tool|good software)\b"),
    re.compile(r"\bworth paying\b"),
    re.compile(r"\bone[- ]time (?:purchase|payment|fee)\b"),
    re.compile(r"\blifetime (?:license|deal|purchase)\b"),
    re.compile(r"\bsẵn sàng trả tiền\b"),
    re.compile(r"\btrả phí\b"),
)

SUBSCRIPTION_PATTERN = re.compile(r"\bsubscriptions?\b")

TAG_PATTERNS: dict[str, tuple[re.Pattern[str], ...]] = {
    "pricing": (
        re.compile(r"\bsubscriptions?\b"),
        re.compile(r"\bexpensive\b"),
        re.compile(r"\boverpriced\b"),
        re.compile(r"\btoo much money\b"),
        re.compile(r"\bpricing\b"),
        re.compile(r"\bmonthly fee\b"),
        re.compile(r"\byearly fee\b"),
        re.compile(r"\bannual fee\b"),
        re.compile(r"\bper month\b"),
        re.compile(r"\bper year\b"),
        re.compile(r"\bwithout subscription\b"),
        re.compile(r"\bno subscription\b"),
        re.compile(r"\bcheaper\b"),
        re.compile(r"\brip ?off\b"),
        re.compile(r"\brefund\b"),
        re.compile(r"\bgreedy\b"),
        re.compile(r"\bđắt\b"),
    ),
    "ads_paywall": (
        re.compile(r"\bads\b"),
        re.compile(r"\bad[- ]heavy\b"),
        re.compile(r"\btoo many ads\b"),
        re.compile(r"\bunskippable\b"),
        re.compile(r"\bpop-?ups?\b"),
        re.compile(r"\bpay ?wall(?:ed|s)?\b"),
        re.compile(r"\blocked behind\b"),
        re.compile(r"\bpro only\b"),
        re.compile(r"\bpremium only\b"),
        re.compile(r"\bupgrade to pro\b"),
        re.compile(r"\bfreemium\b"),
        re.compile(r"\bfree version is useless\b"),
        re.compile(r"\btrial expired\b"),
        re.compile(r"quảng cáo"),
    ),
    "missing_feature": (
        re.compile(r"\bmissing\b"),
        re.compile(r"\b(?:doesn't|does not|don't|do not) support\b"),
        re.compile(r"\b(?:doesn't|does not) have\b"),
        re.compile(r"\bno (?:option|way) to\b"),
        re.compile(r"\bwish it (?:had|could|would)\b"),
        re.compile(r"\bfeature request\b"),
        re.compile(r"\b(?:can't|cannot|cant) even\b"),
        re.compile(r"\black(?:s|ing)?\b"),
        re.compile(r"\bunsupported\b"),
        re.compile(r"\bunable to\b"),
        re.compile(r"thiếu tính năng"),
        re.compile(r"không hỗ trợ"),
    ),
    "bug_crash": (
        re.compile(r"\bbugs?\b"),
        re.compile(r"\bcrash(?:es|ing|ed)?\b"),
        re.compile(r"\bfreez(?:e|es|ing)\b"),
        re.compile(r"\bfroze\b"),
        re.compile(r"\bbroken\b"),
        re.compile(r"\b(?:doesn't|does not|not) work(?:ing)?\b"),
        re.compile(r"\bwon't (?:open|load|start|save|sync)\b"),
        re.compile(r"\berrors?\b"),
        re.compile(r"\bglitch(?:es|y)?\b"),
        re.compile(r"\blagg?(?:y|ing|s)?\b"),
        re.compile(r"\bbattery drain\b"),
        re.compile(r"\bdata loss\b"),
        re.compile(r"\blost (?:all )?my\b"),
        re.compile(r"\bcorrupted\b"),
        re.compile(r"văng app"),
    ),
    "ux_friction": (
        re.compile(r"\bconfusing\b"),
        re.compile(r"\bclunky\b"),
        re.compile(r"\bcomplicated\b"),
        re.compile(r"\bbloat(?:ed|ware)?\b"),
        re.compile(r"\bunintuitive\b"),
        re.compile(r"\b(?:hard|difficult) to use\b"),
        re.compile(r"\b(?:bad|ugly|terrible|horrible) (?:ui|ux|interface)\b"),
        re.compile(r"\bfrustrat(?:ing|ed|ion)\b"),
        re.compile(r"\bannoying\b"),
        re.compile(r"\bcluttered\b"),
        re.compile(r"\btoo many steps\b"),
        re.compile(r"\bcumbersome\b"),
        re.compile(r"\boverkill\b"),
        re.compile(r"\btoo complex\b"),
        re.compile(r"khó dùng"),
    ),
    "privacy_offline": (
        re.compile(r"\bprivacy\b"),
        re.compile(r"\bprivate\b"),
        re.compile(r"\boffline\b"),
        re.compile(r"\b(?:no|without) internet\b"),
        re.compile(r"\blocal[- ]only\b"),
        re.compile(r"\bon[- ]device\b"),
        re.compile(r"\bself[- ]hosted\b"),
        re.compile(r"\b(?:no|without) (?:an )?account\b"),
        re.compile(r"\b(?:requires|forced) (?:a )?login\b"),
        re.compile(r"\btracking\b"),
        re.compile(r"\btelemetry\b"),
        re.compile(r"\bsell my data\b"),
        re.compile(r"\bencrypt(?:ed|ion)\b"),
        re.compile(r"bảo mật"),
        re.compile(r"ngoại tuyến"),
    ),
    "sync_export": (
        re.compile(r"\bsync(?:ing|hronization)?\b"),
        re.compile(r"\bexport(?:ing)?\b"),
        re.compile(r"\bimport(?:ing)?\b"),
        re.compile(r"\bback ?up\b"),
        re.compile(r"\brestore\b"),
        re.compile(r"\b(?:csv|json|pdf|markdown)\b"),
        re.compile(r"\bicloud\b"),
        re.compile(r"\bgoogle drive\b"),
        re.compile(r"\bcross[- ]platform\b"),
        re.compile(r"\bweb app\b"),
        re.compile(r"\bdesktop app\b"),
        re.compile(r"\bvendor lock\b"),
        re.compile(r"\block-?in\b"),
    ),
}

GENERAL_PAIN_WORDS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\bhate\b"),
    re.compile(r"\bterrible\b"),
    re.compile(r"\bawful\b"),
    re.compile(r"\buseless\b"),
    re.compile(r"\bpain(?:ful)?\b"),
    re.compile(r"\bnightmare\b"),
    re.compile(r"\bwaste of\b"),
    re.compile(r"\bdisappointed\b"),
    re.compile(r"\bworst\b"),
    re.compile(r"\bhorrible\b"),
    re.compile(r"\bstruggl(?:e|ing)\b"),
    re.compile(r"\bheadache\b"),
    re.compile(r"\bannoyed\b"),
    re.compile(r"\bproblems?\b"),
    re.compile(r"\bissues?\b"),
    re.compile(r"\bsucks?\b"),
    re.compile(r"\bgarbage\b"),
    re.compile(r"\btrash\b"),
)

NEGATIVE_RATING_BOOST: dict[int, float] = {
    1: 35.0,
    2: 25.0,
    3: 15.0,
}


def score_pain_text(
    title: str,
    body: str,
    rating: int | None = None,
    engagement: int = 0,
) -> tuple[float, list[str], bool]:
    """Score text for user pain signals, canonical pain tags, and unsolved-request intent.

    Returns ``(pain_score_0_to_100, pain_tags, is_unsolved_request)``.
    """
    combined = f"{title or ''}\n{body or ''}".strip()
    if not combined and rating is None and engagement <= 0:
        return 0.0, [], False

    normalized = re.sub(r"\s+", " ", combined.lower()).strip()

    unsolved_hits = sum(1 for pat in UNSOLVED_REQUEST_PATTERNS if pat.search(normalized))
    is_unsolved_request = unsolved_hits > 0

    wtp_hits = sum(1 for pat in WTP_PATTERNS if pat.search(normalized))
    has_subscription = bool(SUBSCRIPTION_PATTERN.search(normalized))

    tags: list[str] = []
    if is_unsolved_request:
        tags.append("unsolved_request")
    if wtp_hits > 0:
        tags.append("willingness_to_pay")

    tag_hit_count = 0
    for tag, patterns in TAG_PATTERNS.items():
        hits = sum(1 for pat in patterns if pat.search(normalized))
        if hits > 0:
            tags.append(tag)
            tag_hit_count += hits

    general_hits = sum(1 for pat in GENERAL_PAIN_WORDS if pat.search(normalized))
    total_pain_hits = tag_hit_count + general_hits + wtp_hits

    word_count = max(1, len(re.findall(r"\w+", normalized)))
    density = total_pain_hits / word_count

    raw_score = 0.0
    if is_unsolved_request:
        raw_score += 22.0 + min(8.0, max(0, unsolved_hits - 1) * 4.0)

    if wtp_hits > 0:
        raw_score += 18.0 + min(6.0, max(0, wtp_hits - 1) * 3.0)
    elif has_subscription:
        raw_score += 6.0

    # Keyword density and breadth across pain categories.
    raw_score += min(32.0, total_pain_hits * 5.0)
    non_unsolved_tags = [t for t in tags if t != "unsolved_request"]
    if len(non_unsolved_tags) > 1:
        raw_score += min(12.0, (len(non_unsolved_tags) - 1) * 4.0)
    if total_pain_hits > 0:
        raw_score += min(8.0, density * 35.0)

    # Low app-store rating signal.
    if rating is not None:
        raw_score += NEGATIVE_RATING_BOOST.get(rating, 0.0)

    # Log-scaled engagement boost; subdued when no pain signal is present.
    safe_engagement = max(0, int(engagement))
    if safe_engagement > 0:
        eng_boost = math.log1p(safe_engagement) * 2.5
        cap = 12.0 if (is_unsolved_request or tags or (rating is not None and rating <= 3) or total_pain_hits > 0) else 4.0
        raw_score += min(cap, eng_boost)

    pain_score = round(min(100.0, max(0.0, raw_score)), 2)
    return pain_score, tags, is_unsolved_request


def safe_int(value: Any, default: int = 0) -> int:
    """Safely coerce an arbitrary JSON scalar to int."""
    if value is None or isinstance(value, bool):
        return default
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


def clean_html_text(raw_html: str | None) -> str:
    """Strip HTML tags, decode entities, and collapse whitespace cleanly."""
    if not raw_html:
        return ""
    try:
        soup = BeautifulSoup(raw_html, "html.parser")
        for tag in soup.find_all(["br", "p", "li", "div", "blockquote", "pre", "tr"]):
            tag.append(" ")
        text = html.unescape(soup.get_text())
    except Exception:
        text = html.unescape(re.sub(r"<[^>]+>", " ", raw_html))
    return re.sub(r"\s+", " ", text).strip()


def epoch_to_iso(value: Any) -> str | None:
    """Convert a Unix epoch timestamp (int/float/numeric str) to UTC ISO-8601."""
    if value is None or value == "":
        return None
    if isinstance(value, str):
        stripped = value.strip()
        try:
            ts = float(stripped)
        except ValueError:
            return stripped
    elif isinstance(value, (int, float)):
        ts = float(value)
    else:
        return None
    try:
        return datetime.fromtimestamp(ts, tz=timezone.utc).isoformat()
    except (OverflowError, OSError, ValueError):
        return None


def finalize_community_posts(
    posts: list[CommunityPost],
    limit: int,
) -> list[CommunityPost]:
    """Deduplicate by external_id (keeping strongest pain signal), sort, and slice."""
    if limit <= 0 or not posts:
        return []

    deduped: dict[str, CommunityPost] = {}
    for post in posts:
        if not post.external_id:
            continue
        existing = deduped.get(post.external_id)
        if existing is None:
            deduped[post.external_id] = post
            continue
        new_key = (post.is_unsolved_request, post.pain_score, post.score)
        old_key = (existing.is_unsolved_request, existing.pain_score, existing.score)
        if new_key > old_key:
            deduped[post.external_id] = post

    ranked = sorted(
        deduped.values(),
        key=lambda item: (item.is_unsolved_request, item.pain_score, item.score),
        reverse=True,
    )
    return ranked[:limit]

