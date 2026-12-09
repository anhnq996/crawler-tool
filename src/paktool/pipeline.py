"""Async orchestration pipelines for niche research and store chart scans."""

from __future__ import annotations

import asyncio
import logging
from typing import Literal

from paktool.analyzer import analyze_pain_points
from paktool.collectors.android_store import fetch_android_reviews, search_android_apps
from paktool.collectors.hackernews import search_hn_pain_posts
from paktool.collectors.ios_store import (
    fetch_ios_app_enrichment,
    fetch_ios_top_charts,
    search_ios_apps,
)
from paktool.collectors.keywords import (
    expand_keywords,
    score_app_weakness,
    score_keyword_opportunity,
)
from paktool.collectors.pain_scorer import score_pain_text
from paktool.collectors.reddit import search_reddit_pain_posts
from paktool.collectors.stackexchange import search_stackexchange_pain_posts
from paktool.config import Settings, get_settings
from paktool.db import Database
from paktool.http_client import AsyncRateLimitedClient
from paktool.models import (
    AppRecord,
    AppReview,
    CommunityPost,
    CommunitySource,
    KeywordOpportunity,
    Platform,
    ResearchRun,
)

logger = logging.getLogger(__name__)


def _merge_app_record(existing: AppRecord, candidate: AppRecord) -> AppRecord:
    """Keep the richer AppRecord when deduplicating across keyword queries."""
    better = existing
    other = candidate
    if (candidate.rating_count, len(candidate.description)) > (
        existing.rating_count,
        len(existing.description),
    ):
        better = candidate
        other = existing

    if not better.description and other.description:
        better.description = other.description
    if not better.last_updated and other.last_updated:
        better.last_updated = other.last_updated
    if not better.iap_summary and other.iap_summary:
        better.iap_summary = other.iap_summary
    if other.has_iap and not better.has_iap:
        better.has_iap = True
    if not better.matched_keyword and other.matched_keyword:
        better.matched_keyword = other.matched_keyword
    if better.weakness_score <= 0:
        better.weakness_score = score_app_weakness(better)
    return better


def _dedupe_apps(apps: list[AppRecord]) -> list[AppRecord]:
    by_key: dict[tuple[str, str], AppRecord] = {}
    for app in apps:
        key = (app.platform, app.store_id)
        if key in by_key:
            by_key[key] = _merge_app_record(by_key[key], app)
        else:
            if app.weakness_score <= 0:
                app.weakness_score = score_app_weakness(app)
            by_key[key] = app
    return list(by_key.values())


def _select_apps_for_reviews(
    apps: list[AppRecord],
    max_apps: int,
    *,
    prefer_weak_chart: bool = False,
) -> list[AppRecord]:
    """Select top monetized/vulnerable apps, balancing platforms when both are present."""
    if max_apps <= 0 or not apps:
        return []

    def _sort_key(app: AppRecord) -> tuple[int, int, int, float, int]:
        has_reviews = 1 if app.rating_count > 0 else 0
        weak_chart = 1 if (prefer_weak_chart and 0.0 < app.rating < 4.5) else 0
        monetized = 1 if (app.has_iap or app.price > 0.0) else 0
        return (
            has_reviews,
            weak_chart,
            monetized,
            app.weakness_score,
            min(app.rating_count, 50_000),
        )

    ios_ranked = sorted(
        [a for a in apps if a.platform == "ios"], key=_sort_key, reverse=True
    )
    android_ranked = sorted(
        [a for a in apps if a.platform == "android"], key=_sort_key, reverse=True
    )

    selected: list[AppRecord] = []
    seen: set[tuple[str, str]] = set()
    idx_ios = 0
    idx_and = 0
    while len(selected) < max_apps and (
        idx_ios < len(ios_ranked) or idx_and < len(android_ranked)
    ):
        if idx_ios < len(ios_ranked) and len(selected) < max_apps:
            cand = ios_ranked[idx_ios]
            idx_ios += 1
            key = (cand.platform, cand.store_id)
            if key not in seen:
                seen.add(key)
                selected.append(cand)
        if idx_and < len(android_ranked) and len(selected) < max_apps:
            cand = android_ranked[idx_and]
            idx_and += 1
            key = (cand.platform, cand.store_id)
            if key not in seen:
                seen.add(key)
                selected.append(cand)
    return selected


