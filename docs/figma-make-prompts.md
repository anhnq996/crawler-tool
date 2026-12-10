# Bộ prompt Figma Make — Website giới thiệu app (Landing pages)

> Phạm vi: **chỉ website marketing / trang giới thiệu**, không thiết kế giao diện trong app.
> Cấu trúc theo chiến lược SEO 1 domain mẹ:
>
> ```
> yourstudio.com/                      → Trang chủ studio
> yourstudio.com/apps/                 → Danh sách app
> yourstudio.com/apps/pulselog/        → Landing PulseLog
> yourstudio.com/apps/closetcraft/     → Landing ClosetCraft
> yourstudio.com/apps/kanso/           → Landing Kanso
> yourstudio.com/apps/<app>/privacy    → Privacy Policy (App Store bắt buộc)
> yourstudio.com/apps/<app>/support    → Support + FAQ (App Store bắt buộc)
> yourstudio.com/compare/<slug>        → Trang so sánh / alternative
> yourstudio.com/tools/<slug>          → Công cụ web miễn phí
> yourstudio.com/blog/<slug>           → Bài viết
> ```

---

## 0. Cách dùng

1. Tạo **1 file Figma Make** cho cả website.
2. Dán **Prompt 1 (Master)** trước để dựng style + component dùng chung.
3. Dán **từng trang một** (Prompt 2 → 8). Không dán nhiều trang cùng lúc.
4. Sửa bằng prompt mục 9, không viết lại từ đầu.
5. Thay `Kanso Studio` bằng tên studio thật, thay `[App Store link]` khi có link.

> [!IMPORTANT]
> Prompt đã cố ý **không có số sao đánh giá, số lượt tải hay testimonial giả**. Khi app có review thật thì mới thêm vào — đánh giá bịa vừa vi phạm quy định quảng cáo vừa làm mất uy tín với Google.

---

## 1. Master Prompt — Style & Component dùng chung

```text
Design a responsive marketing website for an indie app studio called "Kanso Studio" that makes calm, private, pay-once iPhone apps.
Breakpoints: desktop 1440px and mobile 390px. Design every page in both sizes.

BRAND VALUES: No ads. No account. Your data stays on your iPhone. Honest pay-once pricing. Apps built from real user complaints.

VISUAL STYLE:
- Clean, calm, lots of whitespace, Apple-like product marketing but warmer and simpler.
- Font: Inter (headings 600–700, body 400), body 18px desktop / 16px mobile, line-height 1.6.
- Neutral base: background #F6F8FB, surface #FFFFFF, ink #0F172A, secondary text #475569, hairline borders #0F172A at 8%, radius 20px for cards, 12px for buttons.
- Each app keeps its own accent: PulseLog #1D4ED8 (calm blue), ClosetCraft #9A4D32 (terracotta, warm paper bg #FAF8F5), Kanso #1D4ED8 with green #059669 for "money saved".
- Product imagery = iPhone mockups showing app screens (use placeholders labeled with the screen name). No stock photos of people, no heavy gradients, no glassmorphism.

SEO-FRIENDLY STRUCTURE (important):
- Exactly one H1 per page; clear H2/H3 hierarchy.
- All headings and copy are real text, never baked into images.
- Breadcrumb on inner pages, FAQ section on product pages, descriptive link text (no "click here").
- Lightweight layout: hero image max 1 per section.

Create ONLY the shared component page first:
1. Header: logo left; nav "Apps ▾" (dropdown listing the 3 apps with icon + one line), "Free Tools", "Blog", "Compare"; right side small button "Get the apps". Mobile: hamburger menu.
2. Footer: 4 columns — Apps (PulseLog, ClosetCraft, Kanso), Free Tools, Resources (Blog, Compare, Press kit), Company (About, Contact, Privacy). Bottom line "© 2026 Kanso Studio · Made with care, no trackers".
3. "Download on the App Store" badge button (black, official style).
4. App card (icon, name, one-line value, 3 tag pills, "Learn more →").
5. Feature row (text + iPhone mockup, alternating left/right).
6. Pain → Fix card (quote-style pain on top, fix below).
7. Pricing card (Free vs Pro columns, highlighted "Pay once" plan).
8. Comparison table (our app vs others, check/cross icons with text labels).
9. FAQ accordion.
10. CTA band (headline, sub, App Store badge).
11. Breadcrumb, blog post card, trust pill ("No ads", "No account", "On-device").
Do not design pages yet.
```

