"""Markdown and CSV exporters for PakTool research runs."""

from __future__ import annotations

import csv
import json
import re
from pathlib import Path
from typing import Any, Literal

from paktool.config import get_settings
from paktool.db import Database
from paktool.models import (
    AppRecord,
    AppReview,
    CommunityPost,
    KeywordOpportunity,
    PainCluster,
)


def _slugify(value: str, max_len: int = 40) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", value.lower()).strip("-")
    return (slug[:max_len].strip("-")) or "research"


def _escape_md_cell(value: Any) -> str:
    text = str(value if value is not None else "")
    return re.sub(r"\s+", " ", text).replace("|", "\\|").strip()


def _truncate(text: str, max_len: int = 260) -> str:
    cleaned = re.sub(r"\s+", " ", (text or "").strip())
    if len(cleaned) <= max_len:
        return cleaned
    return cleaned[: max_len - 1].rstrip() + "…"


def _format_monetization(app_rec: AppRecord, iap_max_len: int = 40) -> str:
    monetization = [
        f"{app_rec.price:.2f} {app_rec.currency}" if app_rec.price > 0 else "Free"
    ]
    if app_rec.has_iap:
        monetization.append(
            f"IAP ({_truncate(app_rec.iap_summary, iap_max_len)})"
            if app_rec.iap_summary
            else "IAP"
        )
    return ", ".join(monetization)


def _rank_apps(apps: list[AppRecord], limit: int = 25) -> list[AppRecord]:
    return sorted(
        apps,
        key=lambda a: (
            1 if (a.has_iap or a.price > 0) else 0,
            a.weakness_score,
            -a.rating,
        ),
        reverse=True,
    )[:limit]


