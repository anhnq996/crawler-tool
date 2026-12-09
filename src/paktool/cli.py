"""Typer CLI with Rich tables and progress status for PakTool."""

from __future__ import annotations

import asyncio
import os
from pathlib import Path
from typing import Literal, cast

import typer
import uvicorn
from rich import box
from rich.console import Console
from rich.markup import escape
from rich.panel import Panel
from rich.table import Table
from rich.text import Text

from paktool.analyzer import analyze_pain_points
from paktool.config import Settings, get_settings
from paktool.db import Database
from paktool.exporter import (
    export_ai_pack,
    export_run_csv,
    export_run_markdown,
    import_pain_clusters_json,
)
from paktool.models import CommunitySource, Platform
from paktool.pipeline import run_chart_scan_pipeline, run_research_pipeline

app = typer.Typer(
    name="paktool",
    help="Cross-platform Niche, App Store Gap & Community Pain-Point Radar.",
    no_args_is_help=True,
)
console = Console()

ALLOWED_PLATFORMS: tuple[Platform, ...] = ("ios", "android")
ALLOWED_SOURCES: tuple[CommunitySource, ...] = ("reddit", "hackernews", "stackexchange")
ALLOWED_CHARTS: tuple[str, ...] = ("topgrossing", "topfree", "toppaid")
ALLOWED_EXPORTS: tuple[str, ...] = ("none", "md", "csv", "ai-pack", "both", "all")


def _parse_multi_option(
    values: list[str] | None,
    *,
    allowed: tuple[str, ...] | None = None,
    default: list[str] | None = None,
    lowercase: bool = True,
) -> list[str]:
    if not values:
        return list(default) if default is not None else []
    parsed: list[str] = []
    seen: set[str] = set()
    for raw in values:
        for part in raw.split(","):
            token = part.strip()
            if not token:
                continue
            norm = token.lower() if lowercase else token
            if allowed is not None and norm not in allowed:
                raise typer.BadParameter(
                    f"Invalid value {token!r}. Allowed: {', '.join(allowed)}"
                )
            key = norm.lower()
            if key not in seen:
                seen.add(key)
                parsed.append(norm)
    return parsed


def _load_settings_and_db(db_override: str | None) -> tuple[Settings, Database]:
    settings = get_settings()
    if db_override:
        settings = settings.model_copy(update={"db_path": db_override})
        settings.ensure_directories()
    db = Database(settings.db_path)
    db.init_db()
    return settings, db


def _handle_export(
    db: Database,
    run_id: int,
    export_fmt: str,
    out: str | None = None,
) -> list[Path]:
    fmt = export_fmt.lower().strip()
    if fmt == "none":
        return []
    if fmt not in ("md", "csv", "ai-pack", "both", "all"):
        raise typer.BadParameter("Format must be one of: md, csv, ai-pack, both, all")

    written: list[Path] = []
    if fmt in ("md", "both", "all"):
        md_out = Path(out) if (out and fmt == "md") else (Path(out) / f"run_{run_id}.md" if out else None)
        written.append(export_run_markdown(db, run_id, output_path=md_out))
    if fmt in ("csv", "both", "all"):
        csv_out = Path(out) if out else None
        written.extend(export_run_csv(db, run_id, output_dir=csv_out))
    if fmt in ("ai-pack", "all"):
        ai_out = Path(out) if (out and fmt == "ai-pack") else (Path(out) / f"run_{run_id}_ai_pack.md" if out else None)
        written.append(export_ai_pack(db, run_id, output_path=ai_out))
    return written