def _normalize_and_dedupe_reviews(reviews: list[AppReview]) -> list[AppReview]:
    by_key: dict[tuple[str, str, str], AppReview] = {}
    for rev in reviews:
        pain_score, pain_tags, _ = score_pain_text(
            rev.title, rev.body, rating=rev.rating
        )
        rev.pain_score = max(rev.pain_score, pain_score)
        rev.pain_tags = list(dict.fromkeys([*rev.pain_tags, *pain_tags]))
        key = (rev.platform, rev.app_store_id, rev.review_id)
        if key not in by_key:
            by_key[key] = rev
    return list(by_key.values())


def _normalize_and_dedupe_posts(posts: list[CommunityPost]) -> list[CommunityPost]:
    by_key: dict[tuple[str, str], CommunityPost] = {}
    for post in posts:
        if post.pain_score <= 0 and not post.pain_tags:
            pain_score, pain_tags, is_unsolved = score_pain_text(
                post.title,
                post.body,
                engagement=max(0, post.score) + max(0, post.num_comments),
            )
            post.pain_score = pain_score
            post.pain_tags = pain_tags
            post.is_unsolved_request = post.is_unsolved_request or is_unsolved
        key = (post.source, post.external_id)
        if key not in by_key or post.pain_score > by_key[key].pain_score:
            by_key[key] = post
    return list(by_key.values())


async def _enrich_apps_with_reviews(
    client: AsyncRateLimitedClient,
    apps_to_enrich: list[AppRecord],
    all_apps_by_key: dict[tuple[str, str], AppRecord],
    country: str,
) -> list[AppReview]:
    """Fetch iOS IAP + 1★–3★ reviews and Android 1★–3★ reviews concurrently."""
    if not apps_to_enrich:
        return []

    async def _fetch_one(app: AppRecord) -> tuple[AppRecord, list[str], list[AppReview]]:
        if app.platform == "ios":
            iap_items, reviews = await fetch_ios_app_enrichment(
                client,
                app.store_id,
                app_name=app.name,
                country=country,
                max_rating=3,
            )
            return app, iap_items, reviews
        reviews = await fetch_android_reviews(
            app.store_id,
            app_name=app.name,
            country=country,
            max_rating=3,
        )
        return app, [], reviews

    results = await asyncio.gather(
        *(_fetch_one(app) for app in apps_to_enrich),
        return_exceptions=True,
    )

    collected_reviews: list[AppReview] = []
    for res in results:
        if isinstance(res, Exception):
            logger.warning("App enrichment failed: %s", res)
            continue
        app, iap_items, reviews = res
        if iap_items:
            target_app = all_apps_by_key.get((app.platform, app.store_id), app)
            target_app.has_iap = True
            target_app.iap_summary = "; ".join(iap_items[:6])
            target_app.weakness_score = score_app_weakness(target_app)
        collected_reviews.extend(reviews)

    return _normalize_and_dedupe_reviews(collected_reviews)


