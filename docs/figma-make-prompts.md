# Bộ prompt Figma Make — PulseLog · ClosetCraft · Kanso (+ Landing page SEO)

> Prompt được viết bằng **tiếng Anh** vì Figma Make hiểu và giữ đúng layout tốt hơn. Phần giải thích viết bằng tiếng Việt.
> Màu, tab và tính năng lấy từ `docs/02-ux-and-architecture.md` của từng app, nên thiết kế sẽ khớp với code SwiftUI hiện có.

---

## 0. Cách dùng

1. **Mỗi app tạo 1 file Figma Make riêng.**
2. Dán **Prompt A (Master Context)** trước tiên. Prompt này dựng design system cùng tab bar, chưa vẽ màn hình nào cả.
3. Dán từng **Prompt màn hình** (B1, B2…). **Mỗi lần chỉ 1 màn hình**: Make làm 1 màn/lần thì chính xác hơn nhiều so với dán 10 màn một lúc.
4. Thiết kế lệch thì dùng **Prompt sửa lỗi** ở mục 5. Đừng viết lại cả prompt từ đầu.
5. Khi đã có đủ màn hình, chạy **Prompt Dark Mode** và **Prompt Vietnamese**, sau đó **App Store Screenshots**.
6. Landing page SEO (mục 4) tạo trong 1 file Make riêng, dùng chung cho cả studio.

**Mẹo:**
- Muốn sửa một phần thì chọn đúng phần tử đó trong preview (Point & Edit) rồi mới ra lệnh, kết quả chính xác hơn.
- Có sẵn ảnh chụp màn hình app hoặc đối thủ thì kéo vào làm reference, kèm câu: *"Use this only as layout reference, keep my design system."*
- Thêm câu *"Do not add any features not listed"* để Make không tự chế thêm tính năng.

---

## 1. PulseLog — Blood Pressure Tracker

### A. Master Context (dán đầu tiên)

```text
You are designing a native iOS 17 app called "PulseLog — Blood Pressure Tracker".
Build it as a clickable mobile prototype in an iPhone 15 Pro frame (393×852), following Apple Human Interface Guidelines, SF Pro / SF Pro Rounded fonts, SF Symbols-style icons.

PRODUCT: A calm, ad-free, 100% on-device blood pressure & pulse diary for adults 45–75 and family caregivers. It logs readings from a physical cuff monitor (Omron, Withings…). It does NOT measure BP with the camera. No account, no login.

DESIGN PRINCIPLES:
- "Clinical calm": airy neutral surfaces, 1pt hairline borders instead of heavy shadows, 16–20pt spacing, 16pt card radius.
- Senior-legible: hero readings like "124/78" in SF Pro Rounded Bold 44pt with tabular digits; touch targets ≥ 44×44pt; body text ≥ 17pt.
- Never rely on color alone: every AHA category always shows color + text badge + icon.
- No alarmist red everywhere; red only for Stage 2 / Crisis.

COLOR TOKENS (light mode):
bgPrimary #F5F7FA, bgElevated #FFFFFF, bgSubtle #EAEFF5, hairline #0F172A at 8%,
textPrimary #0F172A, textSecondary #475569, textTertiary #64748B,
brandPrimary #1D4ED8, brandTint #EFF6FF,
bpNormal #15803D, bpElevated #A16207, bpStage1 #C2410C, bpStage2 #DC2626, bpCrisis #991B1B.

NAVIGATION: bottom tab bar with 4 tabs — Today (heart.text.square), Trends (chart.xyaxis.line), History (doc.text), Settings (gearshape). A prominent "+ Log" button is always reachable from Today.

First, create only the design system page: color swatches, type scale, buttons (primary/secondary/destructive), AHA category badges (Normal, Elevated, Stage 1, Stage 2, Crisis), input field, card, chip, segmented control, tab bar. Do not design screens yet. Do not add features not listed.
```

### B1. Onboarding (3 bước)