def _render_run_results(db: Database, run_id: int) -> None:
    run = db.get_run(run_id)
    if run is None:
        console.print(f"[red]Run {run_id} not found.[/red]")
        return

    summary = db.get_run_summary(run_id)
    status_color = "green" if run.status == "completed" else ("red" if run.status == "failed" else "yellow")
    console.print(
        Panel(
            f"[bold]Run #{run.id}[/bold] — [cyan]{escape(run.seed_query)}[/cyan] ({escape(run.country.upper())})\n"
            f"Status: [{status_color}]{escape(run.status)}[/{status_color}] | {escape(run.progress_message)}\n"
            f"Keywords: [bold]{summary['keywords']}[/bold] | "
            f"Apps: [bold]{summary['ios_apps']}[/bold] iOS / [bold]{summary['android_apps']}[/bold] Android | "
            f"Reviews: [bold]{summary['reviews']}[/bold] ({summary['low_star_reviews']} 1★–3★) | "
            f"Posts: [bold]{summary['community_posts']}[/bold] ({summary['unsolved_posts']} unsolved) | "
            f"Clusters: [bold]{summary['pain_clusters']}[/bold]",
            title="PakTool Research Summary",
            border_style="cyan",
        )
    )

    clusters = db.get_pain_clusters(run_id)
    if clusters:
        cluster_table = Table(
            title="Top Pain Clusters & MVP Opportunities",
            box=box.ROUNDED,
            show_lines=True,
        )
        cluster_table.add_column("#", style="dim", width=3)
        cluster_table.add_column("Title", style="bold cyan", max_width=34)
        cluster_table.add_column("Opp", justify="right", width=6)
        cluster_table.add_column("Sev", justify="right", width=6)
        cluster_table.add_column("WTP", justify="right", width=6)
        cluster_table.add_column("Mentions", justify="right", width=8)
        cluster_table.add_column("Suggested MVP", max_width=46)
        for idx, cl in enumerate(clusters[:8], start=1):
            cluster_table.add_row(
                str(idx),
                Text(cl.title),
                f"{cl.opportunity_score:.1f}",
                f"{cl.severity_score:.1f}",
                f"{cl.willingness_to_pay_score:.1f}",
                str(cl.mention_count),
                Text(cl.suggested_mvp[:160]),
            )
        console.print(cluster_table)

    keywords = db.get_keywords(run_id, limit=10)
    if keywords:
        kw_table = Table(title="Top Keyword & ASO Gaps", box=box.SIMPLE_HEAVY)
        kw_table.add_column("Keyword", style="bold")
        kw_table.add_column("Source", style="dim")
        kw_table.add_column("iOS", justify="right")
        kw_table.add_column("Android", justify="right")
        kw_table.add_column("Avg ★", justify="right")
        kw_table.add_column("Stale", justify="right")
        kw_table.add_column("Monetized", justify="right")
        kw_table.add_column("Opp Score", justify="right", style="green")
        for kw in keywords[:10]:
            kw_table.add_row(
                Text(kw.keyword),
                Text(kw.source),
                str(kw.ios_app_count),
                str(kw.android_app_count),
                f"{kw.avg_top_rating:.2f}",
                str(kw.stale_app_count),
                str(kw.monetized_app_count),
                f"{kw.opportunity_score:.1f}",
            )
        console.print(kw_table)

    apps = db.get_apps(run_id, limit=10)
    if apps:
        app_table = Table(title="Most Vulnerable / Monetized Incumbents", box=box.SIMPLE_HEAVY)
        app_table.add_column("Platform", width=8)
        app_table.add_column("App", style="bold", max_width=28)
        app_table.add_column("Rating", justify="right")
        app_table.add_column("Reviews", justify="right")
        app_table.add_column("Monetization", max_width=24)
        app_table.add_column("Weakness", justify="right", style="yellow")
        for a in apps[:8]:
            mon = []
            if a.price > 0:
                mon.append(f"{a.price:.2f} {a.currency}")
            if a.has_iap:
                mon.append("IAP")
            app_table.add_row(
                a.platform,
                Text(a.name),
                f"{a.rating:.2f}★",
                str(a.rating_count),
                Text(", ".join(mon) if mon else "Free"),
                f"{a.weakness_score:.1f}",
            )
        console.print(app_table)

    posts = db.get_community_posts(run_id, limit=8)
    if posts:
        post_table = Table(title="Top Community Pain Signals", box=box.SIMPLE_HEAVY)
        post_table.add_column("Source", width=16)
        post_table.add_column("Unsolved", width=8)
        post_table.add_column("Pain", justify="right", width=6)
        post_table.add_column("Title", max_width=64)
        for p in posts[:8]:
            post_table.add_row(
                Text(f"{p.source}:{p.community}"[:16]),
                "YES" if p.is_unsolved_request else "-",
                f"{p.pain_score:.0f}",
                Text(p.title[:100]),
            )
        console.print(post_table)


