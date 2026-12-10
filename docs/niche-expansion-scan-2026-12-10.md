# Báo Cáo Mở Rộng Quét Ngách App iOS Tiềm Năng (PakTool Wave 1 + Wave 2)

- **Ngày thực hiện:** `2026-12-10`
- **Thị trường & Nền tảng:** US (`country=us`) — App Store (iOS), Google Play (Android), Reddit (PullPush/Arctic Shift), Hacker News (Algolia), StackExchange (`softwarerecs`, `apple`, `android`)
- **Phạm vi thực thi:** `6` Chart Scans mới (**Wave 1**, Run `#32`–`#37`) + `16` Deep Niche Research mới (**Wave 2**, Run `#38`–`#53`) — tổng cộng `22` runs mới, tất cả đều đạt `status = completed`.
- **Tiêu chí xếp hạng (Studio Thesis):** Ưu tiên app **SwiftUI native**, **Local-First (`0đ` server / không tốn chi phí API định kỳ)**, **Privacy-First**, bán **Lifetime một lần (`$7.99–$19.99`)** để đánh trực diện vào các đối thủ đang ép subscription `$4.99–$15/tuần`, chèn quảng cáo toàn màn hình, bỏ hoang (`>365 ngày` chưa cập nhật), hoặc lỗi restore purchase — đồng thời **không trùng lặp** với 9 app đã build (`Kanso`, `PulseLog`, `ClosetCraft`, `BeamRemote`, `CleanRoll`, `SignalPing`, `VaultScan`, `DecibelLab`, `ClipSlim`).

---

## Phần 1: Phát hiện từ Top Charts mới (Wave 1 — Run `#32`–`#37`)

Quét thêm 6 bảng xếp hạng chưa khai thác trong DB cũ (`toppaid` cho `utilities`, `productivity`, `photo` và `topgrossing` cho `Music 6011`, `Food & Drink 6023`, `Navigation 6010`):