```text
Design the onboarding flow as 3 swipeable screens with page dots and a "Skip" link:
1) Welcome: title "Your calm blood pressure diary", 3 trust pills ("No ads", "No account", "Stays on your iPhone"). Below, a bordered "Medical Companion" card with an info icon: "PulseLog logs readings from your cuff monitor. It does not measure blood pressure with your phone camera."
2) Smart capture: illustration of a phone scanning a cuff monitor LCD showing 128/82; three feature rows: "1-tap manual log", "Scan your monitor's screen", "Printable doctor report (PDF)".
3) Quick setup: two toggles "Morning reminder 8:00 AM" and "Evening reminder 8:00 PM", a small note about Apple Health, primary button "Start Tracking", subtle text button "Explore with sample data".
Large type, generous whitespace, brandPrimary CTA.
```

### B2. Today (Dashboard)

```text
Design the "Today" tab.
- Top: large title "Today", a profile switcher pill on the left ("Me ▾") and a "+ Log" button on the right.
- Hero card "Latest reading": "128/82" mmHg huge (44pt rounded bold), pulse "72 bpm" with heart icon, badge "Stage 1" (orange, with icon), "Today, 7:42 AM · Left arm · Sitting".
- Quick actions row: two large buttons "Log Reading" (pencil icon) and "Scan Monitor" (camera viewfinder icon).
- 2×2 summary grid: "7-day average 126/80 · Stage 1", "Morning 131/84 vs Evening 121/77", "Pulse pressure 46", "MAP 97".
- "Recent readings" list showing 5 rows: time, reading, pulse, small category badge, chevron.
Include an alternate state of the hero card where reading is 185/124 "Hypertensive Crisis": dark red badge plus a calm guidance banner "Wait 5 minutes and measure again. If it stays this high or you have symptoms, call emergency services."
```

### B3. Log Reading sheet (manual + scan)

```text
Design a bottom sheet "Log Reading" (large detent) with a segmented control "Manual | Scan Monitor".
Manual mode: three oversized numeric fields stacked or in a row labeled SYS (mmHg), DIA (mmHg), PULSE (bpm), 32pt rounded bold digits, the active field highlighted with brandPrimary border. Live AHA badge preview updates under the fields. Then rows: Date & time, Arm (Left/Right segmented), Posture (Sitting/Standing/Lying), Context tag chips (After exercise, Stressed, After coffee, Before meds), Medication note, Notes. Sticky bottom "Save Reading" button. Show inline validation error state "Systolic must be higher than diastolic".
Scan mode: camera viewfinder with a rounded guide frame over a cuff monitor LCD, hint "Fit the monitor screen inside the frame", shutter button, "Choose from Photos". Then a verification state: detected values 128 / 82 / 72 in editable fields with a yellow banner "Please check the numbers before saving".
```

### B4. Trends

```text
Design the "Trends" tab.
- Segmented range picker: 7D, 30D, 90D (lock icon, Pro), All (lock icon, Pro).
- Line chart card: systolic line (brandPrimary) and diastolic line (lighter blue), dots per day, dashed reference lines at 120 and 80 labeled.
- "Category distribution" card: horizontal stacked bars with counts & % for Normal, Elevated, Stage 1, Stage 2, Crisis.
- "Morning vs Evening" card: two columns of averages and a small "Morning surge +10 mmHg" indicator.
- "Hemodynamics" card: Pulse pressure 46, MAP 97, Trend Δ "−4 mmHg vs previous 30 days" in green with down arrow.
```

### B5. History & Doctor Report