---

## 2. Trang chủ Studio (`/`)

```text
Design the studio HOME page using the shared components.

1. Hero: H1 "Calm, private apps that solve one real problem each." Sub: "No ads. No accounts. Your data stays on your iPhone. Pay once, own it." Buttons: "See our apps" (primary), "Why we build this way" (text link). Visual: 3 iPhone mockups slightly overlapping (PulseLog, ClosetCraft, Kanso).
2. Trust strip: 4 pills — "Zero ads", "No sign-up", "100% on-device data", "Pay once".
3. H2 "Our apps": 3 app cards:
   - PulseLog — "Blood pressure diary for you and your parents." Tags: Health, Doctor PDF, Family.
   - ClosetCraft — "Your closet, beautifully organized. Free background removal." Tags: Style, Outfits, Trips.
   - Kanso — "Catch every free trial before it charges you." Tags: Money, Trials, Cancel guides.
4. H2 "How we build apps": 3 steps with icons — "We read thousands of 1★ reviews" → "We fix what people hate (ads, accounts, subscriptions)" → "We ship small, focused apps".
5. H2 "Free tools": 3 small cards linking to Subscription Cost Calculator, Blood Pressure Category Checker, Cost-per-Wear Calculator.
6. H2 "From the blog": 3 post cards.
7. CTA band: "Simple apps. Honest prices." + "Browse apps".
Footer.
```

---

## 3. Landing PulseLog (`/apps/pulselog/`)

```text
Design the PulseLog product landing page. Accent #1D4ED8. Tone: calm, reassuring, senior-friendly (large readable text, high contrast).

Breadcrumb: Home › Apps › PulseLog.

1. Hero: app icon + "PulseLog". H1 "Blood Pressure Tracker & Log for iPhone". Sub: "Log a reading in seconds, scan your cuff monitor's screen, and share a doctor-ready PDF. No ads. No account." App Store badge + small text "iPhone · iOS 17+ · English & Tiếng Việt". Visual: iPhone mockup of the Today screen showing 128/82 with an orange "Stage 1" badge.
2. Trust pills: "No ads", "No account", "Data stays on your iPhone", "Pay once $12.99".
3. H2 "Tired of paper logs and ad-filled apps?" — 3 Pain → Fix cards:
   - "Ads pop up while I'm entering my numbers." → "Zero ads, ever."
   - "My doctor can't read my scribbled notebook." → "One tap creates a clean multi-page PDF report."
   - "I have to log my mom's readings too." → "Separate profiles for Me, Mom, Dad."
4. Feature rows (alternate image/text), each H3 + 2 lines + mockup:
   - "Scan your monitor's screen" — on-device camera reads the numbers, you confirm before saving.
   - "Know your category instantly" — AHA categories: Normal, Elevated, Stage 1, Stage 2, Crisis (show color + label badges).
   - "Morning vs evening trends" — 7D / 30D / 90D charts with averages, pulse pressure and MAP.
   - "Doctor-ready PDF report" — averages, category breakdown, full readings table.
   - "Care for your whole family" — multiple profiles with their own targets.
   - "Reminders, widgets & Apple Health" — morning/evening/medication reminders, Home & Lock Screen widgets, optional Health sync.
5. Honest box (bordered, info icon): H2 "Can my iPhone measure blood pressure?" — "No. PulseLog is a logbook for readings from a validated cuff monitor (Omron, Withings, Beurer, A&D). Apps that claim to measure BP with your camera or finger are not accurate."
6. Screenshot gallery: horizontal row of 5 iPhone screens.
7. H2 "Simple, honest pricing" — Pricing card: Free (manual & scan logging, trends 7D/30D, last 30 days history, CSV export) vs Pro (full history, 90D/All trends, doctor PDF, family profiles, Health sync, backup). Pro options: "Lifetime $12.99 — pay once, Family Sharing" (highlighted) or "$6.99/year".
8. H2 "PulseLog vs typical blood pressure apps" — comparison table rows: Ads, Account required, Doctor PDF report, Family profiles, Works offline, Price model.
9. H2 "Frequently asked questions" — FAQ: Is my data uploaded anywhere? / Which monitors work with scan? / Can I export to Excel? / Does it sync with Apple Health? / Is it available in Vietnamese? / Is this a medical device?
10. CTA band: "Start your calm blood pressure diary." + App Store badge.
11. Small medical disclaimer above footer: "PulseLog does not provide medical advice or diagnosis. Always consult your doctor."
Footer.
```