async def run_research_pipeline(
    seed_query: str,
    db: Database,
    settings: Settings,
    country: str = "us",
    platforms: list[Platform] | None = None,
    sources: list[CommunitySource] | None = None,
    subreddits: list[str] | None = None,
    max_keywords: int = 8,
    max_apps_per_keyword: int = 6,
    max_apps_for_reviews: int = 5,
    use_llm: bool = True,
    existing_run_id: int | None = None,
) -> int:
    """Execute end-to-end niche research pipeline and persist results to SQLite."""
    active_platforms: list[Platform] = (
        list(platforms) if platforms is not None else ["ios", "android"]
    )
    active_sources: list[CommunitySource] = (
        list(sources)
        if sources is not None
        else ["reddit", "hackernews", "stackexchange"]
    )
    active_subreddits: list[str] = list(subreddits) if subreddits else []

    if existing_run_id is not None:
        run_id = existing_run_id
    else:
        run_id = db.create_run(
            ResearchRun(
                seed_query=seed_query,
                country=country,
                platforms=active_platforms,
                sources=active_sources,
                subreddits=active_subreddits,
                status="running",
                progress_message="Starting niche research...",
            )
        )

    try:
        db.update_run_status(
            run_id, "running", progress_message="Expanding ASO & pain keywords..."
        )

        async with AsyncRateLimitedClient(
            timeout=settings.http_timeout,
            max_concurrency=settings.http_max_concurrency,
        ) as client:
            # 2. Expand keywords
            expanded = await expand_keywords(
                client,
                seed_query,
                country=country,
                max_keywords=max(1, max_keywords),
            )
            if not expanded:
                expanded = [(seed_query, "seed")]
            expanded = expanded[: max(1, max_keywords)]

            # 3. Search iOS & Android apps across expanded keywords concurrently
            db.update_run_status(
                run_id,
                "running",
                progress_message=f"Searching app stores across {len(expanded)} keywords...",
            )

            async def _search_keyword(
                kw: str, source: str
            ) -> tuple[str, str, list[AppRecord], list[AppRecord]]:
                ios_coro = (
                    search_ios_apps(
                        client, kw, country=country, limit=max_apps_per_keyword
                    )
                    if "ios" in active_platforms
                    else asyncio.sleep(0, result=[])
                )
                android_coro = (
                    search_android_apps(
                        kw, country=country, limit=max_apps_per_keyword
                    )
                    if "android" in active_platforms
                    else asyncio.sleep(0, result=[])
                )
                ios_res, android_res = await asyncio.gather(
                    ios_coro, android_coro, return_exceptions=True
                )
                if isinstance(ios_res, Exception):
                    logger.warning("iOS search failed for %r: %s", kw, ios_res)
                    ios_list: list[AppRecord] = []
                else:
                    ios_list = list(ios_res)
                if isinstance(android_res, Exception):
                    logger.warning("Android search failed for %r: %s", kw, android_res)
                    android_list: list[AppRecord] = []
                else:
                    android_list = list(android_res)
                return kw, source, ios_list, android_list

            kw_search_results = await asyncio.gather(
                *(_search_keyword(kw, src) for kw, src in expanded),
                return_exceptions=True,
            )

            keyword_opps: list[KeywordOpportunity] = []
            raw_apps: list[AppRecord] = []
            for res in kw_search_results:
                if isinstance(res, Exception):
                    logger.warning("Keyword search task failed: %s", res)
                    continue
                kw, src, ios_list, android_list = res
                raw_apps.extend(ios_list)
                raw_apps.extend(android_list)
                keyword_opps.append(
                    score_keyword_opportunity(
                        kw, src, country, ios_list, android_list
                    )
                )

            deduped_apps = _dedupe_apps(raw_apps)
            db.save_keywords(run_id, keyword_opps)
            db.save_apps(run_id, deduped_apps)

            # 4. Enrich top apps with IAP + 1★–3★ reviews
            db.update_run_status(
                run_id,
                "running",
                progress_message="Fetching IAP data & 1★–3★ reviews for top apps...",
            )
            apps_by_key = {(a.platform, a.store_id): a for a in deduped_apps}
            apps_to_enrich = _select_apps_for_reviews(
                deduped_apps, max_apps_for_reviews
            )
            deduped_reviews = await _enrich_apps_with_reviews(
                client, apps_to_enrich, apps_by_key, country
            )
            db.save_apps(run_id, list(apps_by_key.values()))
            db.save_reviews(run_id, deduped_reviews)

            # 5. Crawl selected community sources concurrently
            db.update_run_status(
                run_id,
                "running",
                progress_message="Crawling community pain discussions...",
            )
            community_tasks = []
            if "reddit" in active_sources:
                community_tasks.append(
                    search_reddit_pain_posts(
                        client,
                        seed_query,
                        settings,
                        subreddits=active_subreddits or None,
                    )
                )
            if "hackernews" in active_sources:
                community_tasks.append(search_hn_pain_posts(client, seed_query))
            if "stackexchange" in active_sources:
                community_tasks.append(
                    search_stackexchange_pain_posts(client, seed_query)
                )

            raw_posts: list[CommunityPost] = []
            if community_tasks:
                community_results = await asyncio.gather(
                    *community_tasks, return_exceptions=True
                )
                for res in community_results:
                    if isinstance(res, Exception):
                        logger.warning("Community crawler failed: %s", res)
                        continue
                    raw_posts.extend(res)

            deduped_posts = _normalize_and_dedupe_posts(raw_posts)
            db.save_community_posts(run_id, deduped_posts)

        # 6. Synthesize pain clusters
        db.update_run_status(
            run_id,
            "running",
            progress_message="Synthesizing pain-point clusters & MVP opportunities...",
        )
        clusters = await analyze_pain_points(
            seed_query=seed_query,
            keywords=keyword_opps,
            apps=list(apps_by_key.values()),
            reviews=deduped_reviews,
            posts=deduped_posts,
            settings=settings,
            use_llm=use_llm,
        )
        db.replace_pain_clusters(run_id, clusters)

        # 7. Finalize run status
        summary = db.get_run_summary(run_id)
        done_msg = (
            f"Completed: {summary['keywords']} keywords, "
            f"{summary['ios_apps']} iOS / {summary['android_apps']} Android apps, "
            f"{summary['reviews']} reviews, {summary['community_posts']} posts, "
            f"{summary['pain_clusters']} pain clusters."
        )
        db.update_run_status(
            run_id, "completed", progress_message=done_msg, completed=True
        )
        return run_id
    except Exception as exc:
        logger.exception("Fatal error in run_research_pipeline (run_id=%s)", run_id)
        db.update_run_status(
            run_id,
            "failed",
            progress_message="Research pipeline failed.",
            error_message=str(exc),
            completed=True,
        )
        return run_id