```text
Design the "History" tab.
- Top: a highlighted card "Doctor Report (PDF)" with document icon, subtitle "Averages, morning vs evening, full readings table", button "Create Report" and a small "Pro" badge.
- Search field "Search notes or medication" and filter chips: All, Normal, Elevated, Stage 1, Stage 2, Crisis.
- Readings list grouped by day headers ("Today", "Yesterday", "Mon, Dec 7"), each row: time, reading, pulse, badge, tag icons. Show swipe-to-delete on one row.
- Free-tier banner at the bottom (respectful, not aggressive): "214 older readings are safe on your iPhone. Unlock full history with Pro."
- Also design the PDF report preview: US Letter page with header "PulseLog — Blood Pressure Report · Dec 1–30, 2026", KPI boxes, morning/evening averages, category distribution, readings table, medical disclaimer footer.
```

### B6. Settings + Paywall

```text
Design "Settings" as an iOS inset-grouped list:
- Top Pro card: "Unlock PulseLog Pro — Pay once" with "Restore Purchases · No account needed".
- Profiles: Me (target 120/80), Mom, Dad, "+ Add profile" (Pro).
- Reminders: Morning BP 8:00, Evening BP 20:00, Medication toggles with time; row "Send test reminder".
- Apple Health: Sync toggle (Pro), "Last synced 2 min ago".
- Data & Backup: Doctor PDF, Export CSV, JSON Backup, Restore, Load sample data, Delete all data (red).
- Preferences: Language (System / English / Tiếng Việt), default arm & posture, Privacy & medical disclaimer, Contact support.

Then design the Paywall sheet: honest and calm, no fake countdown. Title "PulseLog Pro", list of benefits with checkmarks (Full history & 90D/All trends, Doctor PDF reports, Family profiles, Apple Health sync, Backup & restore). Two plan cards: "Lifetime $12.99 — Pay once · Family Sharing" (selected, labeled "Best value") and "Annual $6.99/year". Primary button "Unlock Lifetime", links "Restore Purchases · Terms · Privacy". Close (X) button visible top-right.
```

### B7. Widgets

```text
Design iOS widgets for PulseLog: Small (latest reading 128/82 + badge + time), Medium (latest reading + 7-day mini sparkline + "Log" button), Lock Screen rectangular ("128/82 · Stage 1 · 7:42"), Lock Screen circular (heart + last systolic). Show them on a home screen and lock screen mockup.
```

---

## 2. ClosetCraft — Digital Closet & Outfit Planner

### A. Master Context

```text
You are designing a native iOS 17 app called "ClosetCraft — Private Digital Closet & Outfit Planner".
Clickable mobile prototype, iPhone 15 Pro frame (393×852), Apple HIG, SF Pro + a refined serif (e.g. New York / Playfair) for large editorial titles only.

PRODUCT: A private, ad-free digital wardrobe. Users photograph clothes, the app removes backgrounds on-device for free, then they build outfits, plan what to wear on a calendar, pack for trips, and see cost-per-wear. No social feed, no likes, no influencers, no account.

AESTHETIC: "Warm editorial lookbook". Warm alabaster paper backgrounds, crisp garment cutout PNGs sitting on soft elevated cards, generous whitespace, 1pt hairline borders, 16pt radius, terracotta accent. It should feel like a curated fashion magazine, not a spreadsheet.

COLOR TOKENS (light): bgPrimary #FAF8F5, bgElevated #FFFFFF, bgSubtle #F1ECE6, hairline #1C1917 at 8%, textPrimary #1C1917, textSecondary #57534E, textTertiary #78716C, accentPrimary #9A4D32, accentTint #F8EBE6, statusClean #2F6F4E, statusLaundry #B45309, statusUnworn #9F1239.

NAVIGATION: 4 tabs — Closet (tshirt), Outfits (square.stack.3d.up), Plan (calendar), Insights (chart.bar). Settings via gear icon on Insights.

First create only the design system page: colors, type scale (serif display + SF Pro body), buttons, chips, garment card (cutout image on bgSubtle stage, name, brand, laundry badge), outfit card, tab bar, segmented control. Use realistic clothing cutout images. Do not design screens yet. Do not add features not listed.
```

### B1. Onboarding