def export_run_markdown(
    db: Database,
    run_id: int,
    output_path: str | Path | None = None,
) -> Path:
    """Export a complete Markdown research report for ``run_id`` and return its path."""
    run = db.get_run(run_id)
    if run is None:
        raise ValueError(f"Research run {run_id} not found")

    if output_path is None:
        settings = get_settings()
        target_path = (
            Path(settings.export_dir)
            / f"run_{run_id}_{_slugify(run.seed_query)}.md"
        )
    else:
        target_path = Path(output_path)

    target_path.parent.mkdir(parents=True, exist_ok=True)

    summary = db.get_run_summary(run_id)
    clusters = db.get_pain_clusters(run_id)
    keywords = db.get_keywords(run_id, limit=100)
    apps = db.get_apps(run_id, limit=100)
    low_reviews = db.get_reviews(run_id, max_rating=3, limit=50)
    all_posts = db.get_community_posts(run_id, limit=100)
    unsolved_posts = [p for p in all_posts if p.is_unsolved_request]
    top_posts = unsolved_posts[:20] if unsolved_posts else all_posts[:20]

    lines: list[str] = []
    lines.append(f"# PakTool Niche & Pain-Point Report: {run.seed_query}")
    lines.append("")
    lines.append("## 1. Overview")
    lines.append("")
    lines.append(f"- **Run ID:** `{run_id}`")
    lines.append(f"- **Seed Query:** `{run.seed_query}`")
    lines.append(f"- **Country:** `{run.country}`")
    lines.append(f"- **Platforms:** {', '.join(run.platforms) if run.platforms else 'none'}")
    lines.append(f"- **Community Sources:** {', '.join(run.sources) if run.sources else 'none'}")
    lines.append(f"- **Status:** `{run.status}` ({run.progress_message or 'no message'})")
    lines.append(f"- **Created At:** `{run.created_at}`")
    if run.completed_at:
        lines.append(f"- **Completed At:** `{run.completed_at}`")
    lines.append(
        "- **Collected Artifacts:** "
        f"{summary['keywords']} keywords | "
        f"{summary['ios_apps']} iOS apps, {summary['android_apps']} Android apps | "
        f"{summary['reviews']} reviews ({summary['low_star_reviews']} 1★–3★) | "
        f"{summary['community_posts']} community posts ({summary['unsolved_posts']} unsolved requests) | "
        f"{summary['pain_clusters']} pain clusters"
    )
    lines.append("")

    # 2. Top Pain Clusters & App Ideas
    lines.append("## 2. Top Pain Clusters & App Ideas")
    lines.append("")
    if clusters:
        for idx, cluster in enumerate(clusters, start=1):
            lines.append(f"### {idx}. {cluster.title}")
            lines.append("")
            lines.append(
                f"- **Opportunity Score:** `{cluster.opportunity_score:.1f}/100` | "
                f"**Severity:** `{cluster.severity_score:.1f}/100` | "
                f"**Willingness to Pay:** `{cluster.willingness_to_pay_score:.1f}/100` | "
                f"**Mentions:** `{cluster.mention_count}` | "
                f"**Method:** `{cluster.generated_by}`"
            )
            if cluster.target_audience:
                lines.append(f"- **Target Audience:** {cluster.target_audience}")
            lines.append(f"- **Problem Summary:** {cluster.problem_summary}")
            lines.append(f"- **Unsolved Gap:** {cluster.unsolved_gap}")
            if cluster.suggested_mvp:
                lines.append(f"- **Suggested MVP:** {cluster.suggested_mvp}")
            if cluster.evidence:
                lines.append("- **Evidence:**")
                for ev in cluster.evidence:
                    src = ev.get("source", "source")
                    author = ev.get("author", "user")
                    score = ev.get("rating_or_score", "")
                    quote = _truncate(ev.get("quote", ""), max_len=240)
                    url = ev.get("url", "")
                    meta = f"{src} — {author}" + (f" ({score})" if score else "")
                    if url:
                        lines.append(f"  - [{meta}]({url}): \"{quote}\"")
                    else:
                        lines.append(f"  - **{meta}**: \"{quote}\"")
            lines.append("")
    else:
        lines.append("_No pain clusters generated for this run yet._")
        lines.append("")

    # 3. Top Keyword & ASO Gaps
    lines.append("## 3. Top Keyword & ASO Gaps")
    lines.append("")
    if keywords:
        lines.append(
            "| Keyword | Source | iOS | Android | Avg Rating | Stale | Low-Rated | Monetized | Opp Score | Notes |"
        )
        lines.append("|---|---|---:|---:|---:|---:|---:|---:|---:|---|")
        for kw in keywords[:30]:
            lines.append(
                "| "
                + " | ".join(
                    [
                        _escape_md_cell(kw.keyword),
                        _escape_md_cell(kw.source),
                        str(kw.ios_app_count),
                        str(kw.android_app_count),
                        f"{kw.avg_top_rating:.2f}",
                        str(kw.stale_app_count),
                        str(kw.low_rating_app_count),
                        str(kw.monetized_app_count),
                        f"{kw.opportunity_score:.1f}",
                        _escape_md_cell(_truncate(kw.notes, 90)),
                    ]
                )
                + " |"
            )
        lines.append("")
    else:
        lines.append("_No keyword data collected._")
        lines.append("")

    # 4. Weakest Monetized Apps
    lines.append("## 4. Weakest Monetized Apps")
    lines.append("")
    if apps:
        ranked_apps = _rank_apps(apps, limit=25)
        lines.append(
            "| Platform | App | Rating | Ratings | Price / IAP | Last Updated | Weakness | Link |"
        )
        lines.append("|---|---|---:|---:|---|---|---:|---|")
        for app_rec in ranked_apps:
            link_md = f"[Store]({app_rec.url})" if app_rec.url else "-"
            lines.append(
                "| "
                + " | ".join(
                    [
                        app_rec.platform,
                        _escape_md_cell(app_rec.name),
                        f"{app_rec.rating:.2f}",
                        str(app_rec.rating_count),
                        _escape_md_cell(_format_monetization(app_rec, 40)),
                        _escape_md_cell(app_rec.last_updated or "unknown"),
                        f"{app_rec.weakness_score:.1f}",
                        link_md,
                    ]
                )
                + " |"
            )
        lines.append("")
    else:
        lines.append("_No competitor apps collected._")
        lines.append("")

    # 5. Top Unsolved Community Pain Posts
    lines.append("## 5. Top Unsolved Community Pain Posts")
    lines.append("")
    if top_posts:
        for post in top_posts:
            tag_str = ", ".join(post.pain_tags) if post.pain_tags else "general"
            badge = "[UNSOLVED REQUEST] " if post.is_unsolved_request else ""
            title_link = (
                f"[{_escape_md_cell(post.title)}]({post.url})"
                if post.url
                else _escape_md_cell(post.title)
            )
            lines.append(
                f"- **{badge}{title_link}** (`{post.source}:{post.community}` | "
                f"pain `{post.pain_score:.0f}` | score `{post.score}`, comments `{post.num_comments}` | tags: `{tag_str}`)"
            )
            if post.body:
                lines.append(f"  > {_truncate(post.body, 220)}")
        lines.append("")
    else:
        lines.append("_No community pain posts collected._")
        lines.append("")

    # 6. Sample 1★–3★ Store Reviews
    lines.append("## 6. Sample 1★–3★ Store Reviews")
    lines.append("")
    if low_reviews:
        for rev in low_reviews[:25]:
            tags_str = ", ".join(rev.pain_tags) if rev.pain_tags else "none"
            app_label = rev.app_name or rev.app_store_id
            header = f"{rev.rating}★ on **{app_label}** (`{rev.platform}`)"
            lines.append(
                f"- {header} — pain `{rev.pain_score:.0f}` | tags: `{tags_str}` | by `{rev.author or 'Anonymous'}`"
            )
            title_part = _truncate(rev.title, 80) if rev.title.strip() else ""
            body_part = _truncate(rev.body, 240)
            if title_part:
                lines.append(f"  > **{title_part}**: {body_part}")
            else:
                lines.append(f"  > {body_part}")
        lines.append("")
    else:
        lines.append("_No 1★–3★ store reviews collected._")
        lines.append("")

    target_path.write_text("\n".join(lines), encoding="utf-8")
    return target_path