---

## 4. Landing ClosetCraft (`/apps/closetcraft/`)

```text
Design the ClosetCraft product landing page. Accent terracotta #9A4D32, warm paper background #FAF8F5, editorial magazine feel: a refined serif (e.g. Playfair Display) for H1/H2 only, Inter for body. Use clean garment cutout images floating on paper.

Breadcrumb: Home › Apps › ClosetCraft.

1. Hero: H1 "Digital Closet & Outfit Planner — private, no ads". Sub: "Snap your clothes, get clean cutouts for free on your iPhone, plan outfits and pack for trips. No feed, no account." App Store badge. Visual: iPhone with the closet grid + floating cutouts (sweater, jeans, sneakers, bag) around it.
2. Trust pills: "Free background removal", "No social feed", "No account", "Pay once $19.99".
3. H2 "Closet apps shouldn't feel like social media" — Pain → Fix:
   - "Background removal costs credits in other apps." → "Unlimited, free, done on your iPhone."
   - "Too much feed, influencers and ads." → "Just your closet. Nothing else."
   - "I still wear the same 10 things." → "Cost-per-wear and unworn alerts show what to rotate."
4. Before/After block: messy photo of a shirt on a bed → clean cutout. Caption "Done on your iPhone. Nothing uploaded."
5. Feature rows:
   - "Outfit ideas from your own closet" — pick season & occasion, pin a piece, shuffle, include accessories.
   - "A free-form outfit canvas" — drag, resize, rotate, layer.
   - "Plan what to wear" — calendar with multiple outfits per day (morning, evening, workout…).
   - "Pack for trips in minutes" — choose outfits, get a deduplicated packing checklist.
   - "Know your cost per wear" — closet value, best value pieces, neglected items.
6. Screenshot gallery (5 screens).
7. Pricing: Free (60 items, 25 outfits, free background removal, CSV export) vs Pro (unlimited items & outfits, trip packing, full insights, widgets, backup). "Lifetime $19.99 — pay once, Family Sharing" highlighted, or "$9.99/year".
8. Comparison table: ClosetCraft vs typical closet apps — Free background removal, Ads, Social feed, Account required, Works offline, Price model.
9. FAQ: Are my photos uploaded? / How good is the background removal? / Can I add accessories? / Can I back up my closet? / Is there an Android version? / Is it in Vietnamese?
10. CTA band: "Fall in love with your closet again." + App Store badge.
Footer.
```

---

## 5. Landing Kanso (`/apps/kanso/`)