```text
Design 3 onboarding screens with page dots:
1) "Your closet, beautifully organized" — collage of 6 clean garment cutouts floating on warm paper. Pills: "Private", "No ads", "No account".
2) "Free background removal, on your iPhone" — before/after: messy photo of a sweater on a bed → clean cutout. Caption "No cloud uploads. No AI credits."
3) "Plan outfits, pack smarter" — mini previews of calendar and trip checklist. Primary button "Start My Closet", text button "Explore Demo Closet".
```

### B2. Closet

```text
Design the "Closet" tab.
- Serif large title "Closet" with item count "48 items", "+" button top-right.
- Search field and horizontal chips: All, Tops, Bottoms, Dresses, Outerwear, Shoes, Accessories; plus a "Filter" button (season, color, tags, in laundry).
- 2-column grid of garment cards: cutout image on bgSubtle stage, name ("Linen shirt"), brand ("Uniqlo"), small worn count "Worn 12×". One card shows a "In laundry" amber badge, another a faded state.
- Empty state variant: illustration of an empty hanger, "Add your first piece", button "Take Photo".
```

### B3. Add Garment flow

```text
Design the "Add Garment" flow:
1) Source picker sheet: "Take Photo", "Choose from Photos".
2) Processing screen: original photo with a shimmering scan line, label "Removing background on your iPhone…".
3) Result & details form: big clean cutout on checkerboard/paper stage with "Retake" and "Use original" options. Fields: Name, Category (chips), Accessory type (Bags, Jewelry, Hats, Belts, Socks, Eyewear, Scarves, Other — shown only when Accessories is selected), Detected color swatch (editable), Seasons (Spring/Summer/Fall/Winter multi-select chips), Brand, Price ($), Purchase date, Tags. Sticky "Save to Closet" button in terracotta.
```

### B4. Outfits + Smart Suggester + Canvas

```text
Design the "Outfits" tab with segmented control "Saved | Suggest".
Saved: 2-column gallery of outfit cards (flat-lay composition of 3–5 cutouts on paper), outfit name and occasion tag.
Suggest: pickers for Season and Occasion (Work, Casual, Date, Workout, Formal), toggle "Include accessories", generated outfit preview with each garment showing a pin/lock icon (one is pinned), big "Shuffle" button and "Save Outfit".
Then design the Outfit Canvas Editor: full-screen paper canvas where garments are freely placed, one garment selected with bounding box, rotate handle and scale corners; bottom toolbar: Add item, Bring forward, Send backward, Delete; top bar: Cancel, outfit name, Done. A bottom drawer shows closet items to drag in.
```

### B5. Plan (Wear Calendar + Trip Packing)

```text
Design the "Plan" tab with segmented control "Calendar | Trips".
Calendar: month grid, days with tiny outfit thumbnails; selected day shows time slots Morning, Daytime, Evening, Workout, Special, each with an outfit card or "+ Add". Big button "Wear Today" which updates wear counts.
Trips: list of trips ("Da Nang · Dec 20–24 · 5 outfits"). Trip detail: selected outfits strip, auto-generated packing checklist grouped by category with versatility count ("White tee · used in 3 outfits"), extra essentials (Charger, Passport), and progress bar "18 / 24 packed" in green.
```

### B6. Insights + Settings + Paywall

```text
Design "Insights": hero card "Closet value $3,240", "Best cost-per-wear" leaderboard (cutout, name, "$0.85 / wear"), alert card "6 pieces unworn in 90 days" with thumbnails (rose color), category donut chart and color distribution bar made of actual color swatches. Gear icon top-right.
Settings: inset-grouped list — Pro card, Morning outfit reminder time, Language (English / Tiếng Việt), Currency, Load demo closet, Export CSV, JSON Backup / Restore, Restore from automatic snapshot, Privacy Policy.
Paywall: calm and honest, editorial style. Free includes 60 items & 25 outfits + free background removal. Pro: unlimited items & outfits, trip packing, full insights, widgets, backup. Plans: "Lifetime $19.99 — Pay once · Family Sharing" (Best value, selected) and "Annual $9.99/year". Restore Purchases, Terms, Privacy, visible close button.
```