def _write_csv_file(
    path: Path,
    fieldnames: list[str],
    rows: list[dict[str, Any]],
) -> Path:
    with path.open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        for row in rows:
            serialized: dict[str, Any] = {}
            for key in fieldnames:
                val = row.get(key)
                if isinstance(val, (list, dict)):
                    serialized[key] = json.dumps(val, ensure_ascii=False)
                else:
                    serialized[key] = val
            writer.writerow(serialized)
    return path


def export_run_csv(
    db: Database,
    run_id: int,
    output_dir: str | Path | None = None,
) -> list[Path]:
    """Export keywords, apps, reviews, community_posts, and pain_clusters as CSV files."""
    run = db.get_run(run_id)
    if run is None:
        raise ValueError(f"Research run {run_id} not found")

    if output_dir is None:
        settings = get_settings()
        target_dir = (
            Path(settings.export_dir)
            / f"run_{run_id}_{_slugify(run.seed_query)}"
        )
    else:
        target_dir = Path(output_dir)

    target_dir.mkdir(parents=True, exist_ok=True)

    keywords = db.get_keywords(run_id, limit=5000)
    apps = db.get_apps(run_id, limit=5000)
    reviews = db.get_reviews(run_id, max_rating=5, limit=5000)
    posts = db.get_community_posts(run_id, limit=5000)
    clusters = db.get_pain_clusters(run_id)

    files: list[Path] = []
    files.append(
        _write_csv_file(
            target_dir / "keywords.csv",
            list(KeywordOpportunity.model_fields.keys()),
            [item.model_dump() for item in keywords],
        )
    )
    files.append(
        _write_csv_file(
            target_dir / "apps.csv",
            list(AppRecord.model_fields.keys()),
            [item.model_dump() for item in apps],
        )
    )
    files.append(
        _write_csv_file(
            target_dir / "reviews.csv",
            list(AppReview.model_fields.keys()),
            [item.model_dump() for item in reviews],
        )
    )
    files.append(
        _write_csv_file(
            target_dir / "community_posts.csv",
            list(CommunityPost.model_fields.keys()),
            [item.model_dump() for item in posts],
        )
    )
    files.append(
        _write_csv_file(
            target_dir / "pain_clusters.csv",
            list(PainCluster.model_fields.keys()),
            [item.model_dump() for item in clusters],
        )
    )
    return files