@app.command()
def research(
    seed_query: str = typer.Argument(..., help="Seed app niche or problem phrase"),
    country: str = typer.Option("us", "--country", "-c", help="2-letter store country code"),
    platform: list[str] | None = typer.Option(
        None,
        "--platform",
        "-p",
        help="Platforms to search: ios, android (repeatable or comma-separated)",
    ),
    source: list[str] | None = typer.Option(
        None,
        "--source",
        "-s",
        help="Community sources: reddit, hackernews, stackexchange (repeatable or comma-separated)",
    ),
    subreddit: list[str] | None = typer.Option(
        None,
        "--subreddit",
        help="Specific subreddits to target (repeatable or comma-separated)",
    ),
    max_keywords: int = typer.Option(8, "--max-keywords", help="Maximum expanded keywords"),
    max_apps_per_keyword: int = typer.Option(
        6, "--max-apps-per-keyword", help="Max apps per keyword per platform"
    ),
    max_apps_for_reviews: int = typer.Option(
        5, "--max-apps-for-reviews", help="Max apps to enrich with 1★–3★ reviews"
    ),
    llm: bool = typer.Option(False, "--llm/--no-llm", help="Optional external LLM API synthesis (default: heuristic/Antigravity)"),
    export: str = typer.Option("none", "--export", help="Auto-export after completion: none|md|csv|ai-pack|both|all"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Run full cross-platform ASO, review mining, community crawl, and pain synthesis."""
    export_fmt = export.lower().strip()
    if export_fmt not in ALLOWED_EXPORTS:
        raise typer.BadParameter(f"Invalid --export {export!r}. Allowed: {', '.join(ALLOWED_EXPORTS)}")

    platforms = cast(
        list[Platform],
        _parse_multi_option(platform, allowed=ALLOWED_PLATFORMS, default=list(ALLOWED_PLATFORMS)),
    )
    sources = cast(
        list[CommunitySource],
        _parse_multi_option(source, allowed=ALLOWED_SOURCES, default=list(ALLOWED_SOURCES)),
    )
    subreddits = _parse_multi_option(subreddit, allowed=None, default=[], lowercase=False)

    settings, db = _load_settings_and_db(db_path)

    with console.status(f"[bold cyan]Running PakTool research for '{seed_query}'...[/bold cyan]"):
        run_id = asyncio.run(
            run_research_pipeline(
                seed_query=seed_query,
                db=db,
                settings=settings,
                country=country.lower().strip() or settings.default_country,
                platforms=platforms,
                sources=sources,
                subreddits=subreddits,
                max_keywords=max_keywords,
                max_apps_per_keyword=max_apps_per_keyword,
                max_apps_for_reviews=max_apps_for_reviews,
                use_llm=llm,
            )
        )

    _render_run_results(db, run_id)
    run = db.get_run(run_id)
    if run and run.status == "failed":
        console.print(f"[red]Run failed:[/red] {run.error_message}")
        raise typer.Exit(code=1)

    exported = _handle_export(db, run_id, export_fmt)
    for path in exported:
        console.print(f"[green]Exported:[/green] {path}")


@app.command("scan-charts")
def scan_charts(
    category: str = typer.Option("productivity", "--category", help="iOS genre/category name"),
    chart: str = typer.Option("topgrossing", "--chart", help="Chart feed: topgrossing|topfree|toppaid"),
    country: str = typer.Option("us", "--country", "-c", help="2-letter store country code"),
    limit: int = typer.Option(25, "--limit", help="Maximum chart entries"),
    max_apps_for_reviews: int = typer.Option(
        6, "--max-apps-for-reviews", help="Max vulnerable chart apps to enrich with 1★–3★ reviews"
    ),
    llm: bool = typer.Option(False, "--llm/--no-llm", help="Optional external LLM API synthesis (default: heuristic/Antigravity)"),
    export: str = typer.Option("none", "--export", help="Auto-export after completion: none|md|csv|ai-pack|both|all"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Scan App Store Top Charts to uncover vulnerable high-revenue apps and pain points."""
    chart_norm = chart.lower().strip()
    if chart_norm not in ALLOWED_CHARTS:
        raise typer.BadParameter(f"Invalid --chart {chart!r}. Allowed: {', '.join(ALLOWED_CHARTS)}")
    export_fmt = export.lower().strip()
    if export_fmt not in ALLOWED_EXPORTS:
        raise typer.BadParameter(f"Invalid --export {export!r}. Allowed: {', '.join(ALLOWED_EXPORTS)}")

    settings, db = _load_settings_and_db(db_path)

    with console.status(f"[bold cyan]Scanning {chart_norm} charts for '{category}'...[/bold cyan]"):
        run_id = asyncio.run(
            run_chart_scan_pipeline(
                category=category,
                chart=cast(Literal["topgrossing", "topfree", "toppaid"], chart_norm),
                db=db,
                settings=settings,
                country=country.lower().strip() or settings.default_country,
                limit=limit,
                max_apps_for_reviews=max_apps_for_reviews,
                use_llm=llm,
            )
        )

    _render_run_results(db, run_id)
    run = db.get_run(run_id)
    if run and run.status == "failed":
        console.print(f"[red]Chart scan failed:[/red] {run.error_message}")
        raise typer.Exit(code=1)

    exported = _handle_export(db, run_id, export_fmt)
    for path in exported:
        console.print(f"[green]Exported:[/green] {path}")


@app.command()
def analyze(
    run_id: int = typer.Argument(..., help="Existing research run ID"),
    llm: bool = typer.Option(False, "--llm/--no-llm", help="Use external LLM API if configured, else heuristic"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Re-run pain-point clustering on stored data for an existing run."""
    settings, db = _load_settings_and_db(db_path)
    run = db.get_run(run_id)
    if run is None:
        console.print(f"[red]Run {run_id} not found.[/red]")
        raise typer.Exit(code=1)

    keywords = db.get_keywords(run_id)
    apps = db.get_apps(run_id)
    reviews = db.get_reviews(run_id, max_rating=5)
    posts = db.get_community_posts(run_id)

    with console.status(f"[bold cyan]Re-analyzing pain clusters for run #{run_id}...[/bold cyan]"):
        clusters = asyncio.run(
            analyze_pain_points(
                seed_query=run.seed_query,
                keywords=keywords,
                apps=apps,
                reviews=reviews,
                posts=posts,
                settings=settings,
                use_llm=llm,
            )
        )
        db.replace_pain_clusters(run_id, clusters)

    console.print(f"[green]Updated {len(clusters)} pain clusters for run #{run_id}.[/green]")
    _render_run_results(db, run_id)


@app.command("export")
def export_cmd(
    run_id: int = typer.Argument(..., help="Research run ID to export"),
    format: str = typer.Option("md", "--format", "-f", help="Export format: md|csv|ai-pack|both|all"),
    out: str | None = typer.Option(None, "--out", "-o", help="Output file path (md/ai-pack) or directory (csv/both/all)"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Export stored research run results to Markdown, CSV, and/or Antigravity AI Pack."""
    fmt = format.lower().strip()
    if fmt not in ("md", "csv", "ai-pack", "both", "all"):
        raise typer.BadParameter("Invalid --format. Allowed: md, csv, ai-pack, both, all")

    _, db = _load_settings_and_db(db_path)
    run = db.get_run(run_id)
    if run is None:
        console.print(f"[red]Run {run_id} not found.[/red]")
        raise typer.Exit(code=1)

    written = _handle_export(db, run_id, fmt, out=out)
    for path in written:
        console.print(f"[green]Exported:[/green] {path}")


@app.command("ai-pack")
def ai_pack_cmd(
    run_id: int = typer.Argument(..., help="Research run ID to package for Antigravity"),
    out: str | None = typer.Option(None, "--out", "-o", help="Optional output Markdown path"),
    max_reviews: int = typer.Option(50, "--max-reviews", help="Max 1★–3★ reviews to include"),
    max_posts: int = typer.Option(50, "--max-posts", help="Max community pain posts to include"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Export a zero-API-key prompt + raw evidence Markdown pack for Antigravity."""
    _, db = _load_settings_and_db(db_path)
    run = db.get_run(run_id)
    if run is None:
        console.print(f"[red]Run {run_id} not found.[/red]")
        raise typer.Exit(code=1)

    pack_path = export_ai_pack(
        db,
        run_id,
        output_path=out,
        max_reviews=max_reviews,
        max_posts=max_posts,
    )
    console.print(f"[green]Antigravity AI Pack exported:[/green] {pack_path}")
    console.print(
        f"[cyan]Next:[/cyan] Ask Antigravity to analyze [bold]{pack_path}[/bold] "
        f"(and optionally run [bold]paktool import-clusters {run_id} clusters.json[/bold])."
    )


@app.command("import-clusters")
def import_clusters_cmd(
    run_id: int = typer.Argument(..., help="Research run ID to attach synthesized clusters to"),
    json_file: Path = typer.Argument(..., exists=True, dir_okay=False, readable=True, help="JSON file of pain clusters"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Import Antigravity-synthesized PainCluster JSON back into SQLite & the dashboard."""
    _, db = _load_settings_and_db(db_path)
    try:
        clusters = import_pain_clusters_json(db, run_id, json_file)
    except Exception as exc:
        console.print(f"[red]Import failed:[/red] {exc}")
        raise typer.Exit(code=1) from exc

    console.print(f"[green]Imported {len(clusters)} Antigravity pain cluster(s) into run #{run_id}.[/green]")
    _render_run_results(db, run_id)


@app.command("list-runs")
def list_runs(
    limit: int = typer.Option(20, "--limit", "-n", help="Number of recent runs to list"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """List saved research runs in SQLite."""
    _, db = _load_settings_and_db(db_path)
    runs = db.list_runs(limit=limit)
    if not runs:
        console.print("[yellow]No research runs found.[/yellow]")
        return

    table = Table(title="Saved PakTool Research Runs", box=box.ROUNDED)
    table.add_column("ID", justify="right", style="cyan", no_wrap=True)
    table.add_column("Seed Query", style="bold", min_width=16)
    table.add_column("CC", width=4, no_wrap=True)
    table.add_column("Status", width=9, no_wrap=True)
    table.add_column("KW", justify="right", no_wrap=True)
    table.add_column("Apps", justify="right", no_wrap=True)
    table.add_column("Rev", justify="right", no_wrap=True)
    table.add_column("Post", justify="right", no_wrap=True)
    table.add_column("Clus", justify="right", no_wrap=True)
    table.add_column("Created", style="dim", no_wrap=True)

    for run in runs:
        assert run.id is not None
        summary = db.get_run_summary(run.id)
        status_style = (
            "[green]completed[/green]"
            if run.status == "completed"
            else ("[red]failed[/red]" if run.status == "failed" else f"[yellow]{run.status}[/yellow]")
        )
        table.add_row(
            str(run.id),
            Text(run.seed_query),
            escape(run.country.upper()),
            status_style,
            str(summary["keywords"]),
            str(summary["ios_apps"] + summary["android_apps"]),
            str(summary["reviews"]),
            str(summary["community_posts"]),
            str(summary["pain_clusters"]),
            run.created_at[:10],
        )
    console.print(table)


@app.command()
def serve(
    host: str = typer.Option("127.0.0.1", "--host", help="Bind host"),
    port: int = typer.Option(8000, "--port", help="Bind port"),
    reload: bool = typer.Option(False, "--reload", help="Enable auto-reload"),
    db_path: str | None = typer.Option(None, "--db", help="Override SQLite database path"),
) -> None:
    """Start the PakTool FastAPI web dashboard."""
    if db_path:
        os.environ["DB_PATH"] = db_path
    console.print(f"[bold cyan]Starting PakTool dashboard at http://{host}:{port}[/bold cyan]")
    uvicorn.run("paktool.web.app:app", host=host, port=port, reload=reload)


__all__ = ["app"]