```text
Design the Kanso product landing page. Accent #1D4ED8, green #059669 only for "money saved", red/amber only for "trial ending" urgency examples. Calm fintech feel.

Breadcrumb: Home › Apps › Kanso.

1. Hero: H1 "Subscription & Free Trial Tracker — no bank login". Sub: "Every subscription and free trial on one calm screen. Get alerted before trials charge you. Pay once." App Store badge. Visual: iPhone showing a red banner "Claude Pro trial ends in 18h · would charge $20/mo", plus a floating iOS notification card.
2. Trust pills: "No bank login", "No account", "On-device", "Pay once $14.99".
3. H2 "Free trials are designed to be forgotten" — Pain → Fix:
   - "I forgot to cancel and got charged for a year." → "Alerts 3 days, 24h and 2h before — timed to the store's cancel deadline."
   - "Other trackers want my bank password." → "Zero bank connections. You add it, it stays on your phone."
   - "I can't find where to cancel." → "Honest step-by-step cancel guides with a direct link."
4. Big number block: "$240/year" in green — "the average you could save by canceling 4 forgotten trials" (label clearly as example).
5. Feature rows:
   - "Add in 3 seconds" — catalog of 55+ services (Netflix, Spotify, ChatGPT Plus, iCloud+, VieON…).
   - "Scan any receipt or screenshot" — on-device text recognition fills price, cycle and date.
   - "See every renewal on a calendar" — monthly total and what's left to pay.
   - "1-tap cancel guides" — opens the official cancel page, no fake auto-cancel.
   - "Insights that pay for themselves" — spend by category, money saved counter.
   - "Widgets & 20+ currencies".
6. Screenshot gallery (5 screens).
7. Pricing: Free (5 active subscriptions, full trial alerts, cancel guides, CSV export) vs Pro (unlimited, unlimited scans, widgets, insights, JSON backup). "Lifetime $14.99 — pay once" highlighted, or "$7.99/year". Note: "A subscription tracker that isn't another subscription."
8. Comparison table: Kanso vs bank-linked trackers (e.g. "Rocket Money-style apps") — Bank login required, Account required, Free trial deadline alerts, Cancel guides, Works offline, Price model.
9. FAQ: Do you connect to my bank? / How do trial alerts work? / Can Kanso cancel for me? (honest: no, it guides you) / Which currencies? / Is my data backed up? / Is it in Vietnamese?
10. CTA band: "Never pay for a forgotten trial again." + App Store badge.
Footer.
```

---

## 6. Trang bắt buộc cho App Store: Privacy & Support

```text
Design two simple, readable document pages reusing the header/footer, max text width 720px:

A) Privacy Policy (/apps/pulselog/privacy) — Breadcrumb Home › Apps › PulseLog › Privacy. H1 "PulseLog Privacy Policy". Top summary box with 3 icons: "We collect no personal data", "No ads or trackers", "Your data stays on your device". Then sections H2: Data we collect, Apple Health data, Camera & photos, Purchases, Children, Contact, Last updated date. Sidebar table of contents on desktop.

B) Support (/apps/pulselog/support) — H1 "PulseLog Support". Search box, FAQ accordion grouped by topic (Getting started, Scanning, Reports & export, Purchases & restore, Data & backup), a contact card "Email us — we reply within 2 days" with mailto button, and "Restore purchases" help steps.

Make both templates reusable for ClosetCraft and Kanso by swapping app name, icon and accent color.
```

---

## 7. Trang SEO kéo traffic

### 7.1 Trang So sánh / Alternative (`/compare/<slug>`)

```text
Design an SEO comparison page template. Example: "Best Rocket Money Alternative Without a Bank Login (2026)" promoting Kanso.
Breadcrumb Home › Compare › …
1. H1 + one-line answer.
2. "Quick verdict" box (TL;DR, 3 bullets).
3. Comparison table: features, price, bank login, account, ads, offline, platforms.
4. H2 "When to choose [Competitor]" and H2 "When to choose Kanso" — honest pros/cons for both.
5. H2 "How to switch in 5 minutes" — numbered steps.
6. FAQ, CTA band.
Neutral, fair tone; no fake claims about competitors. Reusable for other comparisons (e.g. "PulseLog vs paper BP log", "Free alternative to Stylebook").
```

### 7.2 Công cụ web miễn phí (`/tools/<slug>`)