| Run | Bảng xếp hạng | KW Opp | Avg ★ | Stale | Tín hiệu & App đáng chú ý tìm được |
|---:|---|---:|---:|---:|---|
| [#32](../data/exports/run_32_chart-toppaid-utilities.md) | `toppaid:utilities` | `50.3` | `4.27★` | `4` | `Just Press Record` (`4.25★`, `1,525`, `$6.99`), `Network Analyzer Pro` (`4.79★`, `9,306`, `$3.99`), `Private LLM` (`4.14★`, `764`, `$4.99`), `Universal Ruler` (`$5.99`), `Address Labels & Envelopes` (`4.64★`, `$4.99`). |
| [#33](../data/exports/run_33_chart-toppaid-productivity.md) | `toppaid:productivity` | `46.1` | `4.48★` | `3` | Xác nhận nhu cầu trả thẳng cho audio-to-text/notes (`Whisper Notes` `$7.99`, `Aiko` `$24.00`), nhắc việc (`Due` `$7.99`), audit hiện trường (`Site Audit Pro` `$12.90`, `11.4k` ratings). `Scrivener` (`4.17★`, `$23.99`) bị bỏ hoang từ `2023-09-29`. |
| [#34](../data/exports/run_34_chart-toppaid-photo.md) | `toppaid:photo` | `42.7` | `4.58★` | `1` | **`PromptSmart Pro - Teleprompter`** (`4.62★`, `12,195`, **`$29.99` + IAP**), `Pic Scanner Gold` (`4.33★`, `$9.99`), `Print to Size` (`4.86★`, `20.4k`, `$2.99`), `myLightMeter PRO` (`4.79★`, `$4.99`). |
| [#35](../data/exports/run_35_chart-topgrossing-6011.md) | `topgrossing:6011` *(Music)* | `40.1` | `4.58★` | `0` | `GuitarTuna` (`4.78★`, `150.4k` ratings) và `Moongate: Binaural Beats` (`4.67★`, `62k` ratings) xác nhận độ lớn thị trường tuner và âm thanh ngủ/tập trung. |
| [#36](../data/exports/run_36_chart-topgrossing-6023.md) | `topgrossing:6023` *(Food & Drink)* | `39.3` | `4.75★` | `0` | `MyRecipes` (`3.91★`, `247`, `$6.99/mo` / `$39.99/yr`), `Potto - meal planner` (`4.65★`, `2,435`, bị chửi 1★ vì thu **`$7–$10/tuần`** và ảnh AI giả), `Paprika Recipe Manager 4` (`4.88★`, `54.8k`), `ReciMe` (`351k`). |
| [#37](../data/exports/run_37_chart-topgrossing-6010.md) | `topgrossing:6010` *(Navigation)* | `43.4` | `4.54★` | `1` | **`Speedometer Simple`** (`4.65★`, `134.3k` ratings) lọt Top 25 Grossing Navigation; các app GPS chuyên ngành bị chửi nặng (`Navionics` `2.86★`, `FleetworthyGO` `3.31★`, `TrucqXL` `$12.99/wk`) nhưng tốn dữ liệu bản đồ thương mại. |

**2 Ngách Bonus `0đ` server rút ra trực tiếp từ Wave 1 để đưa vào Wave 2:**
1. **`teleprompter`** *(Run `#52`)* — phát hiện từ `PromptSmart Pro - Teleprompter` (`$29.99`) trong `toppaid:photo`: chạy hoàn toàn on-device (`AVCaptureSession` + `SFSpeechRecognizer`), WTP rất cao.
2. **`recipe manager`** *(Run `#53`)* — phát hiện từ `MyRecipes` (`3.91★`), `Potto` (`$10/tuần`), `Paprika` trong `topgrossing:6023`: nhu cầu thay thế subscription + bóc công thức JSON-LD từ blog không quảng cáo.

---

## Phần 2: Bảng xếp hạng tổng hợp 16 ngách mới (Wave 2 — Run `#38`–`#53`)

*Ghi chú: Điểm trong cột Top Pain Cluster & Top ASO Gap lấy chính xác từ DB & file export tương ứng; cột **Tier** phản ánh đánh giá tổng hợp sau khi đọc kiểm chứng review thật `1★–3★`, độ sạch dữ liệu, rào cản nền tảng Apple và độ trùng lặp với 9 app đã build.*

| Hạng | Ngách (Export) | Top ASO Gap | Top Pain Opp (WTP) | Weak / Stale iOS đáng chú ý | `0đ` Server? | Tier |
|---:|---|---:|---:|---|---|---|
| **#1** | [`white noise`](../data/exports/run_40_white-noise.md) *(Run #40)* | **`43.8`** (`white noise machine without subscription`) | **`73.6`** (`WTP 96.5`, `Sev 75.3`) | **`7` stale iOS** (`Sleep Machine` `2021`, `Sleep Sounds` `2024` `$59.99`, `Ambience Lite` `2025-08`) | **Tuyệt đối `0đ`** (`AVAudioEngine` DSP) | **S** |
| **#2** | [`work hours tracker`](../data/exports/run_51_work-hours-tracker.md) *(Run #51)* | **`47.1`** (`best work hours tracker app`, `5` weak `<4.2★`, avg `4.40★`) | **`68.5`** (`WTP 87.5`, `Sev 70.4`, `26` unsolved) | **`5` stale iOS** (`Hours` `2020-11`, `Hours Keeper` `4.07★`, `Atto` `$94.90/yr`) | **Tuyệt đối `0đ`** (`SwiftData` + `CoreLocation`) | **S** |
| **#3** | [`baby tracker`](../data/exports/run_49_baby-tracker.md) *(Run #49)* | **`43.8`** (`child tracker no subscription`) / `37.1` (`baby tracker and sleep`) | **`71.2`** (`WTP 100.0`, `Sev 72.8`, `19` unsolved) | `Baby Tracker.` stale `2023-10` (`$23.99/yr`), `Nara Baby` (`2.99★` Android bị tẩy chay vì `$9.99/mo` / `$99.99`) | **`0đ` cả sync** (`CloudKit CKShare`) | **A+** |
| **#4** | [`photo vault`](../data/exports/run_41_photo-vault.md) *(Run #41)* | **`45.0`** (`photo vault by pixo`) / **`40.9`** (`11/11` mon) | **`69.1`** (`WTP 96.9`, `Sev 61.9`) | `Secret Photo Album ++` stale `2020-02` (`$7.99`), `Converter` lỗi lộ thumbnail | **Tuyệt đối `0đ`** (`CryptoKit` AES-GCM) | **A** |
| **#5** | [`teleprompter`](../data/exports/run_52_teleprompter.md) *(Run #52)* | **`45.8`** / **`45.0`** (`teleprompter app free`, `3` stale) | **`63.3`** (`WTP 82.1`, `Sev 63.7`) | **`5` stale iOS** (`Video Teleprompter` `2022` `$159.99`, `Telepromptr` `2024` `$59.99`, `App for Video` `$6.99/wk`) | **Tuyệt đối `0đ`** (`AVFoundation` + `SFSpeechRecognizer`) | **A** |
| #6 | [`passport photo`](../data/exports/run_42_passport-photo.md) *(Run #42)* | `37.9` (`avg 4.60★`) | **`70.1`** (`WTP 88.9`, `Sev 74.3`) | `Global Passport` (`$6.99/wk` bị tố scam), `Passport Photo Booth` (`3.95★`, `2020`) | **`0đ`** (`Apple Vision` Segmentation) | **A-** |
| #7 | [`migraine tracker`](../data/exports/run_48_migraine-tracker.md) *(Run #48)* | **`49.2`** (`simple migraine tracker app`, `10/12` `<1k` reviews) | **`71.3`** (`WTP 86.5`, `Sev 72.9`) | Nhiều app mới ít review (`3–85` ratings) thu `$3.99–$6.99/wk`, `$59.99/yr` | **`0đ`** (`CMAltimeter` + `SwiftData`) | **A-** |
| #8 | [`recipe manager`](../data/exports/run_53_recipe-manager.md) *(Run #53)* | `41.7` (`avg 4.58★`) | **`69.8`** (`WTP 91.8`, `21` unsolved) | `Mela` (`4.63★`, `912`, `2025-06`), `Scoolinary` (`$69.99–$99.99`), `MyRecipes` (`3.91★`) | **`0đ`** (`JSON-LD` parser + `Vision`) | **A-** |
| #9 | [`sign pdf`](../data/exports/run_43_sign-pdf.md) *(Run #43)* | **`53.2`** (`sign pdf documents`, `4` weak, `avg 4.33★`) | **`73.7`** (`WTP 99.3`, `34` unsolved) | `PDF Editor: Signer` (`$39.99/yr`), `eSign Documents` (`$6.99/wk`) — *Trùng ~50% với `VaultScan` đã build* | **`0đ`** (`PDFKit` + `PencilKit`) | **A- *(Merge VaultScan)*** |
| #10 | [`tape measure`](../data/exports/run_47_tape-measure.md) *(Run #47)* | **`50.7`** (`tape measure`, `avg 4.09★`, `4` weak) | `67.3` (`WTP 83.5`) | `Tape Measure®` (`$4.99/wk`), `Tape Measure+` (`$9.99/wk`), `TapeMeasureCalculator` (`2.20★`, `2020`) | **`0đ`** (`ARKit` / `LiDAR`) | **B** |
| #11 | [`period tracker`](../data/exports/run_50_period-tracker.md) *(Run #50)* | `41.7` (`period tracker without subscription`, `0` `<1k` reviews) | **`72.0`** (`WTP 94.4`, `35` unsolved) | `Period Tracker ·` stale `2023-10` (`$6.99/mo`), `Period & Ovulation` (`$2.99/wk`) | **`0đ`** (Face ID + local) | **B** |
| #12 | [`guitar tuner`](../data/exports/run_39_guitar-tuner.md) *(Run #39)* | `42.5` (`avg 4.60★`) | `66.5` (`WTP 99.0`) | `The Guitar with Songs` (`3.81★`, `$69.99`), `Guitar Tuner!` (`2017`) | **`0đ`** (`vDSP` pitch) | **B** |
| #13 | [`gps speedometer`](../data/exports/run_45_gps-speedometer.md) *(Run #45)* | `42.5` (`avg 4.22★`, `3` weak) | `64.2` (`WTP 86.4`) | `GPS Speedometer- Speed Tracker` (`4.04★`, `$4.99/wk` + quảng cáo dù mua lifetime) | **`0đ`** (`CoreLocation`) | **B-** |
| #14 | [`voice recorder`](../data/exports/run_38_voice-recorder.md) *(Run #38)* | `49.1` *(bị nhiễu bởi `voice recorder call`)* | `67.8` (`WTP 87.1`) | `Voice Recorder HD` (`4.14★`, `$5.99` + IAP mảnh), `Voice Recorder - Memos Record` (`2024-12`) | Tùy góc *(Call record ≠ 0đ)* | **B-** |
| #15 | [`magnifying glass`](../data/exports/run_46_magnifying-glass.md) *(Run #46)* | `50.8` *(nhiễu từ khóa `clipart`)* | `64.7` *(nhiễu Reddit)* | `Magnifying Glass` (`2020`), `w/ Light Pro` (`2018`) — Apple có sẵn `Magnifier` | **`0đ`** | **Skip** |
| #16 | [`qr code scanner`](../data/exports/run_44_qr-code-scanner.md) *(Run #44)* | `37.5` (`0` weak, `0` `<1k` reviews) | `57.2` (`WTP 78.4`) | `Qr-Code Scanner & Creator App` (`2022`, `$7.99/wk`) — Apple Camera quét sẵn | **`0đ`** | **Skip** |

---

## Phần 3: Top 5 Ngách Ưu Tiên Build Tiếp (Tier S & A)

### 1. `White Noise / Procedural Sleep Sound Machine` ([Run #40](../data/exports/run_40_white-noise.md)) — **Tier S**
- **ASO Keywords mục tiêu:** `white noise machine without subscription` (`43.8`, `10/12` monetized, `3` stale), `best white noise app` (`40.4`), `white noise fan free` (`39.2`, `3` stale), `white noise baby sleep` (`36.4`, `3` stale).
- **Đối thủ yếu / bỏ hoang / thu phí quá đáng:**
  - `Sleep Sounds White Noise, Rain` (iOS `4.75★`, `35,681` ratings, stale từ `2024-03-04`, IAP lên tới `$59.99`).
  - `Sleep Machine` (iOS `4.73★`, `3,018` ratings, `$3.99` + IAP, bỏ hoang từ `2021-02-14`, Weakness `49.0`).
  - `White Noise Ambience Lite` (iOS `4.72★`, `3,410` ratings, `$2.99/mo` / `$19.99/yr`, stale `2025-08-07`).
  - `Noise Machine - Green, White` (Android `4.55★`, `4,060` ratings, IAP lên tới `$99.99`).
- **Trích dẫn `1★–3★` thật:**
  - `[ios:Sleep Sounds White Noise, Rain — 1★ (pain 68)]`: *"I made an attempt to sign up for a seven day free trial on this app. I was immediately charged the full 5999 price out of my bank account without my seven day free trial..."*
  - `[ios:White Noise Ambience Lite — 1★ (pain 60)]`: *"Use this app if you want something to jar you awake multiple times in the middle of the night... it will go through phases of suddenly going silent."*
  - `[android:Noise Machine - Green, White — 2★ (pain 76)]`: *"the subscription pricing is wildly exorbitant, coming out to $15/week or $60/month."* / *(1★ pain 74)*: *"Lifetime purchase invalidated. They want a subscription now."*
  - `[android:Noise Machine - Green, White — 1★ (pain 51)]`: *"Required internet connection to verify purchase is terrible when traveling which is when I need this app the most."*
- **Tech Stack `0đ` server & MVP:** `AVAudioEngine` + `AVAudioSourceNode` sinh âm thanh trắng/hồng/nâu/xanh lá/quạt **bằng thuật toán thời gian thực** (dung lượng app nhỏ, **không bao giờ có tiếng "khựng" lặp file** lúc nửa đêm!) + crossfade lossless loop cho mưa/sóng + `AVAudioSession` playback nền + timer tắt êm dịu (`fade-out`) + **100% offline, không bao giờ kiểm tra server khi mở máy bay**.
- **Định giá:** **Free** (White/Pink/Brown/Green noise + timer ngủ, 0 quảng cáo, 0 tiếng động làm giật mình) | **Pro Lifetime `$9.99`** (trộn tối đa 6 lớp âm thanh, tinh chỉnh EQ/tần số cho ù tai/trẻ sơ sinh, lịch hẹn giờ tự động, Widget).

---

### 2. `Work Hours & Shift Paycheck Tracker` ([Run #51](../data/exports/run_51_work-hours-tracker.md)) — **Tier S**
- **ASO Keywords mục tiêu:** `best work hours tracker app` (**`47.1`**, `9/12` monetized, **`5` app `<4.2★`**, avg `4.40★`), `work hours tracker app free` (`44.2`, `4` weak), `work hours tracker - cloq` (`43.3`, avg `4.22★`, `5` weak), `work hours tracker: pay & ot` (`38.6`).
- **Đối thủ yếu / bỏ hoang / mất dữ liệu:**
  - `Hours - Tracker & Time Clock` (iOS `4.56★`, `16,280` ratings, **bỏ hoang từ `2020-11-26`**, IAP `$2.99/mo` / `$29.99/yr`, Weakness `45.0`).
  - `Hours Keeper: Time Tracker` (iOS `4.07★`, `1,438` ratings, `$1.99/mo` / `$29.99`, Weakness `36.1`).
  - `Atto: Time Tracking & Shifts` (iOS `4.58★`, `3,921` ratings, thu `$9.95/mo` hoặc `$94.90/năm` mỗi user).
  - `Hours Tracker Time Tracking` (Android `3.57★`, `6,421` ratings, `$2.99–$47.99`, Weakness `51.1`).
- **Trích dẫn `1★–3★` thật:**
  - `[ios:Hours Keeper: Time Tracker — 1★ (pain 82)]`: *"Was great, but then ruined it with too many pop up ads — Now, there are just too many ads that made it unusable."*
  - `[ios:Hours Keeper: Time Tracker — 1★ (pain 55)]`: *"BEWARE! STILL SO AMGRY MY 2022 DATA WAS ERASED AND NO REMEDY."*
  - `[ios:Hours - Tracker & Time Clock — 1★ (pain 87)]`: *"Paid web app unusable after 5 weeks, IOS app buggy — the IOS app displays an intrusive banner, also demanding that I pay for an upgrade."*
  - `[android:Hours Tracker Time Tracking — 1★ (pain 70)]`: *"Subscription based apps automatically get 1 star and uninstalled. Especially an app like this that should be $10 all in one time fee. $60 a year? Seriously?"*
- **Tech Stack `0đ` server & MVP:** `SwiftData` + `CloudKit` (sync iCloud riêng tư, zero mất dữ liệu), `CoreLocation` geofence tự nhắc/bấm giờ khi tới chỗ làm, `ActivityKit` Live Activities (đồng hồ ca làm ngay trên Lock Screen & Dynamic Island), tính tự động nghỉ trưa không lương, tăng ca (`OT 1.5x/2x`), ca xuyên đêm, chọn **ngày bắt đầu tuần tính lương tùy ý** (giải quyết phàn nàn thật của user trả lương thứ Năm/2 tuần/nửa tháng), ước tính lương sau thuế, xuất bảng chấm công **PDF + CSV** cho kế toán/chủ thầu.
- **Định giá:** **Free** (1 công việc, bấm giờ + lịch sử + quy tắc OT cơ bản, 0 quảng cáo) | **Pro Lifetime `$12.99`** (không giới hạn job/khách hàng, geofence GPS, ước tính thuế/tip, xuất PDF/CSV chuyên nghiệp, Widget & Live Activities).

---

### 3. `Baby Tracker & Partner Sync Log` ([Run #49](../data/exports/run_49_baby-tracker.md)) — **Tier A+**
- **ASO Keywords mục tiêu:** `child tracker no subscription` (`43.8`), `baby tracker and sleep` (`37.1`, `2` weak), `baby tracker: newborn log` (`31.8`), `baby tracker log: babyday` (`31.2`).
- **Cơ hội thời điểm vàng (`2026`):** `Nara Baby & Pregnancy Tracker` (vốn nổi tiếng vì miễn phí) vừa chuyển sang bắt buộc subscription `$9.99/tháng` hoặc `$99.99` (tụt xuống **`2.99★`** trên `7,404` reviews!), gây làn sóng phụ huynh di cư hàng loạt. Trên iOS, `Baby Tracker.` (`4.62★`, `2,836` ratings, `$23.99/yr`) đã **bỏ hoang từ `2023-10-03`** và dính nhiều `1★–3★` vì lỗi timer & quảng cáo đè màn hình.
- **Trích dẫn `1★–3★` thật:**
  - `[ios:Baby Tracker. — 3★ (pain 57)]`: *"Once the subscription started and I began paying, the app timer no longer worked for feedings... Also, it is stuck on the 'right' breast for last fed even if I mark that the left was..."*
  - `[ios:Baby Tracker. — 1★ (pain 45)]`: *"I own the pro account but every few days a banner will appear at the top of my screen that advertises the pro account. When this banner is present I cannot add and feeds, diaper changes, or log sleep."*
  - `[android:Nara Baby — 1★ (pain 45)]`: *"I was devastated when it was no longer free and cost $70. If it was a one-time charge of like $10 I would consider it..."*
- **Tech Stack `0đ` server & MVP:** `SwiftData` + **`CloudKit CKShare`** (cho bố, mẹ, ông bà đồng bộ realtime cữ bú/tã/giấc ngủ bằng chính iCloud của gia đình — **server `0đ`**, không cần tài khoản bên thứ 3) + **`ActivityKit` Live Activities** (bấm giờ bú trái/phải và ngủ ngay ngoài Lock Screen bằng 1 tay khi đang bế con) + `UIGraphicsPDFRenderer` xuất báo cáo khám nhi khoa + bản backup JSON.
- **Định giá:** **Free** (theo dõi 1 bé đầy đủ bú/tã/ngủ cục bộ, 0 quảng cáo) | **Pro Lifetime `$12.99`** (đồng bộ gia đình qua iCloud `CKShare`, nhiều bé, biểu đồ tăng trưởng WHO, xuất PDF cho bác sĩ nhi, Live Activities & Widget).

---

### 4. `Local Encrypted Photo & Document Vault` ([Run #41](../data/exports/run_41_photo-vault.md)) — **Tier A**
- **ASO Keywords mục tiêu:** `photo vault by pixo` (`45.0`), `photo vault` (`40.9`, `11/11` monetized), `photo vault app` (`40.5`), `simple photo gallery app` (`37.7`, `avg 4.36★`).
- **Đối thủ yếu / bỏ hoang / rò rỉ UI:**
  - `Secret Photo Album ++` (iOS `4.65★`, `14,304` ratings, **bỏ hoang từ `2020-02-26`**, `$7.99` Lifetime bị lỗi kẹt chuyển ảnh sau khi mua).
  - `Converter: Hidden Photo Vault` (iOS `4.86★`, `3,655` ratings, IAP `$19.99`, dính lỗi lộ ảnh mờ trong màn hình chuyển app iOS).
  - `Gallery: Photo Vault & Cleaner` (iOS `4.26★`, `4,793` ratings, Weakness `32.7`).
- **Trích dẫn `1★–3★` & Cộng đồng thật:**
  - `[hackernews:comment]`: *"I was looking for a 'photo vault' app the other day, basically a place to store photos that is password protected. I didn't need cloud storage..."*
  - `[reddit:ios (29 score)]`: *"I want a photo vault where I can keep multiple random albums with random important shit like banking info and other stuff that I'd rather not have sitting in my photos..."*
  - `[ios:Secret Photo Album ++ — 1★ (pain 50)]`: *"paying $7/99 for the premium one . No I want to transfer picture from my gallery to the app , it stay idle c won't do a thing."*
  - `[ios:Converter: Hidden Photo Vault — 3★ (pain 26)]`: *"while you are inside the app watching a picture and decide to scroll from the bottom... the previous pictures shows blurred."*
- **Tech Stack `0đ` server & MVP:** `CryptoKit` (`AES.GCM`) mã hóa từng file ảnh/video/PDF trong Sandbox với `.completeFileProtection` + `LocalAuthentication` (Face ID / PIN) + **Màn che đen ngay lập tức khi `scenePhase != .active`** (fix lỗi lộ app switcher) + **Decoy PIN Vault** (mở kho giả nếu bị ép mở máy) + **Gói backup `.vault` mã hóa xuất ra iCloud Drive / Files** (giải quyết nỗi sợ mất sạch ảnh khi đổi iPhone hoặc mang đi Apple Genius Bar).
- **Định giá:** **Free** (tối đa 50 ảnh/video, mã hóa AES-GCM cục bộ, Face ID, 0 quảng cáo) | **Pro Lifetime `$11.99`** (không giới hạn dung lượng & album, video playback mượt, Decoy PIN, ảnh chụp kẻ nhập sai mật khẩu, xuất/nhập gói `.vault` mã hóa).

---

### 5. `Voice-Scroll Teleprompter & 4K Creator Cam` ([Run #52](../data/exports/run_52_teleprompter.md)) — **Tier A**
- **Bệ phóng từ Wave 1:** `PromptSmart Pro - Teleprompter` bán giá **`$29.99` + IAP** (`4.62★`, `12,195` ratings) ngay trong Top Paid Photo (`Run #34`).
- **ASO Keywords mục tiêu:** `teleprompter by prof. hornet` (`45.8`), `teleprompter app free` (`45.0`, `3` stale), `best teleprompter app` (`42.9`, `2` stale), `plainprompt: teleprompter` (`39.6`, `avg 4.41★`).
- **Đối thủ yếu / bỏ hoang / giá cắt cổ:**
  - `Video Teleprompter` (iOS `4.75★`, `6,711` ratings, **bỏ hoang từ `2022-07-16`**, IAP lên tới **`$59.99–$159.99`**!).
  - `Telepromptr` (iOS `4.62★`, `1,377` ratings, stale từ `2024-12-12`, IAP **`$19.99–$59.99`**).
  - `Teleprompter App for Video` (iOS `4.72★`, `122` ratings, **`$6.99/week`** / `$49.99/yr`).
- **Trích dẫn `1★–3★` thật:**
  - `[ios:Telepromptr — 1★ (pain 64)]`: *"I tried the free version and liked it so I paid to upgrade. Then I found out that my IPad, an older model, is not compatible with the latest Drop Box app, so I couldn't import scripts..."*
  - `[ios:Telepromptr — 3★ (pain 41)]`: *"speed 12 is too slow for my talent, and speed 13 is too fast."*
  - `[ios:Teleprompter App for Video — 1★ (pain 35)]`: *"Sao mà lưu cũng bắt mua vậy má?"* (chặn cả lưu video vừa quay!).
  - `[android:Nano Teleprompter — 3★ (pain 58)]`: *"missing a key feature: voice-controlled teleprompting. I would be happy to pay a (one time) upgrade fee for this. All smartphones already contain speech-recog..."*
- **Tech Stack `0đ` server & MVP:** `AVCaptureSession` quay 4K với khung chữ đặt **sát cụm camera/Dynamic Island** (tối ưu eye-contact) + **`SFSpeechRecognizer` chạy on-device** tự cuộn chữ theo đúng tốc độ nói của người quay + thanh tốc độ siêu mịn theo **WPM chính xác từng đơn vị** + import trực tiếp `.txt`, `.md`, `.rtf`, `.docx`, `.pdf` qua `UIDocumentPickerViewController` (không phụ thuộc Dropbox SDK cũ) + chế độ Mirror (cho kính teleprompter rời) + nút điều khiển Bluetooth / Apple Watch.
- **Định giá:** **Free** (import/soạn script, cuộn tốc độ chuẩn & quay HD không watermark) | **Pro Lifetime `$14.99`** (Voice-Activated Scroll on-device, quay 4K, chế độ Mirror, điều khiển Bluetooth/Watch, iCloud sync script).

---

### Các ứng viên Tier A- (Rất tốt để làm đợt kế tiếp hoặc ghép tính năng)
- **`Passport & ID Photo Maker`** ([Run #42](../data/exports/run_42_passport-photo.md)): Pain **`70.1` (`WTP 88.9`)**. Đối thủ iOS `Global Passport Photo Maker` bị chửi nặng vì `$6.99/tuần` và lỗi xóa nền server. App `0đ` dùng `VNGeneratePersonSegmentationRequest` + `VNDetectFaceLandmarksRequest` kiểm chuẩn tỷ lệ đầu/mắt cho 100+ quốc gia, xuất trang `4×6` in ở hiệu thuốc với giá **`$4.99–$7.99` trả 1 lần**. Điểm trừ duy nhất: ASO đầu bảng `37.9` khá chật (`avg 4.60★`).
- **`Migraine & Barometric Pressure Diary`** ([Run #48](../data/exports/run_48_migraine-tracker.md)): ASO dễ thở nhất nhóm y tế (**`49.2`**, `10/12` app dưới `1k` reviews), Pain **`71.3` (`WTP 86.5`)**. Kết hợp cảm biến áp suất khí quyển `CMAltimeter` + giao diện tối chống chói mắt cho người đang đau nửa đầu (photophobia-safe UI) + xuất báo cáo PDF có ngày giờ cho bác sĩ thần kinh.
- **`Subscription-Free Recipe Manager`** ([Run #53](../data/exports/run_53_recipe-manager.md)): Pain **`69.8` (`WTP 91.8`)**, được kiểm chứng kép từ `topgrossing:6023` (`Potto` `$10/tuần`, `MyRecipes` `3.91★`). Parsing công thức từ URL blog qua Schema.org `JSON-LD` + scan sách nấu ăn bằng `Vision` OCR + tự gộp danh sách đi chợ + sync `iCloud`.
- **`Fill & Sign PDF Forms`** ([Run #43](../data/exports/run_43_sign-pdf.md)): Đạt điểm thô cao nhất bảng (`ASO 53.2`, `Pain 73.7`, `WTP 99.3`) vì người dùng căm ghét `$14.99/tháng` và `$6.99/tuần` chỉ để ký hợp đồng/điền form 1 lần. **Tuy nhiên, sản phẩm `VaultScan` (`pdf-scanner-ios`) đã build sẵn module ký PDF, gộp PDF, đặt mật khẩu và OCR.** Khuyến nghị tốt nhất: **nâng cấp `VaultScan v2`** bổ sung AcroForm field filling (chữ viết, dấu tích, ngày tháng, thư viện chữ ký tái sử dụng) để đánh chiếm thêm từ khóa `sign pdf documents` thay vì tách app mới trùng lõi.

---

## Phần 4: Các ngách nên Bỏ Qua / Cẩn Trọng (và lý do)

1. **`QR Code Scanner` ([Run #44](../data/exports/run_44_qr-code-scanner.md)) — SKIP:**
   - Camera mặc định iOS và Control Center *Code Scanner* đã giải quyết miễn phí 95% nhu cầu quét QR thông thường. Điểm ASO `max_kw_opp` chỉ đạt **`37.5/100`** (`0` app yếu, `0` app ít review `<1k`, `avg 4.66★`). Khó thu phí Lifetime nếu không đánh cực hẹp vào B2B kiểm kho hàng loạt (`CSV batch inventory`).
2. **`Magnifying Glass` ([Run #46](../data/exports/run_46_magnifying-glass.md)) — SKIP (False Positive):**
   - Dù ASO top đạt `50.8`, kiểm tra dữ liệu cho thấy điểm bị kéo lên bởi từ khóa nhiễu **`magnifying glass clipart`** (`7` app cũ), và 100 bài Reddit dính rất nhiều post lạc đề (`ValveIndex`, `windowsinsiders`, `nosleep`). Hơn nữa Apple đã tích hợp sẵn app hệ thống **Magnifier** rất mạnh ngay trên iOS.
3. **`Voice Recorder` ([Run #38](../data/exports/run_38_voice-recorder.md)) — CẨN TRỌNG (`Tier B-`):**
   - Từ khóa ASO cao nhất `voice recorder call` (`49.1`) thực chất là ngách **ghi âm cuộc gọi** (trên iOS đòi hỏi VoIP 3 chiều có server tốn phí hoặc dùng tính năng ghi âm gốc của iOS 18.1+, không phù hợp mô hình `0đ` server). Ngoài ra Apple Voice Memos đã có sẵn ghi âm + chép lời miễn phí, còn ngách trả phí có `Whisper Notes` (`$7.99`) và `Aiko` (`$24.00`) đang giữ `4.68–4.69★`. Chỉ khả thi nếu làm app ghi âm bài giảng/họp offline siêu gọn với bookmark & tăng tốc độ `1.5x–2x`.
4. **`GPS Speedometer` ([Run #45](../data/exports/run_45_gps-speedometer.md)) — CẨN TRỌNG (`Tier B-`):**
   - Dù `Speedometer Simple` (`4.65★`, `134.3k` ratings) chứng minh có tiền trong Top Grossing Navigation (`Run #37`), nhưng ASO `max_kw_opp` chỉ ở mức trung bình (`42.5`), và phần review iOS của `GPS Speedometer- Speed Tracker` (`4.04★`) cho thấy nhiều user tải nhầm vì tưởng là app... **fake vị trí GPS** (*"you cannot change your GPS location"*), dễ dẫn đến tỷ lệ `1★` oan.
5. **`Tape Measure` ([Run #47](../data/exports/run_47_tape-measure.md)) — CẨN TRỌNG (`Tier B`):**
   - ASO rất mở (`50.7`, `avg 4.09★`), nhưng Apple có sẵn app **Measure** cài mặc định, và đo AR chính xác đòi hỏi cảm biến **LiDAR** (chỉ có trên dòng iPhone Pro) — trên máy thường ARKit dễ trôi mốc gây `1★` phàn nàn sai số.
6. **`Period Tracker` ([Run #50](../data/exports/run_50_period-tracker.md)) — CẨN TRỌNG (`Tier B`):**
   - Nhu cầu bảo mật dữ liệu chu kỳ khỏi server/quảng cáo rất thật (`Pain 72.0`, `WTP 94.4`), nhưng top đầu Store cực kỳ chật chội (`Period Tracker by GP Apps` `4.82★` `79.8k`, `Glow Eve` `114k`, `0` app dưới `1k` reviews ở từ khóa chính, `max_kw_opp 41.7`) cộng thêm Apple Health Cycle Tracking miễn phí.
7. **`Guitar Tuner` ([Run #39](../data/exports/run_39_guitar-tuner.md)) — CẨN TRỌNG (`Tier B`):**
   - Dễ build `0đ` (`vDSP`), có user ghét `GuitarTuna` / `Guitar Tuner` thu `$8/tuần`, nhưng `max_kw_opp` chỉ `42.5` (`avg 4.60★`) và `GuitarTuna` (`4.78★`, `150.4k` ratings) đang chiếm thị phần rất chắc.

---

## Phần 5: Đối chiếu nhanh với backlog cũ chưa build (`Runs #1–#31`)

So với các ngách tiềm năng từ đợt quét cũ chưa triển khai app:

| Nhóm | Ngách cũ chưa build (Run) | ASO Gap | Pain Opp (WTP) | Đánh giá so với Top 5 mới (`#40, #51, #49, #41, #52`) |
|---|---|---:|---:|---|
| `0đ` Server mạnh | `wifi analyzer` *(Run #31)* | `48.8` | `63.8` (`82.9`) | **Hạn chế iOS:** Apple khóa quét phổ Wi-Fi xung quanh (`NEHotspotHelper` cần entitlement đặc biệt), kém xa `white noise` hay `work hours tracker`. |
| `0đ` Server mạnh | `receipt scanner` *(Run #28)* | `47.5` | `69.0` (`84.7`) | **Ngang nhóm Tier A-:** Rất hợp `0đ` (Apple Vision OCR + SwiftData), nên xếp ngay sau Top 5 mới (hoặc làm cặp đôi kế toán cá nhân cùng `work hours tracker`). |
| `0đ` Server mạnh | `mileage tracker` *(Run #27)* | `41.3` | `69.3` (`93.6`) | **Ngang `work hours tracker` (`#51`):** `CoreLocation` + `CMMotionActivityManager` đều `0đ`, nhưng `work hours tracker` có ASO tốt hơn (`47.1` vs `41.3`) và dễ bán rộng hơn ở cả nhân viên làm ca lẫn freelancer. |
| `0đ` Server mạnh | `intermittent fasting` *(Run #25)* | `41.7` | `73.1` (`96.5`) | **Rất sát `white noise` (`#40`) & `baby tracker` (`#49`):** Cùng dạng subscription fatigue (`$10–$30/tháng` cho cái đồng hồ đếm ngược), xứng đáng đứng ngang nhóm **Tier A+** nếu làm bộ đôi Health cùng `PulseLog`. |
| `0đ` Server mạnh | `pill reminder` *(Run #24)* | `40.4` | `62.7` (`81.2`) | **Thua `baby tracker` & `work hours tracker`:** Apple Health Medications miễn phí đã lấy bớt tệp phổ thông; `baby tracker` có WTP (`100.0`) và nhu cầu `CloudKit CKShare` hai bố mẹ cao hơn hẳn. |
| Cần API / Phần cứng | `smart printer` (`#8`), `package tracker` (`#6`), `plant identifier` (`#20`), `flight tracker` (`#21`) | `40.0–49.4` | `64.1–71.0` | **Khác luận điểm `0đ` server:** Đều cần API trả phí hoặc test phần cứng đa hãng, chỉ phù hợp nếu chấp nhận mô hình thu subscription. |
| Quá chật | `invoice maker` (`#1`), `calorie tracker` (`#13`) | `35.0–36.5` | `74.2–74.4` | ASO quá đặc (`avg 4.7★+`), khó leo top tự nhiên hơn hẳn Top 5 mới. |

### Kết luận khuyến nghị hành động
Nếu triển khai ngay đợt app SwiftUI `0đ` server tiếp theo (cùng mô hình Lifetime `$9.99–$14.99` như `Kanso` / `DecibelLab` / `ClipSlim`), thứ tự ROI cao nhất là:
1. **`White Noise` (Procedural Sleep Sound Machine)** — ít rủi ro kỹ thuật nhất, `7` đối thủ iOS bỏ hoang, thị trường ghét subscription `$15/tuần` & `$59.99`.
2. **`Work Hours Tracker` (Shift, Overtime & Geofence Timecard)** — ASO gap đẹp (`47.1`, `5` đối thủ yếu), đối thủ lâu năm chết từ `2020`, WTP cao từ người lao động/freelancer cần xuất PDF/CSV.
3. **`Baby Tracker` (CloudKit Partner Sync + Live Activities)** — tận dụng đúng làn sóng phụ huynh rời bỏ `Nara Baby` (`2.99★`) khi bị ép subscription `$9.99/mo`.
4. **`Photo Vault` (AES-GCM + Decoy PIN + Encrypted Backup)** — giải quyết lỗ hổng lộ preview & mất ảnh khi đổi máy của các app bỏ hoang từ `2020`.
5. **`Teleprompter` (Voice-Scroll 4K Creator Cam)** — bán giá cao (`$14.99–$19.99` Lifetime, ăn theo benchmark `$29.99` từ `toppaid:photo`), nhiều đối thủ bỏ hoang từ `2022–2024`.