---

## 3. Kanso — Subscription & Free Trial Tracker

### A. Master Context

```text
You are designing a native iOS 17 app called "Kanso: Subscription Tracker".
Clickable mobile prototype, iPhone 15 Pro frame (393×852), Apple HIG, SF Pro; all money amounts and countdowns use tabular digits; hero amounts in SF Pro Rounded.

PRODUCT: Every subscription and free trial on one calm screen. No bank login, no account, pay once. Key promise: catch free trials before they charge you (alerts 24h before the store's cancel deadline), plus honest 1-tap cancel guides.

DESIGN PRINCIPLES: "Calm fintech". Neutral surfaces, 1pt hairline borders, minimal shadows. Saturated warm colors ONLY for real urgency (trial ending ≤ 3 days, renewal today). Green ONLY for money saved / safe. Brand avatars use each service's brand color (Netflix red, Spotify green…).

COLOR TOKENS (light): bgPrimary #F6F8FB, bgElevated #FFFFFF, bgSubtle #ECEFF5, hairline #0F172A at 7%, textPrimary #0F172A, textSecondary #475569, textTertiary #64748B, brandPrimary #1D4ED8, brandTint #EFF6FF, urgencyCritical #DC2626 (bg #FEF2F2), urgencyWarning #D97706 (bg #FFFBEB), urgencyUpcoming #0284C7, urgencySafe #059669 (bg #ECFDF5), proGold #B45309.

NAVIGATION: 4 tabs — Radar (dot.radiowaves), Calendar, Insights (chart.pie), Settings (gearshape). "+" Quick Add in Radar and Calendar nav bars.

First create only the design system page: colors, type scale, service brand avatar, countdown pills (Ends in 6h – critical, 2d – warning, 5d – upcoming, 12d – safe), subscription row, hero spend card, buttons, chips, tab bar. Do not design screens yet. Do not add features not listed.
```

### B1. Onboarding

```text
Design 3 onboarding screens:
1) "Stop paying for forgotten trials." — visual of a notification card catching a $49.99 renewal 24h early. Trust pill "100% on-device · No bank login".
2) "Add in 3 seconds — or snap any receipt." — floating catalog chips Netflix, ChatGPT Plus, Spotify, iCloud+, plus badge "On-device receipt scanner".
3) Quick setup: Base currency picker (USD, searchable), toggle "Smart trial alerts" explaining "3 days · 24 hours · 2 hours before", primary "Get Started", subtle "Load 3 sample trials".
```

### B2. Radar (Home)

```text
Design the "Radar" tab.
- Nav: large title "Radar", pill "3 / 5 Free" (tappable), "+" button.
- Hero spend card: "$86.47 / month" big rounded, toggle Monthly | Yearly ($1,037.64/yr), "7 active · 2 trials".
- Urgent trial banner (critical red bg): Claude Pro avatar, "Trial ends in 18h · Would charge $20.00/mo", button "Cancel Guide".
- "Next 7 days" horizontal strip of small cards (avatar, name, date, price).
- Search field, chips: All, Free Trials, Streaming, AI & Dev, Productivity, Cloud, Music, Fitness; sort menu "Next renewal".
- Subscription list rows: brand avatar, name, cycle "Monthly", price "$15.49", countdown pill colored by urgency. Show leading swipe "Cancel Guide" (amber) and trailing swipe "Delete" (red) on two rows.
Sample data: Netflix $15.49, Spotify $11.99, ChatGPT Plus $20, iCloud+ $2.99, YouTube Premium $13.99, Notion $10, Duolingo trial.
Also include the empty state: "No subscriptions yet", buttons "Add First Subscription" and "Scan a Receipt".
```

### B3. Quick Add (Catalog + Scan + Form)

