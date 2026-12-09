# PakTool — App Niche & Community Pain-Point Radar

PakTool is an automated research pipeline, CLI, and FastAPI web dashboard for discovering underserved mobile/SaaS niches, app store ASO keyword gaps, weak monetized competitors, 1★–3★ store complaints, and real unsolved user pain points across **App Store (iOS)**, **Google Play (Android)**, **Reddit**, **Hacker News**, and **StackExchange**.

Works **100% out of the box with zero API keys** — runs public store/community crawlers + built-in heuristic clustering locally, and exports a clean **Antigravity AI Pack** (`paktool ai-pack`) so you can run deep AI synthesis directly inside Antigravity (plus optional `import-clusters` back to the dashboard).

---

## Quy trình Zero-API + Antigravity (Khuyên dùng)

Không cần bất kỳ API key nào:

1. **Cào dữ liệu ngách & nỗi đau** (từ khóa ASO, app iOS/Android, review 1★–3★, Reddit/HN/StackExchange):
   ```bash
   .venv/bin/paktool research "invoice maker" --export ai-pack
   ```
   *(Hoặc chạy quét Top Chart theo danh mục: `.venv/bin/paktool scan-charts --category productivity --export ai-pack`)*
2. **Phân tích bằng AI trực tiếp trong Antigravity:**
   Mở hoặc gửi file `data/exports/run_<id>_<slug>_ai_pack.md` vừa tạo vào Antigravity và bảo phân tích — file đã đóng gói sẵn prompt chuẩn + bảng ASO/IAP + top review 1★–3★ + top bài cộng đồng chưa có lời giải.
3. **Đưa kết quả phân tích của Antigravity lên Web Dashboard (tùy chọn):**
   ```bash
   .venv/bin/paktool import-clusters <run_id> clusters.json
   .venv/bin/paktool serve --host 127.0.0.1 --port 8000
   ```

---

## Tính năng chính / Key Features

- **ASO & Keyword Opportunity Radar**: Expands seed ideas via Apple Search Hints & Google Suggest pain templates, checks iOS & Android competition, detects stale/low-rating/monetized top apps, and scores niche opportunities (`0–100`).
- **iOS & Android Store Gap Analysis**: Inspects competitor ratings, review counts, update staleness, pricing/IAP signals, and extracts 1★–3★ complaints directly from App Store & Google Play.
- **Community Pain Crawler**: Searches Reddit (zero-config PullPush & Arctic Shift, or OAuth2 if configured), Hacker News (Algolia), and StackExchange (`softwarerecs`, `apple`, `android`) for `"is there an app..."` / `"wish there was..."` / `"alternative to..."` signals.
- **Zero-Key Clustering + Antigravity AI Pack**: Built-in heuristic clusterer plus one-click `ai-pack` Markdown export & `import-clusters` JSON round-trip.
- **CLI + Web Dashboard + Markdown/CSV Export**: Run research from terminal (`paktool`) or launch the interactive FastAPI dashboard (`paktool serve`).

---

## Cài đặt / Setup

Requires **Python >= 3.11**.

```bash
python3 -m venv .venv
.venv/bin/pip install -e ".[dev]"
```

Optional: copy `.env.example` to `.env` if you want to customize storage paths or add optional API keys:

```bash
cp .env.example .env
```

---

## Cấu hình tùy chọn (Optional `.env`)

PakTool chạy mặc định với `LLM_PROVIDER=none` (không cần API key). File `.env` chỉ cần dùng nếu bạn muốn đổi đường dẫn DB/export hoặc thêm Reddit OAuth2 (`REDDIT_CLIENT_ID` / `REDDIT_CLIENT_SECRET`):

| Variable | Purpose | Default |
|---|---|---|
| `LLM_PROVIDER` | `none` (default), `auto`, `gemini`, or `openai` | `none` |
| `REDDIT_CLIENT_ID` | Optional Reddit OAuth2 app client ID | unset |
| `REDDIT_CLIENT_SECRET` | Optional Reddit OAuth2 app secret | unset |
| `REDDIT_USER_AGENT` | User-Agent sent to Reddit API | `linux:paktool:v0.1 (niche-research)` |
| `DB_PATH` | SQLite database file path | `data/niche_radar.db` |
| `EXPORT_DIR` | Directory for exported Markdown/CSV/AI-Pack reports | `data/exports` |

---

## Sử dụng CLI / CLI Commands

Use `.venv/bin/paktool` (or activate `.venv/bin/activate` first):

### 1. Run Niche & Pain-Point Research (`paktool research`)

```bash
.venv/bin/paktool research "invoice maker" \
  --country us \
  --platform ios --platform android \
  --source reddit --source hackernews --source stackexchange \
  --max-keywords 8 \
  --max-apps-per-keyword 6 \
  --max-apps-for-reviews 5 \
  --export ai-pack
```

Use `--subreddit smallbusiness --subreddit freelance` to target specific subreddits, and `--export md|csv|ai-pack|both|all` to choose export formats.

### 2. Scan App Store Top Charts (`paktool scan-charts`)

Find vulnerable high-demand or monetized apps in a store category:

```bash
.venv/bin/paktool scan-charts \
  --category productivity \
  --chart topgrossing \
  --country us \
  --limit 25 \
  --export ai-pack
```

### 3. Export Antigravity AI Pack & Import Clusters (`paktool ai-pack`, `paktool import-clusters`)

```bash
.venv/bin/paktool ai-pack 1
.venv/bin/paktool import-clusters 1 clusters.json
```

### 4. List, Re-analyze & Export Runs (`paktool list-runs`, `paktool analyze`, `paktool export`)

```bash
.venv/bin/paktool list-runs --limit 20
.venv/bin/paktool analyze 1
.venv/bin/paktool export 1 --format all
```

### 5. Launch the Web Dashboard (`paktool serve`)

```bash
.venv/bin/paktool serve --host 127.0.0.1 --port 8000
```

Then open `http://127.0.0.1:8000` in your browser to:
- Start new Niche Research runs or Category Chart Scans
- Watch live run progress & KPI metrics
- Browse **Pain Clusters & MVP Ideas**, **Keyword & ASO Gaps**, **Community Pain Radar** (with source filter & "Unsolved Requests Only" toggle), and **Competitors & 1★–3★ Reviews**
- Export Markdown or CSV reports directly from the UI

---

## Chạy kiểm thử / Running Tests

```bash
.venv/bin/pytest -v
```
