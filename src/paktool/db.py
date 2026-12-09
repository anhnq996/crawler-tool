"""SQLite persistence layer for PakTool research runs and collected signals."""

from __future__ import annotations

import json
import sqlite3
from contextlib import contextmanager
from pathlib import Path
from typing import Any, Iterator

from paktool.models import (
    AppRecord,
    AppReview,
    CommunityPost,
    CommunitySource,
    KeywordOpportunity,
    PainCluster,
    Platform,
    ResearchRun,
    utc_now_iso,
)


class Database:
    """SQLite database repository managing research runs, store data, and pain clusters."""

    def __init__(self, db_path: str | Path = "data/niche_radar.db") -> None:
        self._is_memory = str(db_path) == ":memory:"
        self.db_path = ":memory:" if self._is_memory else str(Path(db_path))
        self._memory_conn: sqlite3.Connection | None = None
        self._initialized = False

        if not self._is_memory:
            Path(self.db_path).parent.mkdir(parents=True, exist_ok=True)

    def _configure_connection(self, conn: sqlite3.Connection) -> sqlite3.Connection:
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON;")
        if not self._is_memory:
            conn.execute("PRAGMA journal_mode = WAL;")
        return conn

    @contextmanager
    def _connect(self, *, ensure_init: bool = True) -> Iterator[sqlite3.Connection]:
        if ensure_init and not self._initialized:
            self.init_db()

        if self._is_memory:
            if self._memory_conn is None:
                self._memory_conn = self._configure_connection(
                    sqlite3.connect(":memory:", check_same_thread=False)
                )
            conn = self._memory_conn
            try:
                yield conn
                conn.commit()
            except Exception:
                conn.rollback()
                raise
        else:
            Path(self.db_path).parent.mkdir(parents=True, exist_ok=True)
            conn = self._configure_connection(
                sqlite3.connect(self.db_path, timeout=30.0, check_same_thread=False)
            )
            try:
                yield conn
                conn.commit()
            except Exception:
                conn.rollback()
                raise
            finally:
                conn.close()

    def init_db(self) -> None:
        """Create database schema and indexes if they do not exist."""
        with self._connect(ensure_init=False) as conn:
            conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS runs (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    seed_query TEXT NOT NULL,
                    country TEXT NOT NULL DEFAULT 'us',
                    platforms_json TEXT NOT NULL,
                    sources_json TEXT NOT NULL,
                    subreddits_json TEXT NOT NULL,
                    status TEXT NOT NULL DEFAULT 'pending',
                    progress_message TEXT NOT NULL DEFAULT '',
                    error_message TEXT,
                    created_at TEXT NOT NULL,
                    completed_at TEXT
                );

                CREATE TABLE IF NOT EXISTS keywords (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    run_id INTEGER NOT NULL REFERENCES runs(id) ON DELETE CASCADE,
                    keyword TEXT NOT NULL,
                    source TEXT NOT NULL,
                    country TEXT NOT NULL DEFAULT 'us',
                    ios_app_count INTEGER NOT NULL DEFAULT 0,
                    android_app_count INTEGER NOT NULL DEFAULT 0,
                    avg_top_rating REAL NOT NULL DEFAULT 0.0,
                    stale_app_count INTEGER NOT NULL DEFAULT 0,
                    low_rating_app_count INTEGER NOT NULL DEFAULT 0,
                    monetized_app_count INTEGER NOT NULL DEFAULT 0,
                    opportunity_score REAL NOT NULL DEFAULT 0.0,
                    notes TEXT NOT NULL DEFAULT '',
                    UNIQUE(run_id, keyword)
                );

                CREATE TABLE IF NOT EXISTS apps (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    run_id INTEGER NOT NULL REFERENCES runs(id) ON DELETE CASCADE,
                    platform TEXT NOT NULL,
                    store_id TEXT NOT NULL,
                    name TEXT NOT NULL,
                    developer TEXT NOT NULL DEFAULT '',
                    category TEXT NOT NULL DEFAULT '',
                    rating REAL NOT NULL DEFAULT 0.0,
                    rating_count INTEGER NOT NULL DEFAULT 0,
                    price REAL NOT NULL DEFAULT 0.0,
                    currency TEXT NOT NULL DEFAULT 'USD',
                    has_iap INTEGER NOT NULL DEFAULT 0,
                    iap_summary TEXT NOT NULL DEFAULT '',
                    installs TEXT NOT NULL DEFAULT '',
                    last_updated TEXT,
                    url TEXT NOT NULL DEFAULT '',
                    description TEXT NOT NULL DEFAULT '',
                    matched_keyword TEXT NOT NULL DEFAULT '',
                    weakness_score REAL NOT NULL DEFAULT 0.0,
                    UNIQUE(run_id, platform, store_id)
                );

                CREATE TABLE IF NOT EXISTS reviews (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    run_id INTEGER NOT NULL REFERENCES runs(id) ON DELETE CASCADE,
                    platform TEXT NOT NULL,
                    app_store_id TEXT NOT NULL,
                    app_name TEXT NOT NULL DEFAULT '',
                    review_id TEXT NOT NULL,
                    rating INTEGER NOT NULL,
                    title TEXT NOT NULL DEFAULT '',
                    body TEXT NOT NULL,
                    author TEXT NOT NULL DEFAULT '',
                    reviewed_at TEXT,
                    pain_score REAL NOT NULL DEFAULT 0.0,
                    pain_tags_json TEXT NOT NULL DEFAULT '[]',
                    UNIQUE(run_id, platform, app_store_id, review_id)
                );

                CREATE TABLE IF NOT EXISTS community_posts (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    run_id INTEGER NOT NULL REFERENCES runs(id) ON DELETE CASCADE,
                    source TEXT NOT NULL,
                    external_id TEXT NOT NULL,
                    community TEXT NOT NULL,
                    title TEXT NOT NULL,
                    body TEXT NOT NULL DEFAULT '',
                    url TEXT NOT NULL DEFAULT '',
                    author TEXT NOT NULL DEFAULT '',
                    score INTEGER NOT NULL DEFAULT 0,
                    num_comments INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT,
                    matched_query TEXT NOT NULL DEFAULT '',
                    pain_score REAL NOT NULL DEFAULT 0.0,
                    pain_tags_json TEXT NOT NULL DEFAULT '[]',
                    is_unsolved_request INTEGER NOT NULL DEFAULT 0,
                    UNIQUE(run_id, source, external_id)
                );

                CREATE TABLE IF NOT EXISTS pain_clusters (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    run_id INTEGER NOT NULL REFERENCES runs(id) ON DELETE CASCADE,
                    title TEXT NOT NULL,
                    problem_summary TEXT NOT NULL,
                    unsolved_gap TEXT NOT NULL,
                    target_audience TEXT NOT NULL DEFAULT '',
                    severity_score REAL NOT NULL DEFAULT 0.0,
                    willingness_to_pay_score REAL NOT NULL DEFAULT 0.0,
                    opportunity_score REAL NOT NULL DEFAULT 0.0,
                    mention_count INTEGER NOT NULL DEFAULT 1,
                    suggested_mvp TEXT NOT NULL DEFAULT '',
                    evidence_json TEXT NOT NULL DEFAULT '[]',
                    generated_by TEXT NOT NULL DEFAULT 'heuristic'
                );

                CREATE INDEX IF NOT EXISTS idx_keywords_run_score
                    ON keywords (run_id, opportunity_score DESC);
                CREATE INDEX IF NOT EXISTS idx_apps_run_weakness
                    ON apps (run_id, weakness_score DESC);
                CREATE INDEX IF NOT EXISTS idx_reviews_run_pain
                    ON reviews (run_id, pain_score DESC);
                CREATE INDEX IF NOT EXISTS idx_posts_run_pain
                    ON community_posts (run_id, pain_score DESC);
                CREATE INDEX IF NOT EXISTS idx_clusters_run_score
                    ON pain_clusters (run_id, opportunity_score DESC);
                """
            )
        self._initialized = True

    def create_run(self, run: ResearchRun) -> int:
        """Insert a new ResearchRun and return its generated ID."""
        with self._connect() as conn:
            cursor = conn.execute(
                """
                INSERT INTO runs (
                    seed_query, country, platforms_json, sources_json, subreddits_json,
                    status, progress_message, error_message, created_at, completed_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    run.seed_query,
                    run.country,
                    json.dumps(run.platforms),
                    json.dumps(run.sources),
                    json.dumps(run.subreddits),
                    run.status,
                    run.progress_message,
                    run.error_message,
                    run.created_at,
                    run.completed_at,
                ),
            )
            assert cursor.lastrowid is not None
            return int(cursor.lastrowid)

    def update_run_status(
        self,
        run_id: int,
        status: str,
        progress_message: str = "",
        error_message: str | None = None,
        completed: bool = False,
    ) -> None:
        """Update status, progress message, error, and optional completion timestamp."""
        completed_at = utc_now_iso() if (completed or status in ("completed", "failed")) else None
        with self._connect() as conn:
            if completed_at is not None:
                conn.execute(
                    """
                    UPDATE runs
                    SET status = ?, progress_message = ?, error_message = ?, completed_at = ?
                    WHERE id = ?
                    """,
                    (status, progress_message, error_message, completed_at, run_id),
                )
            else:
                conn.execute(
                    """
                    UPDATE runs
                    SET status = ?, progress_message = ?, error_message = ?
                    WHERE id = ?
                    """,
                    (status, progress_message, error_message, run_id),
                )

    @staticmethod
    def _row_to_run(row: sqlite3.Row) -> ResearchRun:
        return ResearchRun(
            id=row["id"],
            seed_query=row["seed_query"],
            country=row["country"],
            platforms=json.loads(row["platforms_json"]),
            sources=json.loads(row["sources_json"]),
            subreddits=json.loads(row["subreddits_json"]),
            status=row["status"],
            progress_message=row["progress_message"],
            error_message=row["error_message"],
            created_at=row["created_at"],
            completed_at=row["completed_at"],
        )

    def get_run(self, run_id: int) -> ResearchRun | None:
        """Fetch a ResearchRun by ID, or None if not found."""
        with self._connect() as conn:
            row = conn.execute("SELECT * FROM runs WHERE id = ?", (run_id,)).fetchone()
            return self._row_to_run(row) if row is not None else None

    def list_runs(self, limit: int = 50) -> list[ResearchRun]:
        """List recent ResearchRuns ordered newest-first."""
        with self._connect() as conn:
            rows = conn.execute(
                "SELECT * FROM runs ORDER BY id DESC LIMIT ?",
                (limit,),
            ).fetchall()
            return [self._row_to_run(row) for row in rows]

    def delete_run(self, run_id: int) -> bool:
        """Delete a ResearchRun and cascade-delete all associated records."""
        with self._connect() as conn:
            cursor = conn.execute("DELETE FROM runs WHERE id = ?", (run_id,))
            return cursor.rowcount > 0

    def save_keywords(self, run_id: int, items: list[KeywordOpportunity]) -> int:
        """Upsert KeywordOpportunity records for a run, deduplicating by (run_id, keyword)."""
        if not items:
            return 0
        payload = [
            (
                run_id,
                item.keyword,
                item.source,
                item.country,
                item.ios_app_count,
                item.android_app_count,
                item.avg_top_rating,
                item.stale_app_count,
                item.low_rating_app_count,
                item.monetized_app_count,
                item.opportunity_score,
                item.notes,
            )
            for item in items
        ]
        with self._connect() as conn:
            conn.executemany(
                """
                INSERT INTO keywords (
                    run_id, keyword, source, country, ios_app_count, android_app_count,
                    avg_top_rating, stale_app_count, low_rating_app_count,
                    monetized_app_count, opportunity_score, notes
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(run_id, keyword) DO UPDATE SET
                    source = excluded.source,
                    country = excluded.country,
                    ios_app_count = excluded.ios_app_count,
                    android_app_count = excluded.android_app_count,
                    avg_top_rating = excluded.avg_top_rating,
                    stale_app_count = excluded.stale_app_count,
                    low_rating_app_count = excluded.low_rating_app_count,
                    monetized_app_count = excluded.monetized_app_count,
                    opportunity_score = excluded.opportunity_score,
                    notes = excluded.notes
                """,
                payload,
            )
        return len(items)

    def get_keywords(self, run_id: int, limit: int = 200) -> list[KeywordOpportunity]:
        """Return KeywordOpportunity items for a run ordered by opportunity_score descending."""
        with self._connect() as conn:
            rows = conn.execute(
                """
                SELECT * FROM keywords
                WHERE run_id = ?
                ORDER BY opportunity_score DESC, id ASC
                LIMIT ?
                """,
                (run_id, limit),
            ).fetchall()
            return [
                KeywordOpportunity(
                    id=row["id"],
                    run_id=row["run_id"],
                    keyword=row["keyword"],
                    source=row["source"],
                    country=row["country"],
                    ios_app_count=row["ios_app_count"],
                    android_app_count=row["android_app_count"],
                    avg_top_rating=row["avg_top_rating"],
                    stale_app_count=row["stale_app_count"],
                    low_rating_app_count=row["low_rating_app_count"],
                    monetized_app_count=row["monetized_app_count"],
                    opportunity_score=row["opportunity_score"],
                    notes=row["notes"],
                )
                for row in rows
            ]

    def save_apps(self, run_id: int, items: list[AppRecord]) -> int:
        """Upsert AppRecord items for a run, deduplicating by (run_id, platform, store_id)."""
        if not items:
            return 0
        payload = [
            (
                run_id,
                item.platform,
                item.store_id,
                item.name,
                item.developer,
                item.category,
                item.rating,
                item.rating_count,
                item.price,
                item.currency,
                1 if item.has_iap else 0,
                item.iap_summary,
                item.installs,
                item.last_updated,
                item.url,
                item.description,
                item.matched_keyword,
                item.weakness_score,
            )
            for item in items
        ]
        with self._connect() as conn:
            conn.executemany(
                """
                INSERT INTO apps (
                    run_id, platform, store_id, name, developer, category,
                    rating, rating_count, price, currency, has_iap, iap_summary,
                    installs, last_updated, url, description, matched_keyword, weakness_score
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(run_id, platform, store_id) DO UPDATE SET
                    name = excluded.name,
                    developer = excluded.developer,
                    category = excluded.category,
                    rating = excluded.rating,
                    rating_count = excluded.rating_count,
                    price = excluded.price,
                    currency = excluded.currency,
                    has_iap = excluded.has_iap,
                    iap_summary = excluded.iap_summary,
                    installs = excluded.installs,
                    last_updated = excluded.last_updated,
                    url = excluded.url,
                    description = excluded.description,
                    matched_keyword = excluded.matched_keyword,
                    weakness_score = excluded.weakness_score
                """,
                payload,
            )
        return len(items)

    def get_apps(
        self,
        run_id: int,
        platform: Platform | None = None,
        limit: int = 200,
    ) -> list[AppRecord]:
        """Return AppRecord items for a run, optionally filtered by platform."""
        with self._connect() as conn:
            if platform is not None:
                rows = conn.execute(
                    """
                    SELECT * FROM apps
                    WHERE run_id = ? AND platform = ?
                    ORDER BY weakness_score DESC, rating_count DESC, id ASC
                    LIMIT ?
                    """,
                    (run_id, platform, limit),
                ).fetchall()
            else:
                rows = conn.execute(
                    """
                    SELECT * FROM apps
                    WHERE run_id = ?
                    ORDER BY weakness_score DESC, rating_count DESC, id ASC
                    LIMIT ?
                    """,
                    (run_id, limit),
                ).fetchall()
            return [
                AppRecord(
                    id=row["id"],
                    run_id=row["run_id"],
                    platform=row["platform"],
                    store_id=row["store_id"],
                    name=row["name"],
                    developer=row["developer"],
                    category=row["category"],
                    rating=row["rating"],
                    rating_count=row["rating_count"],
                    price=row["price"],
                    currency=row["currency"],
                    has_iap=bool(row["has_iap"]),
                    iap_summary=row["iap_summary"],
                    installs=row["installs"],
                    last_updated=row["last_updated"],
                    url=row["url"],
                    description=row["description"],
                    matched_keyword=row["matched_keyword"],
                    weakness_score=row["weakness_score"],
                )
                for row in rows
            ]

    def save_reviews(self, run_id: int, items: list[AppReview]) -> int:
        """Upsert AppReview items for a run, deduplicating by (run_id, platform, app_store_id, review_id)."""
        if not items:
            return 0
        payload = [
            (
                run_id,
                item.platform,
                item.app_store_id,
                item.app_name,
                item.review_id,
                item.rating,
                item.title,
                item.body,
                item.author,
                item.reviewed_at,
                item.pain_score,
                json.dumps(item.pain_tags),
            )
            for item in items
        ]
        with self._connect() as conn:
            conn.executemany(
                """
                INSERT INTO reviews (
                    run_id, platform, app_store_id, app_name, review_id, rating,
                    title, body, author, reviewed_at, pain_score, pain_tags_json
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(run_id, platform, app_store_id, review_id) DO UPDATE SET
                    app_name = excluded.app_name,
                    rating = excluded.rating,
                    title = excluded.title,
                    body = excluded.body,
                    author = excluded.author,
                    reviewed_at = excluded.reviewed_at,
                    pain_score = excluded.pain_score,
                    pain_tags_json = excluded.pain_tags_json
                """,
                payload,
            )
        return len(items)

    def get_reviews(
        self,
        run_id: int,
        max_rating: int = 5,
        platform: Platform | None = None,
        limit: int = 500,
    ) -> list[AppReview]:
        """Return AppReview items for a run filtered by max_rating and optional platform."""
        with self._connect() as conn:
            if platform is not None:
                rows = conn.execute(
                    """
                    SELECT * FROM reviews
                    WHERE run_id = ? AND rating <= ? AND platform = ?
                    ORDER BY pain_score DESC, rating ASC, id DESC
                    LIMIT ?
                    """,
                    (run_id, max_rating, platform, limit),
                ).fetchall()
            else:
                rows = conn.execute(
                    """
                    SELECT * FROM reviews
                    WHERE run_id = ? AND rating <= ?
                    ORDER BY pain_score DESC, rating ASC, id DESC
                    LIMIT ?
                    """,
                    (run_id, max_rating, limit),
                ).fetchall()
            return [
                AppReview(
                    id=row["id"],
                    run_id=row["run_id"],
                    platform=row["platform"],
                    app_store_id=row["app_store_id"],
                    app_name=row["app_name"],
                    review_id=row["review_id"],
                    rating=row["rating"],
                    title=row["title"],
                    body=row["body"],
                    author=row["author"],
                    reviewed_at=row["reviewed_at"],
                    pain_score=row["pain_score"],
                    pain_tags=json.loads(row["pain_tags_json"]),
                )
                for row in rows
            ]

    def save_community_posts(self, run_id: int, items: list[CommunityPost]) -> int:
        """Upsert CommunityPost items for a run, deduplicating by (run_id, source, external_id)."""
        if not items:
            return 0
        payload = [
            (
                run_id,
                item.source,
                item.external_id,
                item.community,
                item.title,
                item.body,
                item.url,
                item.author,
                item.score,
                item.num_comments,
                item.created_at,
                item.matched_query,
                item.pain_score,
                json.dumps(item.pain_tags),
                1 if item.is_unsolved_request else 0,
            )
            for item in items
        ]
        with self._connect() as conn:
            conn.executemany(
                """
                INSERT INTO community_posts (
                    run_id, source, external_id, community, title, body, url,
                    author, score, num_comments, created_at, matched_query,
                    pain_score, pain_tags_json, is_unsolved_request
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(run_id, source, external_id) DO UPDATE SET
                    community = excluded.community,
                    title = excluded.title,
                    body = excluded.body,
                    url = excluded.url,
                    author = excluded.author,
                    score = excluded.score,
                    num_comments = excluded.num_comments,
                    created_at = excluded.created_at,
                    matched_query = excluded.matched_query,
                    pain_score = excluded.pain_score,
                    pain_tags_json = excluded.pain_tags_json,
                    is_unsolved_request = excluded.is_unsolved_request
                """,
                payload,
            )
        return len(items)

    def get_community_posts(
        self,
        run_id: int,
        source: CommunitySource | None = None,
        only_unsolved: bool = False,
        limit: int = 300,
    ) -> list[CommunityPost]:
        """Return CommunityPost items for a run with optional source and unsolved filters."""
        clauses = ["run_id = ?"]
        params: list[Any] = [run_id]
        if source is not None:
            clauses.append("source = ?")
            params.append(source)
        if only_unsolved:
            clauses.append("is_unsolved_request = 1")
        params.append(limit)

        where_sql = " AND ".join(clauses)
        with self._connect() as conn:
            rows = conn.execute(
                f"""
                SELECT * FROM community_posts
                WHERE {where_sql}
                ORDER BY is_unsolved_request DESC, pain_score DESC, score DESC, id DESC
                LIMIT ?
                """,
                params,
            ).fetchall()
            return [
                CommunityPost(
                    id=row["id"],
                    run_id=row["run_id"],
                    source=row["source"],
                    external_id=row["external_id"],
                    community=row["community"],
                    title=row["title"],
                    body=row["body"],
                    url=row["url"],
                    author=row["author"],
                    score=row["score"],
                    num_comments=row["num_comments"],
                    created_at=row["created_at"],
                    matched_query=row["matched_query"],
                    pain_score=row["pain_score"],
                    pain_tags=json.loads(row["pain_tags_json"]),
                    is_unsolved_request=bool(row["is_unsolved_request"]),
                )
                for row in rows
            ]

    def replace_pain_clusters(self, run_id: int, clusters: list[PainCluster]) -> int:
        """Replace all PainCluster records for a run inside a single transaction."""
        payload = [
            (
                run_id,
                cluster.title,
                cluster.problem_summary,
                cluster.unsolved_gap,
                cluster.target_audience,
                cluster.severity_score,
                cluster.willingness_to_pay_score,
                cluster.opportunity_score,
                cluster.mention_count,
                cluster.suggested_mvp,
                json.dumps(cluster.evidence),
                cluster.generated_by,
            )
            for cluster in clusters
        ]
        with self._connect() as conn:
            conn.execute("DELETE FROM pain_clusters WHERE run_id = ?", (run_id,))
            if payload:
                conn.executemany(
                    """
                    INSERT INTO pain_clusters (
                        run_id, title, problem_summary, unsolved_gap, target_audience,
                        severity_score, willingness_to_pay_score, opportunity_score,
                        mention_count, suggested_mvp, evidence_json, generated_by
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    payload,
                )
        return len(clusters)

    def get_pain_clusters(self, run_id: int) -> list[PainCluster]:
        """Return PainCluster records for a run ordered by opportunity_score descending."""
        with self._connect() as conn:
            rows = conn.execute(
                """
                SELECT * FROM pain_clusters
                WHERE run_id = ?
                ORDER BY opportunity_score DESC, severity_score DESC, id ASC
                """,
                (run_id,),
            ).fetchall()
            return [
                PainCluster(
                    id=row["id"],
                    run_id=row["run_id"],
                    title=row["title"],
                    problem_summary=row["problem_summary"],
                    unsolved_gap=row["unsolved_gap"],
                    target_audience=row["target_audience"],
                    severity_score=row["severity_score"],
                    willingness_to_pay_score=row["willingness_to_pay_score"],
                    opportunity_score=row["opportunity_score"],
                    mention_count=row["mention_count"],
                    suggested_mvp=row["suggested_mvp"],
                    evidence=json.loads(row["evidence_json"]),
                    generated_by=row["generated_by"],
                )
                for row in rows
            ]

    def get_run_summary(self, run_id: int) -> dict[str, Any]:
        """Return summary counts of all artifacts collected for a run."""
        with self._connect() as conn:
            kw_count = conn.execute(
                "SELECT COUNT(*) FROM keywords WHERE run_id = ?", (run_id,)
            ).fetchone()[0]

            apps_row = conn.execute(
                """
                SELECT
                    COALESCE(SUM(CASE WHEN platform = 'ios' THEN 1 ELSE 0 END), 0) AS ios_apps,
                    COALESCE(SUM(CASE WHEN platform = 'android' THEN 1 ELSE 0 END), 0) AS android_apps
                FROM apps
                WHERE run_id = ?
                """,
                (run_id,),
            ).fetchone()

            reviews_row = conn.execute(
                """
                SELECT
                    COUNT(*) AS reviews,
                    COALESCE(SUM(CASE WHEN rating <= 3 THEN 1 ELSE 0 END), 0) AS low_star_reviews
                FROM reviews
                WHERE run_id = ?
                """,
                (run_id,),
            ).fetchone()

            posts_row = conn.execute(
                """
                SELECT
                    COUNT(*) AS community_posts,
                    COALESCE(SUM(CASE WHEN is_unsolved_request = 1 THEN 1 ELSE 0 END), 0) AS unsolved_posts
                FROM community_posts
                WHERE run_id = ?
                """,
                (run_id,),
            ).fetchone()

            clusters_count = conn.execute(
                "SELECT COUNT(*) FROM pain_clusters WHERE run_id = ?", (run_id,)
            ).fetchone()[0]

        return {
            "keywords": int(kw_count),
            "ios_apps": int(apps_row["ios_apps"]),
            "android_apps": int(apps_row["android_apps"]),
            "reviews": int(reviews_row["reviews"]),
            "low_star_reviews": int(reviews_row["low_star_reviews"]),
            "community_posts": int(posts_row["community_posts"]),
            "unsolved_posts": int(posts_row["unsolved_posts"]),
            "pain_clusters": int(clusters_count),
        }


__all__ = ["Database"]
