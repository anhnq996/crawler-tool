"""FastAPI web dashboard for PakTool Niche & Pain-Point Radar."""

from __future__ import annotations

import asyncio
import io
import tempfile
import zipfile
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Any, AsyncIterator, Literal, cast

from fastapi import Depends, FastAPI, Form, HTTPException, Query, Request
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse, Response
from fastapi.templating import Jinja2Templates

from paktool.analyzer import analyze_pain_points
from paktool.collectors.ios_store import IOS_GENRE_IDS
from paktool.collectors.reddit import DEFAULT_PAIN_SUBREDDITS
from paktool.config import Settings, get_settings
from paktool.db import Database
from paktool.exporter import (
    export_ai_pack,
    export_run_csv,
    export_run_markdown,
    parse_pain_clusters_payload,
)
from paktool.models import CommunitySource, Platform, ResearchRun
from paktool.pipeline import run_chart_scan_pipeline, run_research_pipeline

TEMPLATES_DIR = Path(__file__).resolve().parent / "templates"
templates = Jinja2Templates(directory=str(TEMPLATES_DIR))

VALID_PLATFORMS: set[str] = {"ios", "android"}
VALID_SOURCES: set[str] = {"reddit", "hackernews", "stackexchange"}
VALID_CHARTS: set[str] = {"topgrossing", "topfree", "toppaid"}


@asynccontextmanager
async def lifespan(fastapi_app: FastAPI) -> AsyncIterator[None]:
    """Initialize SQLite schema on startup and cleanly stop background tasks on shutdown."""
    fastapi_app.state.background_tasks = set()
    fastapi_app.state._db_cache = {}
    settings = get_settings()
    db = Database(settings.db_path)
    db.init_db()
    fastapi_app.state._db_cache[str(settings.db_path)] = db
    try:
        yield
    finally:
        tasks = list(getattr(fastapi_app.state, "background_tasks", set()))
        for task in tasks:
            if not task.done():
                task.cancel()
        if tasks:
            await asyncio.gather(*tasks, return_exceptions=True)


app = FastAPI(
    title="PakTool Niche & Pain-Point Radar",
    lifespan=lifespan,
)


def get_db(request: Request) -> Database:
    """Resolve Database using explicit test override or current Settings.db_path."""
    explicit_db = getattr(request.app.state, "db", None)
    if explicit_db is not None:
        return explicit_db

    settings = get_settings()
    cache: dict[str, Database] | None = getattr(request.app.state, "_db_cache", None)
    if cache is None:
        cache = {}
        request.app.state._db_cache = cache

    key = str(settings.db_path)
    db = cache.get(key)
    if db is None:
        db = Database(key)
        db.init_db()
        cache[key] = db
    return db


def _track_background_task(request: Request, coro: Any) -> asyncio.Task[Any]:
    tasks: set[asyncio.Task[Any]] | None = getattr(
        request.app.state, "background_tasks", None
    )
    if tasks is None:
        tasks = set()
        request.app.state.background_tasks = tasks
    task = asyncio.create_task(coro)
    tasks.add(task)
    task.add_done_callback(tasks.discard)
    return task


def _dashboard_context(
    db: Database,
    settings: Settings,
    *,
    error_message: str | None = None,
) -> dict[str, Any]:
    runs = db.list_runs(limit=50)
    summaries = {
        run.id: db.get_run_summary(run.id)
        for run in runs
        if run.id is not None
    }
    return {
        "runs": runs,
        "summaries": summaries,
        "ios_categories": sorted(k for k in IOS_GENRE_IDS.keys()),
        "default_subreddits": ", ".join(DEFAULT_PAIN_SUBREDDITS),
        "default_country": settings.default_country,
        "llm_configured": bool(settings.gemini_api_key or settings.openai_api_key),
        "llm_provider": settings.llm_provider,
        "error_message": error_message,
    }


@app.get("/", response_class=HTMLResponse)
async def dashboard_home(
    request: Request,
    db: Database = Depends(get_db),
) -> HTMLResponse:
    """Render the dashboard home with New Research, Chart Scan, and Run History."""
    settings = get_settings()
    ctx = _dashboard_context(db, settings)
    return templates.TemplateResponse(request, "index.html", context=ctx)