def _clamp_score(value: Any, default: float = 50.0) -> float:
    try:
        num = float(value)
    except (TypeError, ValueError):
        return default
    return round(max(0.0, min(100.0, num)), 1)


def export_ai_pack(
    db: Database,
    run_id: int,
    output_path: str | Path | None = None,
    max_reviews: int = 50,
    max_posts: int = 50,
) -> Path:
    """Export a zero-API-key Antigravity prompt + evidence pack for ``run_id``."""
    run = db.get_run(run_id)
    if run is None:
        raise ValueError(f"Research run {run_id} not found")

    if output_path is None:
        settings = get_settings()
        target_path = (
            Path(settings.export_dir)
            / f"run_{run_id}_{_slugify(run.seed_query)}_ai_pack.md"
        )
    else:
        target_path = Path(output_path)

    target_path.parent.mkdir(parents=True, exist_ok=True)

    summary = db.get_run_summary(run_id)
    keywords = db.get_keywords(run_id, limit=100)
    apps = db.get_apps(run_id, limit=100)
    low_reviews = sorted(
        db.get_reviews(run_id, max_rating=3, limit=max(100, max_reviews)),
        key=lambda r: (r.pain_score, -r.rating),
        reverse=True,
    )[:max_reviews]
    all_posts = db.get_community_posts(run_id, limit=max(150, max_posts))
    ranked_posts = sorted(
        all_posts,
        key=lambda p: (1 if p.is_unsolved_request else 0, p.pain_score, p.score + p.num_comments),
        reverse=True,
    )[:max_posts]

    lines: list[str] = [
        f"# Antigravity AI Pack — Run #{run_id}: {run.seed_query}",
        "",
        "## 0. Antigravity Analysis Prompt (Copy/Drop this file into Antigravity)",
        "",
        f"Bạn là chuyên gia nghiên cứu sản phẩm & chiến lược ASO cho app iOS/Android. Hãy đọc toàn bộ dữ liệu thực tế thu thập được bên dưới cho chủ đề **`{run.seed_query}`** (`{run.country.upper()}`) và phân tích giúp tôi:",
        "",
        "1. **Lọc nhiễu:** Loại bỏ các bài viết không liên quan trực tiếp đến nhu cầu làm mobile app (vd: tuyển dụng, tool dev thuần backend, tin tức chung chung).",
        "2. **Tổng hợp 5–8 Pain Cluster ROI cao nhất:** Tìm ra các vấn đề user thực sự đau đầu, lặp đi lặp lại trong review 1★–3★ và các bài hỏi *\"is there an app...\"* / *\"alternative to...\"* nhưng đối thủ chưa giải quyết gọn.",
        "3. **Trích dẫn bằng chứng thật:** Ghi rõ quote nguyên văn + link nguồn cho từng vấn đề.",
        "4. **Đánh giá khả năng trả tiền (Willingness to Pay) & lỗ hổng đối thủ:** Chỉ rõ đối thủ đang định giá/làm UX sai ở đâu (subscription quá đắt, ép login, crash, thiếu tính năng X...).",
        "5. **Đề xuất MVP gọn trong 2–4 tuần + góc đánh ASO / TikTok / Reddit:** Nêu rõ tính năng cốt lõi cần làm trước, từ khóa ngách nên nhắm và mô hình giá hợp lý.",
        "",
        "*(Tùy chọn — lưu kết quả ngược lại Dashboard)*: Nếu tôi muốn đẩy các cụm phân tích của bạn lên giao diện web PakTool, hãy xuất thêm một file JSON theo đúng schema bên dưới để mình chạy `.venv/bin/paktool import-clusters "
        f"{run_id} clusters.json`:",
        "",
        "```json",
        "[",
        "  {",
        '    "title": "Short specific pain-point niche title",',
        '    "problem_summary": "Concrete user struggle backed by evidence",',
        '    "unsolved_gap": "Why current iOS/Android apps fail to solve this",',
        '    "target_audience": "Specific user segment",',
        '    "severity_score": 85,',
        '    "willingness_to_pay_score": 80,',
        '    "opportunity_score": 84,',
        '    "mention_count": 7,',
        '    "suggested_mvp": "Focused 2-week MVP + monetization model",',
        '    "evidence": [',
        "      {",
        '        "source": "reddit:RepairShopOwners",',
        '        "author": "username",',
        '        "rating_or_score": "score 12 / 1★",',
        '        "quote": "Exact short quote from dataset",',
        '        "url": "https://..."',
        "      }",
        "    ]",
        "  }",
        "]",
        "```",
        "",
        "---",
        "",
        "## 1. Run Summary & Keyword / ASO Gaps",
        "",
        f"- **Run ID:** `{run_id}` | **Seed:** `{run.seed_query}` | **Country:** `{run.country}` | **Platforms:** {', '.join(run.platforms) or 'none'} | **Sources:** {', '.join(run.sources) or 'none'}",
        f"- **Collected:** {summary['keywords']} keywords | {summary['ios_apps']} iOS / {summary['android_apps']} Android apps | {summary['low_star_reviews']} 1★–3★ reviews (of {summary['reviews']}) | {summary['community_posts']} community posts ({summary['unsolved_posts']} unsolved)",
        "",
    ]

    if keywords:
        lines.extend(
            [
                "| Keyword | Source | iOS | Android | Avg ★ | Stale (>1y) | Low (<4.2★) | Monetized | Opp Score | Notes |",
                "|---|---|---:|---:|---:|---:|---:|---:|---:|---|",
            ]
        )
        for kw in keywords[:40]:
            lines.append(
                "| "
                + " | ".join(
                    [
                        _escape_md_cell(kw.keyword),
                        _escape_md_cell(kw.source),
                        str(kw.ios_app_count),
                        str(kw.android_app_count),
                        f"{kw.avg_top_rating:.2f}",
                        str(kw.stale_app_count),
                        str(kw.low_rating_app_count),
                        str(kw.monetized_app_count),
                        f"{kw.opportunity_score:.1f}",
                        _escape_md_cell(_truncate(kw.notes, 90)),
                    ]
                )
                + " |"
            )
        lines.append("")
    else:
        lines.extend(["_No keywords collected._", ""])

    lines.extend(["## 2. Competitors & Monetization (IAP / Pricing)", ""])
    if apps:
        lines.extend(
            [
                "| Platform | App | Rating | Ratings | Price / IAP | Last Updated | Weakness | URL |",
                "|---|---|---:|---:|---|---|---:|---|",
            ]
        )
        for app_rec in _rank_apps(apps, limit=30):
            lines.append(
                "| "
                + " | ".join(
                    [
                        app_rec.platform,
                        _escape_md_cell(app_rec.name),
                        f"{app_rec.rating:.2f}",
                        str(app_rec.rating_count),
                        _escape_md_cell(_format_monetization(app_rec, 80)),
                        _escape_md_cell(app_rec.last_updated or "unknown"),
                        f"{app_rec.weakness_score:.1f}",
                        app_rec.url or "-",
                    ]
                )
                + " |"
            )
        lines.append("")
    else:
        lines.extend(["_No competitor apps collected._", ""])

    lines.extend([f"## 3. Top {len(low_reviews)} Store Reviews (1★–3★)", ""])
    if low_reviews:
        for rev in low_reviews:
            tags_str = ", ".join(rev.pain_tags) if rev.pain_tags else "none"
            app_label = rev.app_name or rev.app_store_id
            lines.append(
                f"- **{rev.rating}★ on {app_label}** (`{rev.platform}` | pain `{rev.pain_score:.0f}` | tags: `{tags_str}` | by `{rev.author or 'Anonymous'}`)"
            )
            body_part = _truncate(rev.body, 500)
            if rev.title.strip():
                lines.append(f"  > **{_truncate(rev.title, 100)}**: {body_part}")
            else:
                lines.append(f"  > {body_part}")
        lines.append("")
    else:
        lines.extend(["_No 1★–3★ store reviews collected._", ""])

    lines.extend([f"## 4. Top {len(ranked_posts)} Community Pain Posts (Reddit / HN / StackExchange)", ""])
    if ranked_posts:
        for post in ranked_posts:
            tags_str = ", ".join(post.pain_tags) if post.pain_tags else "general"
            badge = "[UNSOLVED] " if post.is_unsolved_request else ""
            lines.append(
                f"- **{badge}{_escape_md_cell(post.title)}** (`{post.source}:{post.community}` | pain `{post.pain_score:.0f}` | score `{post.score}`, comments `{post.num_comments}` | tags: `{tags_str}` | {post.url or 'no-url'})"
            )
            if post.body.strip():
                lines.append(f"  > {_truncate(post.body, 500)}")
        lines.append("")
    else:
        lines.extend(["_No community posts collected._", ""])

    target_path.write_text("\n".join(lines), encoding="utf-8")
    return target_path