```text
Design the Quick Add sheet (large detent):
- Top banner "Scan receipt or screenshot" with sparkle/doc.viewfinder icon and "On-device" label.
- Search field + category chips, then a grid/list of popular services with brand avatars (Netflix, Spotify, ChatGPT Plus, Claude Pro, iCloud+, YouTube Premium, Disney+, Adobe CC, Notion, Figma, Cursor, VieON, Zing MP3…), and "Custom subscription" row.
- Scan result state: receipt thumbnail + parsed fields with confidence badges: Merchant "Spotify" (high), Amount "$11.99" (high), Cycle "Monthly" (medium), Next renewal "Jan 3" (low, highlighted to check). Button "Confirm & Add".
- Custom form: Name, Price with currency, Cycle (Weekly/Monthly/Quarterly/Yearly), Free trial toggle + Trial end date, Next billing date, Category, Reminders (7d, 3d, 24h, 2h chips), Billed via (App Store / Google Play / Web / Card), Cancel URL, Notes. Sticky "Save".
- Free limit state: sheet "You've used 5 of 5 free slots" with upgrade CTA and "Archive one instead".
```

### B4. Detail + Cancel Guide

```text
Design Subscription Detail: large brand avatar header, name, status badge (Free Trial / Active / Canceled), "$20.00 / month · $240/yr", countdown card "Trial ends Dec 11, 9:00 AM — cancel before Dec 10, 9:00 AM", notification schedule list, billing platform "Apple App Store", notes, buttons "Cancel Guide" (primary) and "Mark as Canceled", Edit in nav.
Then design the Cancel Guide sheet: honesty banner "We take you to the official cancel page — no bank credentials, no fake auto-cancel.", big button "Open App Store Subscriptions", step checklist (1. Tap your name… 2. Subscriptions… 3. Select Claude Pro… 4. Cancel), final button "I've canceled it — Mark canceled".
Then a success state: green confetti-light card "You saved $240.00 / year" with numeric animation feel.
```

### B5. Calendar + Insights + Settings + Paywall

```text
Calendar tab: header "< December 2026 >", "Total this month $142.80 · Remaining $64.00", 7-column month grid with up to 3 brand-color dots per day, today and selected day highlighted, below an agenda list separating "Trial ends" (warning style) from "Auto-renewal".
Insights tab: hero green card "$240.00 saved · from 4 canceled trials", donut chart by category with center total and legend rows (category, %, monthly), card "Monthly vs Annual billing" with hint "Switching Spotify to yearly saves $23.88".
Settings: Pro card, Base currency, Default trial reminders (7d, 3d, 24h, 2h, morning of), Default renewal reminders, Notification time 9:00 AM, Send test notification, Export CSV/JSON (Pro), Privacy pledge, Language, Restore Purchases, Terms, Privacy.
Paywall: Free vs Pro comparison table (Free: 5 active, trial alerts, cancel guides; Pro: unlimited, unlimited scans, widgets, export, full insights). Plans: "Lifetime $14.99 — Pay once" (hero, selected) and "Annual $7.99/year". No free trial claims, no fake timers, visible close button, Restore Purchases.
```

### B6. Widgets

```text
Design Kanso widgets: Small (next charge: avatar, "Claude Pro", "18h", "$20"), Medium (monthly total + next 3 charges with countdown pills), Lock Screen rectangular ("Claude Pro · 2d · $20"), Lock Screen circular (countdown gauge "2d"). Also a locked state "Pro feature — Tap to unlock".
```

---

## 4. Landing page SEO (studio hub + trang từng app)

> Đi theo chiến lược SEO đã bàn: **1 domain mẹ**, mỗi app nằm ở `/apps/<slug>`, trang so sánh và mini-tool đặt dưới cùng domain đó.

### 4.1 Master Context cho Web