```text
Design a free web tool page template. Example: "Subscription Cost Calculator — how much do you really spend?" (for Kanso).
1. Breadcrumb, H1, one-line sub.
2. The tool above the fold: rows (service name, price, cycle Monthly/Yearly/Weekly) with "+ Add row", instant result card: big "$86.47 / month · $1,037.64 / year". No signup.
3. Soft CTA card under the result: "Want alerts before trials charge you? Try Kanso" + App Store badge.
4. H2 "How to cut your subscription spending" — short guide content.
5. FAQ, related tools, footer.
Create 2 more pages with the same layout:
- "Blood Pressure Category Checker" (enter SYS/DIA → shows AHA category with color + label + plain-language explanation, CTA PulseLog, medical disclaimer).
- "Cost Per Wear Calculator" (price ÷ times worn → result + tip, CTA ClosetCraft).
```

### 7.3 Blog

```text
Design blog pages:
A) Blog index (/blog): H1 "Guides & ideas", category filter (Health, Style, Money), grid of post cards (cover image, category, title, 2-line excerpt, read time).
B) Article template: breadcrumb, H1, author + date + read time, table of contents (sticky on desktop), readable 720px column, H2/H3, tip boxes, an inline app CTA card in the middle (matches the article's app), FAQ at the end, related posts.
Example article: "How to Take Blood Pressure at Home Correctly (Step by Step)" with inline PulseLog CTA.
```

---

## 8. Trang Danh sách App & Press kit

```text
A) Apps index (/apps): H1 "Our apps", short intro, 3 large app cards in a column on mobile / row on desktop, each with icon, H2 name, value line, key features list, price "Pay once from $12.99", "Learn more" and App Store badge.

B) Press kit (/press): H1 "Press kit", studio boilerplate paragraph, download buttons for each app (icon, screenshots, logo zip), fact sheet table (launch date, price, platform, languages), contact email.
```

---

## 9. Prompt sửa & hoàn thiện

```text
Keep everything else exactly the same. Only change: [mô tả cụ thể].
```

```text
Show the mobile 390px version of this page. Stack all columns, keep the App Store badge visible in the first screen, make the comparison table horizontally scrollable, FAQ fully tappable.
```

```text
This looks too generic/template-like. Make it calmer and more premium: more whitespace, fewer borders, larger headlines, one accent color per section, remove decorative blobs and gradients.
```

```text
Create a Vietnamese version of this page (natural Vietnamese copy, not literal). Vietnamese text is ~25% longer — ensure no button or heading breaks awkwardly. Example: "Download on the App Store" stays as the official badge; "Simple, honest pricing" → "Giá đơn giản, minh bạch".
```

```text
Add a dark mode version: background #0B0E14, surface #151922, text #F8FAFC / #94A3B8, accent #60A5FA (ClosetCraft accent #E09172 on #11100F). Keep layout identical.
```

```text
Audit this page for SEO and conversion: confirm one H1, logical H2s, the App Store CTA appears in the hero and at the end, every image has a text alternative label, and no important text is inside images. List any fixes and apply them.
```

---

## 10. Gợi ý Title & Meta description (đặt khi code website)

| Trang | Title tag | Meta description |
|---|---|---|
| `/` | Kanso Studio — Calm, Private, Pay-Once iPhone Apps | Small iPhone apps with no ads, no accounts and honest pay-once pricing. Blood pressure log, digital closet, subscription tracker. |
| `/apps/pulselog/` | PulseLog — Blood Pressure Tracker & Log for iPhone (No Ads) | Log blood pressure in seconds, scan your monitor, share a doctor PDF. No ads, no account, pay once. |
| `/apps/closetcraft/` | ClosetCraft — Digital Closet & Outfit Planner App (Free Background Removal) | Organize your wardrobe with free on-device background removal, outfit ideas, calendar and trip packing. No feed, no ads. |
| `/apps/kanso/` | Kanso — Subscription & Free Trial Tracker, No Bank Login | Track every subscription and free trial. Alerts before you're charged, honest cancel guides. No bank login, pay once. |