def parse_pain_clusters_payload(
    payload: Any,
    default_source: Literal["llm", "heuristic", "antigravity"] = "antigravity",
) -> list[PainCluster]:
    """Validate and coerce a JSON payload (list or ``{'clusters': [...]}``) into PainClusters."""
    if isinstance(payload, dict):
        items = payload.get("clusters", [])
    elif isinstance(payload, list):
        items = payload
    else:
        raise ValueError("Payload must be a JSON array or an object with a 'clusters' array.")

    if not isinstance(items, list):
        raise ValueError("'clusters' field must be a JSON array.")

    clusters: list[PainCluster] = []
    for raw in items:
        if not isinstance(raw, dict):
            continue
        title = str(raw.get("title") or "").strip()
        problem_summary = str(raw.get("problem_summary") or "").strip()
        unsolved_gap = str(raw.get("unsolved_gap") or "").strip()
        if not title or not problem_summary:
            continue
        if not unsolved_gap:
            unsolved_gap = problem_summary

        raw_evidence = raw.get("evidence") or []
        clean_evidence: list[dict[str, str]] = []
        if isinstance(raw_evidence, list):
            for ev in raw_evidence[:6]:
                if not isinstance(ev, dict):
                    continue
                clean_evidence.append(
                    {
                        "source": str(ev.get("source") or "source"),
                        "author": str(ev.get("author") or "user"),
                        "rating_or_score": str(ev.get("rating_or_score") or ""),
                        "quote": str(ev.get("quote") or ""),
                        "url": str(ev.get("url") or ""),
                    }
                )

        gen_by = str(raw.get("generated_by") or default_source).strip().lower()
        if gen_by not in ("llm", "heuristic", "antigravity"):
            gen_by = default_source

        try:
            mentions = max(1, int(raw.get("mention_count") or 1))
        except (TypeError, ValueError):
            mentions = 1

        clusters.append(
            PainCluster(
                title=title[:140],
                problem_summary=problem_summary,
                unsolved_gap=unsolved_gap,
                target_audience=str(raw.get("target_audience") or ""),
                severity_score=_clamp_score(raw.get("severity_score"), 50.0),
                willingness_to_pay_score=_clamp_score(
                    raw.get("willingness_to_pay_score"), 50.0
                ),
                opportunity_score=_clamp_score(raw.get("opportunity_score"), 50.0),
                mention_count=mentions,
                suggested_mvp=str(raw.get("suggested_mvp") or ""),
                evidence=clean_evidence,
                generated_by=gen_by,  # type: ignore[arg-type]
            )
        )

    if not clusters:
        raise ValueError("No valid pain clusters found in JSON payload.")

    return sorted(
        clusters,
        key=lambda c: (c.opportunity_score, c.severity_score, c.mention_count),
        reverse=True,
    )


def import_pain_clusters_json(
    db: Database,
    run_id: int,
    json_path: str | Path,
) -> list[PainCluster]:
    """Import Antigravity-synthesized PainCluster JSON into SQLite for ``run_id``."""
    run = db.get_run(run_id)
    if run is None:
        raise ValueError(f"Research run {run_id} not found")

    raw_text = Path(json_path).read_text(encoding="utf-8")
    payload = json.loads(raw_text)
    clusters = parse_pain_clusters_payload(payload, default_source="antigravity")
    db.replace_pain_clusters(run_id, clusters)
    return clusters


__all__ = [
    "export_run_markdown",
    "export_run_csv",
    "export_ai_pack",
    "parse_pain_clusters_payload",
    "import_pain_clusters_json",
]