```text
Design a responsive marketing website (desktop 1440 and mobile 390) for an indie app studio that makes calm, private, pay-once iOS apps. Studio name placeholder: "Kanso Studio".
Brand values: no ads, no account, data stays on device, honest pay-once pricing.
Style: clean, lots of whitespace, Inter or SF Pro, neutral #F6F8FB background, ink #0F172A, each app keeps its own accent color (PulseLog blue #1D4ED8, ClosetCraft terracotta #9A4D32, Kanso blue #1D4ED8 with green savings accents).
Must be SEO-friendly in structure: one H1 per page, semantic sections, visible text (no text baked into images), breadcrumb, FAQ section, fast-loading minimal imagery.
Create a shared component set first: header nav (Apps, Free Tools, Blog, Compare), footer with all apps listed, App Store badge button, app card, feature row, FAQ accordion, comparison table, CTA band. Do not design pages yet.
```

### 4.2 Trang chủ Studio

```text
Design the studio home page:
Hero H1 "Calm, private apps that respect you", sub "No ads. No accounts. Pay once." CTA "See our apps".
Apps grid: 3 cards — PulseLog (blood pressure diary), ClosetCraft (digital closet & outfit planner), Kanso (subscription & free trial tracker) — each with icon, one-line value, rating stars, App Store badge, "Learn more".
"Why our apps" 3 pillars (Private by design, Pay once, Built for real problems).
"Free tools" section linking to mini web tools. Latest blog posts. Footer.
```

### 4.3 Template trang từng App (nhân bản cho mọi app sau này)

```text
Design a reusable app landing page template, filled with PulseLog content (URL /apps/pulselog):
Breadcrumb Home › Apps › PulseLog.
Hero: H1 "Blood Pressure Tracker & Log for iPhone", sub "Log readings in seconds, scan your cuff monitor, share a doctor-ready PDF. No ads, no account.", App Store badge, rating "4.8 ★", iPhone mockup of the Today screen.
Pain → solution section: "Tired of paper logs and ad-filled apps?" with 3 pains and the fix.
Feature rows alternating image/text: Scan your monitor, Doctor PDF report, Morning vs evening trends, Family profiles, Apple Health sync.
Screenshot carousel. Pricing block: Free vs Pro, Lifetime $12.99. "Compare" strip: PulseLog vs typical BP apps table (ads, account required, PDF report, price).
FAQ (5 questions, e.g. "Can my iPhone measure blood pressure?" — honest answer no). Final CTA band. Medical disclaimer in footer.
Make all sections modular so I can swap content for ClosetCraft and Kanso.
```

### 4.4 Trang so sánh / Alternative (BOFU)

```text
Design an SEO comparison page template: "Best [Competitor] Alternative in 2026 — no ads, pay once". Example filled with "Bobby / Rocket Money alternative" for Kanso.
Sections: H1, short verdict box (TL;DR), comparison table (features, price, bank login required, ads, offline), "Who should switch", pros/cons of each, migration steps, FAQ, CTA. Neutral and honest tone, no fake claims.
```

### 4.5 Mini-tool miễn phí (Engineering as marketing)

```text
Design a free web tool page "Subscription Cost Calculator — how much do you really spend?" (for Kanso):
Above the fold: H1, the interactive tool itself (add service rows: name, price, cycle → instant monthly & yearly total, big result number), no signup.
Below: result insight ("That's $1,037/year — 3 trials end this month?"), soft CTA card "Get trial alerts on your iPhone — Kanso" with App Store badge, then how-to content, FAQ.
Also produce variants for: "Blood Pressure Chart by Age & Category Checker" (PulseLog) and "Cost Per Wear Calculator" (ClosetCraft) using the same layout.
```

---

## 5. Prompt dùng chung: sửa lỗi, Dark Mode, Tiếng Việt, Screenshot

### 5.1 Sửa lỗi thường gặp

```text
Keep everything else exactly the same. Only change: [mô tả cụ thể].
```