@app.post("/runs")
async def create_research_run(
    request: Request,
    seed_query: str = Form(""),
    country: str = Form("us"),
    platforms: list[str] = Form(default=[]),
    sources: list[str] = Form(default=[]),
    subreddits: str = Form(""),
    max_keywords: int = Form(8),
    max_apps_per_keyword: int = Form(6),
    max_apps_for_reviews: int = Form(5),
    use_llm: bool = Form(False),
    db: Database = Depends(get_db),
) -> Response:
    """Validate form, create pending ResearchRun, launch background task, and redirect."""
    settings = get_settings()
    clean_seed = " ".join(seed_query.split())
    if not clean_seed:
        ctx = _dashboard_context(
            db, settings, error_message="Please enter a seed niche query."
        )
        return templates.TemplateResponse(
            request, "index.html", context=ctx, status_code=400
        )

    clean_platforms = cast(
        list[Platform],
        [p for p in platforms if p in VALID_PLATFORMS] or ["ios", "android"],
    )
    clean_sources = cast(
        list[CommunitySource],
        [s for s in sources if s in VALID_SOURCES]
        or ["reddit", "hackernews", "stackexchange"],
    )
    clean_subreddits = [
        part.strip().lstrip("r/")
        for part in subreddits.split(",")
        if part.strip()
    ]
    clean_country = country.lower().strip() or settings.default_country
    clamped_kw = max(1, min(int(max_keywords), 30))
    clamped_apps_kw = max(1, min(int(max_apps_per_keyword), 20))
    clamped_reviews = max(0, min(int(max_apps_for_reviews), 20))

    run_id = db.create_run(
        ResearchRun(
            seed_query=clean_seed,
            country=clean_country,
            platforms=clean_platforms,
            sources=clean_sources,
            subreddits=clean_subreddits,
            status="pending",
            progress_message="Queued research pipeline...",
        )
    )

    _track_background_task(
        request,
        run_research_pipeline(
            seed_query=clean_seed,
            db=db,
            settings=settings,
            country=clean_country,
            platforms=clean_platforms,
            sources=clean_sources,
            subreddits=clean_subreddits,
            max_keywords=clamped_kw,
            max_apps_per_keyword=clamped_apps_kw,
            max_apps_for_reviews=clamped_reviews,
            use_llm=use_llm,
            existing_run_id=run_id,
        ),
    )
    return RedirectResponse(url=f"/runs/{run_id}", status_code=303)


@app.post("/runs/scan-charts")
async def create_chart_scan_run(
    request: Request,
    category: str = Form("productivity"),
    chart: str = Form("topgrossing"),
    country: str = Form("us"),
    limit: int = Form(25),
    max_apps_for_reviews: int = Form(6),
    use_llm: bool = Form(False),
    db: Database = Depends(get_db),
) -> Response:
    """Create a pending chart-scan run, launch background task, and redirect."""
    settings = get_settings()
    clean_cat = category.lower().strip() or "productivity"
    clean_chart = chart.lower().strip()
    if clean_chart not in VALID_CHARTS:
        ctx = _dashboard_context(
            db, settings, error_message=f"Unsupported chart type: {chart}"
        )
        return templates.TemplateResponse(
            request, "index.html", context=ctx, status_code=400
        )

    clean_country = country.lower().strip() or settings.default_country
    clamped_limit = max(5, min(int(limit), 100))
    clamped_reviews = max(0, min(int(max_apps_for_reviews), 20))

    run_id = db.create_run(
        ResearchRun(
            seed_query=f"[chart:{clean_chart}:{clean_cat}]",
            country=clean_country,
            platforms=["ios", "android"],
            sources=[],
            subreddits=[],
            status="pending",
            progress_message=f"Queued {clean_chart} chart scan for {clean_cat}...",
        )
    )

    _track_background_task(
        request,
        run_chart_scan_pipeline(
            category=clean_cat,
            chart=cast(Literal["topgrossing", "topfree", "toppaid"], clean_chart),
            db=db,
            settings=settings,
            country=clean_country,
            limit=clamped_limit,
            max_apps_for_reviews=clamped_reviews,
            use_llm=use_llm,
            existing_run_id=run_id,
        ),
    )
    return RedirectResponse(url=f"/runs/{run_id}", status_code=303)


@app.get("/runs/{run_id}", response_class=HTMLResponse)
async def run_detail(
    request: Request,
    run_id: int,
    tab: str = Query(default="clusters"),
    source: str | None = Query(default=None),
    unsolved_only: bool = Query(default=False),
    db: Database = Depends(get_db),
) -> HTMLResponse:
    """Render run detail page with live status, KPI cards, and 4 interactive tabs."""
    run = db.get_run(run_id)
    if run is None:
        raise HTTPException(status_code=404, detail=f"Run {run_id} not found")

    settings = get_settings()
    valid_tab = (
        tab
        if tab in {"clusters", "keywords", "community", "competitors"}
        else "clusters"
    )
    selected_source: CommunitySource | None = (
        cast(CommunitySource, source) if source in VALID_SOURCES else None
    )

    summary = db.get_run_summary(run_id)
    clusters = db.get_pain_clusters(run_id)
    keywords = db.get_keywords(run_id, limit=200)
    apps = db.get_apps(run_id, limit=200)
    reviews = db.get_reviews(run_id, max_rating=3, limit=300)
    posts = db.get_community_posts(
        run_id,
        source=selected_source,
        only_unsolved=unsolved_only,
        limit=300,
    )

    return templates.TemplateResponse(
        request,
        "run_detail.html",
        context={
            "run": run,
            "summary": summary,
            "clusters": clusters,
            "keywords": keywords,
            "apps": apps,
            "reviews": reviews,
            "posts": posts,
            "active_tab": valid_tab,
            "selected_source": selected_source or "",
            "unsolved_only": unsolved_only,
            "llm_configured": bool(settings.gemini_api_key or settings.openai_api_key),
        },
    )


