"""App Store, Google Play, and ASO keyword collectors for PakTool."""

from __future__ import annotations

from paktool.collectors.android_store import fetch_android_reviews, search_android_apps
from paktool.collectors.ios_store import (
    APPLE_STOREFRONTS,
    IOS_GENRE_IDS,
    fetch_apple_hints,
    fetch_ios_app_enrichment,
    fetch_ios_top_charts,
    search_ios_apps,
)
from paktool.collectors.keywords import (
    PAIN_QUERY_TEMPLATES,
    expand_keywords,
    fetch_google_suggest,
    score_app_weakness,
    score_keyword_opportunity,
)

__all__ = [
    "APPLE_STOREFRONTS",
    "IOS_GENRE_IDS",
    "PAIN_QUERY_TEMPLATES",
    "expand_keywords",
    "fetch_android_reviews",
    "fetch_apple_hints",
    "fetch_google_suggest",
    "fetch_ios_app_enrichment",
    "fetch_ios_top_charts",
    "score_app_weakness",
    "score_keyword_opportunity",
    "search_android_apps",
    "search_ios_apps",
]