```text
This looks too generic / like a web dashboard. Make it feel native iOS: use iOS large titles, inset grouped lists, SF Symbols, native sheet with grabber, bottom tab bar with blur, standard 16pt margins.
```

```text
Increase legibility: body 17pt minimum, primary numbers larger, contrast ≥ 4.5:1, touch targets ≥ 44pt. Remove decorative gradients and heavy shadows; use 1pt hairline borders.
```

```text
Replace all placeholder lorem ipsum with realistic data consistent with the earlier screens. Use the same sample values everywhere.
```

```text
Audit all screens against the design system page: fix any color, radius, spacing or font that doesn't use the defined tokens. List what you changed.
```

### 5.2 Dark Mode

```text
Create dark mode versions of all screens using the dark tokens:
[PulseLog] bgPrimary #0B0F17, bgElevated #151B26, bgSubtle #1F2735, text #F8FAFC / #94A3B8, brand #60A5FA, Normal #4ADE80, Elevated #FACC15, Stage1 #FB923C, Stage2 #F87171, Crisis #EF4444.
[ClosetCraft] bgPrimary #11100F, bgElevated #1C1A18, bgSubtle #272421, text #F7F4EF / #A8A29E, accent #E09172.
[Kanso] bgPrimary #0B0E14, bgElevated #151922, bgSubtle #1E2430, text #F8FAFC / #94A3B8, brand #60A5FA, critical #F87171, warning #FBBF24, safe #34D399, gold #F59E0B.
Keep layout identical; hairline borders become white at 10%.
```
*(Chỉ dán khối màu của app đang làm.)*

### 5.3 Tiếng Việt (kiểm tra chữ dài bị cắt)

```text
Duplicate the main screens with Vietnamese copy (natural Vietnamese, not literal translation). Vietnamese text is 20–30% longer — make sure no label is truncated: allow 2-line labels, shrink to 85% at most, never clip buttons or tab labels. Examples: "Log Reading" → "Ghi chỉ số", "Doctor Report" → "Báo cáo cho bác sĩ", "Cancel Guide" → "Hướng dẫn hủy", "Closet" → "Tủ đồ".
```

### 5.4 App Store Screenshots (ASO)

```text
Create 6 App Store screenshots at 1290×2796 (iPhone 6.7"). Each: short benefit headline at top (max 5 words, bold, large), one iPhone mockup showing a real screen, accent background from the brand palette, consistent style across all 6.
Order (first 3 are the most important for conversion):
1) [main benefit headline] 2) [key differentiator] 3) [privacy / no account] 4) [feature] 5) [feature] 6) [pricing: pay once, no ads].
```

Headline gợi ý theo app:

| # | PulseLog | ClosetCraft | Kanso |
|---|---|---|---|
| 1 | Log BP in 5 seconds | Your closet, in your pocket | Never pay for a forgotten trial |
| 2 | Scan your monitor | Free background removal | Alerts before you're charged |
| 3 | Doctor-ready PDF report | Outfits for every day | 1-tap honest cancel guides |
| 4 | See morning vs evening | Plan your week's looks | See every renewal on a calendar |
| 5 | Care for Mom & Dad too | Pack trips in minutes | Scan any receipt |
| 6 | No ads. Pay once. | Private. No ads. Pay once. | No bank login. Pay once. |

---

## 6. Từ Figma Make về code

- Make sinh ra code React chứ không phải SwiftUI. Coi bản Make là **mockup và spec**, rồi lấy màu, khoảng cách và layout để chỉnh lại SwiftUI trong `App/Sources/UI/`.
- Khi đưa mockup cho agent code, xuất ảnh từng màn rồi gửi kèm prompt: *"Update `DashboardView.swift` to match this mockup, keep ThemeColors tokens."*
- Mỗi app mới chỉ cần thay phần PRODUCT, COLOR TOKENS và NAVIGATION trong Prompt A, sau đó viết các prompt màn hình theo đúng cấu trúc trên.