async def run_chart_scan_pipeline(
    category: str = "productivity",
    chart: Literal["topgrossing", "topfree", "toppaid"] = "topgrossing",
    db: Database | None = None,
    settings: Settings | None = None,
    country: str = "us",
    limit: int = 25,
    max_apps_for_reviews: int = 6,
    use_llm: bool = True,
    existing_run_id: int | None = None,
) -> int:
    """Scan App Store top charts (+ optional Android complement) for weak high-revenue apps."""
    resolved_settings = settings or get_settings()
    resolved_db = db or Database(resolved_settings.db_path)
    seed_query = f"[chart:{chart}:{category}]"

    if existing_run_id is not None:
        run_id = existing_run_id
    else:
        run_id = resolved_db.create_run(
            ResearchRun(
                seed_query=seed_query,
                country=country,
                platforms=["ios", "android"],
                sources=[],
                subreddits=[],
                status="running",
                progress_message=f"Scanning iOS {chart} chart for {category}...",
            )
        )

    try:
        resolved_db.update_run_status(
            run_id,
            "running",
            progress_message=f"Fetching {chart} chart in {category} ({country})...",
        )

        async with AsyncRateLimitedClient(
            timeout=resolved_settings.http_timeout,
            max_concurrency=resolved_settings.http_max_concurrency,
        ) as client:
            ios_task = fetch_ios_top_charts(
                client,
                chart=chart,
                category=category,
                country=country,
                limit=limit,
            )
            android_task = search_android_apps(
                category,
                country=country,
                limit=min(limit, 10),
            )
            ios_res, android_res = await asyncio.gather(
                ios_task, android_task, return_exceptions=True
            )

            ios_apps: list[AppRecord] = (
                [] if isinstance(ios_res, Exception) else list(ios_res)
            )
            if isinstance(ios_res, Exception):
                logger.warning("iOS top charts failed for %s: %s", category, ios_res)
            android_apps: list[AppRecord] = (
                [] if isinstance(android_res, Exception) else list(android_res)
            )
            if isinstance(android_res, Exception):
                logger.warning(
                    "Android category complement failed for %s: %s",
                    category,
                    android_res,
                )

            deduped_apps = _dedupe_apps(ios_apps + android_apps)
            chart_kw = score_keyword_opportunity(
                category, f"chart:{chart}", country, ios_apps, android_apps
            )
            keywords = [chart_kw]
            resolved_db.save_keywords(run_id, keywords)
            resolved_db.save_apps(run_id, deduped_apps)

            resolved_db.update_run_status(
                run_id,
                "running",
                progress_message="Enriching vulnerable top-chart apps with IAP & 1★–3★ reviews...",
            )
            apps_by_key = {(a.platform, a.store_id): a for a in deduped_apps}
            apps_to_enrich = _select_apps_for_reviews(
                deduped_apps, max_apps_for_reviews, prefer_weak_chart=True
            )
            deduped_reviews = await _enrich_apps_with_reviews(
                client, apps_to_enrich, apps_by_key, country
            )
            resolved_db.save_apps(run_id, list(apps_by_key.values()))
            resolved_db.save_reviews(run_id, deduped_reviews)

        resolved_db.update_run_status(
            run_id,
            "running",
            progress_message="Synthesizing chart pain-point clusters...",
        )
        clusters = await analyze_pain_points(
            seed_query=seed_query,
            keywords=keywords,
            apps=list(apps_by_key.values()),
            reviews=deduped_reviews,
            posts=[],
            settings=resolved_settings,
            use_llm=use_llm,
        )
        resolved_db.replace_pain_clusters(run_id, clusters)

        summary = resolved_db.get_run_summary(run_id)
        done_msg = (
            f"Chart scan completed: {summary['ios_apps']} iOS / "
            f"{summary['android_apps']} Android apps, {summary['reviews']} reviews, "
            f"{summary['pain_clusters']} pain clusters."
        )
        resolved_db.update_run_status(
            run_id, "completed", progress_message=done_msg, completed=True
        )
        return run_id
    except Exception as exc:
        logger.exception("Fatal error in run_chart_scan_pipeline (run_id=%s)", run_id)
        resolved_db.update_run_status(
            run_id,
            "failed",
            progress_message="Chart scan pipeline failed.",
            error_message=str(exc),
            completed=True,
        )
        return run_id


__all__ = ["run_research_pipeline", "run_chart_scan_pipeline"]