@app.post("/runs/{run_id}/analyze")
async def reanalyze_run(
    run_id: int,
    use_llm: bool = Form(False),
    db: Database = Depends(get_db),
) -> RedirectResponse:
    """Re-run pain-point synthesis on stored run artifacts."""
    run = db.get_run(run_id)
    if run is None:
        raise HTTPException(status_code=404, detail=f"Run {run_id} not found")

    settings = get_settings()
    keywords = db.get_keywords(run_id, limit=200)
    apps = db.get_apps(run_id, limit=200)
    reviews = db.get_reviews(run_id, max_rating=5, limit=500)
    posts = db.get_community_posts(run_id, limit=300)

    clusters = await analyze_pain_points(
        seed_query=run.seed_query,
        keywords=keywords,
        apps=apps,
        reviews=reviews,
        posts=posts,
        settings=settings,
        use_llm=use_llm,
    )
    db.replace_pain_clusters(run_id, clusters)
    return RedirectResponse(url=f"/runs/{run_id}?tab=clusters", status_code=303)


@app.post("/runs/{run_id}/delete")
async def delete_run(
    run_id: int,
    db: Database = Depends(get_db),
) -> RedirectResponse:
    """Delete a run and redirect back to dashboard home."""
    db.delete_run(run_id)
    return RedirectResponse(url="/", status_code=303)


@app.get("/api/runs/{run_id}/status")
async def api_run_status(
    run_id: int,
    db: Database = Depends(get_db),
) -> JSONResponse:
    """Return live JSON status and artifact counts for polling."""
    run = db.get_run(run_id)
    if run is None:
        raise HTTPException(status_code=404, detail=f"Run {run_id} not found")
    summary = db.get_run_summary(run_id)
    return JSONResponse(
        {
            "id": run.id,
            "seed_query": run.seed_query,
            "status": run.status,
            "progress_message": run.progress_message,
            "error_message": run.error_message,
            "created_at": run.created_at,
            "completed_at": run.completed_at,
            "summary": summary,
        }
    )


@app.get("/api/runs/{run_id}/export")
async def api_export_run(
    run_id: int,
    format: str = Query(default="md"),
    db: Database = Depends(get_db),
) -> Response:
    """Download run artifacts as Markdown (.md) or zipped CSV bundle (.zip)."""
    run = db.get_run(run_id)
    if run is None:
        raise HTTPException(status_code=404, detail=f"Run {run_id} not found")

    fmt = format.lower().strip()
    if fmt == "md":
        with tempfile.TemporaryDirectory() as tmp_dir:
            md_path = Path(tmp_dir) / f"paktool_run_{run_id}.md"
            export_run_markdown(db, run_id, output_path=md_path)
            content = md_path.read_text(encoding="utf-8")
        return Response(
            content=content,
            media_type="text/markdown; charset=utf-8",
            headers={
                "Content-Disposition": f'attachment; filename="paktool_run_{run_id}.md"'
            },
        )

    if fmt == "ai-pack":
        with tempfile.TemporaryDirectory() as tmp_dir:
            pack_path = Path(tmp_dir) / f"paktool_run_{run_id}_ai_pack.md"
            export_ai_pack(db, run_id, output_path=pack_path)
            content = pack_path.read_text(encoding="utf-8")
        return Response(
            content=content,
            media_type="text/markdown; charset=utf-8",
            headers={
                "Content-Disposition": f'attachment; filename="paktool_run_{run_id}_ai_pack.md"'
            },
        )

    if fmt == "csv":
        with tempfile.TemporaryDirectory() as tmp_dir:
            csv_paths = export_run_csv(db, run_id, output_dir=tmp_dir)
            buf = io.BytesIO()
            with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                for path in csv_paths:
                    zf.write(path, arcname=path.name)
            zip_bytes = buf.getvalue()
        return Response(
            content=zip_bytes,
            media_type="application/zip",
            headers={
                "Content-Disposition": f'attachment; filename="paktool_run_{run_id}_csv.zip"'
            },
        )

    raise HTTPException(
        status_code=400, detail="Unsupported format. Use 'md', 'ai-pack', or 'csv'."
    )


@app.post("/api/runs/{run_id}/clusters")
async def api_import_clusters(
    request: Request,
    run_id: int,
    db: Database = Depends(get_db),
) -> JSONResponse:
    """Import Antigravity-synthesized PainCluster JSON into ``run_id``."""
    run = db.get_run(run_id)
    if run is None:
        raise HTTPException(status_code=404, detail=f"Run {run_id} not found")

    try:
        payload = await request.json()
        clusters = parse_pain_clusters_payload(payload, default_source="antigravity")
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"Invalid JSON payload: {exc}") from exc

    db.replace_pain_clusters(run_id, clusters)
    return JSONResponse({"run_id": run_id, "imported": len(clusters)})


__all__ = ["app", "get_db"]
