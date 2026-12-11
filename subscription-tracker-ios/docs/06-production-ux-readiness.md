# Kanso — Đánh giá UX thực tế & Mức sẵn sàng phát hành App Store (`06-production-ux-readiness.md`)

> **Người viết:** `prod-ux-auditor` (Principal iOS Product Designer & App Store Release Engineer)
> **Phạm vi:** Toàn bộ source `App/`, `Shared/`, `WidgetExtension/`, `scripts/generate_project.rb`, `AppStoreMetadata/` + 13 ảnh chụp Simulator thật (iPhone 17 Pro, iOS 26.3.1) trong `brain/2b64a3a9-…/screenshots/` + 1 ảnh iPad 13" trong `AppStoreMetadata/screenshots/ipad-13-2064x2752/`.
> **Nguyên tắc:** Không sửa code. Mọi nhận định đều dẫn file + số dòng. Phần nào **không** kiểm chứng được thì ghi rõ.

---

## TL;DR

| Hạng mục | Kết luận |
|---|---|
| **UX tổng thể** | **7.5/10** — Không khó dùng. Luồng chính (thêm gói → thấy hạn hủy → mở Cancel Guide) rõ và ít bước. Phần còn kém: các lỗi trình bày (chữ bị cắt, ký tự lỗi `[?]`, độ tương phản ở Dark mode), Settings bị dồn quá nhiều thứ, và vài con số/nhãn dễ gây hiểu lầm. |
| **Sẵn sàng production?** | **🔴 CHƯA** — sản phẩm đã gần xong, nhưng **khâu phát hành chưa đạt**: thiếu Privacy Manifest, domain `kanso.app` **không phân giải DNS** (Privacy Policy URL và email hỗ trợ đều chết), luồng IAP có **lỗ hổng cho Pro miễn phí** khi RevenueCat key vẫn là placeholder, và metadata nhắc "Google Play" 48 lần. |
| **Ước lượng công** | P0: khoảng 1.5–2 ngày dev + 0.5–1 ngày thiết lập App Store Connect. P1: khoảng 3–4 ngày. |

---

## Phần 1: Đánh giá trải nghiệm người dùng (UX) trên từng màn hình — Có khó dùng không?

**Trả lời thẳng:** **Không khó dùng.** Người dùng phổ thông có thể thêm một gói trong ~3 chạm (Catalog → chọn dịch vụ → Lưu) và thấy ngay "còn 16 giờ" kèm nút Hủy. Điểm mạnh nhất là **Trial Radar + Cancel Guide**: app trung thực, không hứa "tự động hủy". Điểm yếu tập trung ở **lớp hoàn thiện (polish)** và **mật độ thông tin** ở Radar/Settings.

### 1.1 Onboarding — `01_onboarding.png` — **8/10**
- ✅ **Tốt:** 3 trang, có nút Skip, thông điệp giá trị rất mạnh ("Never pay for a forgotten trial again"), badge "100% On-Device · No Bank Login Required" tạo niềm tin ngay. CTA lớn, dễ chạm.
- ⚠️ **Điểm ma sát:**
  - Thẻ mock bị ngắt dòng xấu: `Renews at $19.99/` ↵ `mo tomorrow` ([OnboardingFlowView.swift#L122](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift#L122)).
  - Khoảng 40% chiều cao phía dưới bỏ trống; nội dung dồn lên trên, nhìn chưa cân.
  - Toggle "Smart Trial Reminders" **mặc định BẬT** ([L11](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift#L11)) nên hộp xin quyền thông báo của hệ thống bật lên ngay khi bấm "Get Started" ([L405-L410](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift#L405-L410)), **trước khi** người dùng có dữ liệu nào. Trong khi đó [MainTabView.swift#L88](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/MainTabView.swift#L88) đã có pre-prompt hay hơn (hỏi sau khi lưu gói đầu tiên). Hai logic chồng nhau và tỷ lệ đồng ý sẽ thấp hơn.

### 1.2 Radar (Light / Dark / Tiếng Việt) — `02`, `03`, `04` — **7/10**
- ✅ **Tốt:** Phân cấp thị giác rõ: tổng chi tiêu → Trial Radar (đỏ/cam theo mức khẩn) → danh sách. Số tiền lớn, `monospacedDigit`. Bản tiếng Việt + VND (`1.350.938 ₫ / tháng`) hiển thị chuẩn, các pill **tự xuống dòng đẹp** nhờ `ViewThatFits`.
- ❌ **Điểm ma sát thấy rõ trên ảnh:**
  1. **Pill bị cắt chữ ở EN:** `5 acti…` / `2 tri…`. Nguyên nhân: `ViewThatFits` coi `metricsRow` là "vừa" vì các pill có `.lineLimit(1)` cho phép cắt chữ, nên không bao giờ rơi sang phương án VStack ([HeroSpendCard.swift#L63-L71](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/HeroSpendCard.swift#L63-L71), [L146-L154](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/HeroSpendCard.swift#L146-L154)). Cách sửa: thêm `.fixedSize()` cho từng pill.
  2. **Dark mode: nút "Cancel Guide" gần như không đọc được.** Chữ trắng trên nền `#FBBF24` có tỷ lệ tương phản khoảng **1.7:1**, trên nền `#F87171` khoảng **2.8:1**; WCAG yêu cầu tối thiểu 4.5:1 ([ThemeColors.swift#L28](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/ThemeColors.swift#L28), [L34](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/ThemeColors.swift#L34), [RadarDashboardView.swift#L742](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Radar/RadarDashboardView.swift#L742)). Ở Dark mode nên dùng chữ đen/`#1F1300`.
  3. **Cảm giác báo động quá mức:** 2 nút Cancel Guide đỏ/cam rộng full-width chiếm gần nửa màn hình. Phải cuộn mới thấy danh sách "Active & Trials", tức là chỉ thấy 2/7 gói ở màn hình đầu.
  4. **Hai icon trên toolbar** (scan + "+") không có nhãn. Icon scan khó đoán nghĩa với người dùng mới.
  5. **VI:** ngày `11 thg 12, 2026` làm dòng "Sẽ thu…" xuống 2 dòng nên mỗi thẻ cao thêm khoảng 40pt. Thẻ thứ 2 bị Tab Bar che (cuộn được, nhưng màn hình đầu kém hiệu quả).
  6. Badge "Saved $455.28/yr" đến từ **dữ liệu mẫu** (2 gói đã hủy giả lập). Người dùng nạp sample data sẽ thấy "tiết kiệm" ảo (xem P1-5).

### 1.3 Thêm gói → Smart Scan — `05_quick_add_scanner.png` — **8.5/10**
- ✅ **Tốt nhất app về độ rõ ràng:** segmented `Catalog | Smart Scan | Custom`, 1 CTA chính, hướng dẫn 2 bước, badge riêng tư, có link "Preview Sample Apple Subscriptions Import" để thử mà không tốn lượt scan.
- ⚠️ **Ma sát:**
  - Lượt scan miễn phí duy nhất **bị trừ ngay khi parse thành công**, kể cả khi user đã đủ 5/5 gói và sau đó bị đẩy sang paywall ([QuickAddSheetView.swift#L684-L693](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Add/QuickAddSheetView.swift#L684-L693)). Người dùng mất lượt mà không nhận được gì, rất dễ bị đánh giá 1 sao.
  - OCR không bắt được giá thì vẫn import với `amount = 0` ([L715](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Add/QuickAddSheetView.swift#L715)), không có cảnh báo trên từng dòng.
  - **Độ chính xác OCR:** `ReceiptParser` dựa trên regex/heuristic (676 dòng, có unit test). Chưa kiểm chứng trên ảnh thật đa ngôn ngữ (ảnh Subscriptions iOS tiếng Việt/Nhật, ảnh hóa đơn chụp nghiêng). Đây là rủi ro chất lượng, không phải rủi ro bị từ chối.
- **Form Custom** (đọc code, không có ảnh): 8 section ([SubscriptionFormView.swift](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Add/SubscriptionFormView.swift)) là khá dài với một app có triết lý "Kanso/giản lược". Nên gom "Cancel URL / Payment label / Notes" vào phần "Nâng cao" thu gọn. **6.5/10**.

### 1.4 Lịch — `06_calendar.png` — **7.5/10**
- ✅ Lưới tháng sạch, có Total due / Remaining / Trials, danh sách theo ngày ngay bên dưới.
- ⚠️ **Ma sát:**
  - **Không có chú thích màu chấm** (đỏ/xanh lá/xanh dương), người dùng phải tự đoán.
  - **Hai con số "tháng" mâu thuẫn:** Radar ghi `$53.72/mo`, Lịch ghi `Total due $89.47`. Lịch tính cả gói dùng thử sắp chuyển phí và gói năm đến hạn trong tháng, Radar thì quy đổi về tháng. Về logic thì đúng, nhưng nhãn không giải thích nên người dùng sẽ thấy "app tính sai".

### 1.5 Cancel Guide — `07_cancel_guide.png` — **8.5/10**
- ✅ Đây là tính năng khác biệt của app: trung thực, chọn kênh thanh toán, CTA "Open Apple Subscriptions", checklist 3 bước.
- ⚠️ **Ma sát:**
  - Chip `Direct Web` bị cắt ở mép phải, không có gradient/gợi ý rằng có thể cuộn ngang ([CancelGuideSheetView.swift#L137-L143](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Detail/CancelGuideSheetView.swift#L137-L143)).
  - Chạm chip là **ghi đè ngay `item.billingPlatform`** ([L143](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Detail/CancelGuideSheetView.swift#L143)): chỉ xem thử cũng làm đổi dữ liệu, kéo theo đổi deadline 24h.
  - Nút chốt "I've Canceled It — Mark Canceled" nằm dưới màn hình đầu, phải cuộn qua 3 thẻ checklist.

### 1.6 Insights (Pro / Free bị khóa) — `08`, `09` — **8/10** & **7.5/10**
- ✅ Donut chart đẹp, legend có % và số tiền; bản Free dùng blur teaser là pattern chuyển đổi tốt.
- ⚠️ **Nhãn gây hiểu lầm:** tiêu đề `Money Saved So Far` (đã tiết kiệm **tới nay**), nhưng phụ đề lại là `Annualized savings…` (**dự phóng 12 tháng**) ([InsightsView.swift#L199](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Insights/InsightsView.swift#L199), [L219](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Insights/InsightsView.swift#L219)). Hủy hôm qua mà đã "tiết kiệm $240" là phóng đại. Nên đổi thành "Projected yearly savings".
- ⚠️ Bản Free: nút `Unlock Kanso Pro` sát/chạm Liquid Glass Tab Bar.

### 1.7 Paywall (EN / VI) — `10`, `12` — **7.5/10**
- ✅ Giá rõ, Lifetime được chọn sẵn, có `Restore` ở góc phải, ghi chú "No account required", nút CTA dính đáy có kèm giá. Bản VI dịch tự nhiên.
- ⚠️ **Ma sát / rủi ro duyệt:**
  - **Điều khoản tự gia hạn + link Terms/Privacy nằm dưới cùng, sau bảng so sánh** ([PaywallView.swift#L307-L339](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L307-L339)). Trên ảnh, cả hai đều **không thấy** ở màn hình đầu. Dòng auto-renew chỉ hiện khi đã chọn Annual (xem P0-8).
  - Tiêu đề "Stop subscription fatigue—**pay once**" ([L103](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L103)) nhưng màn hình lại bán **gói thuê bao năm**, thông điệp tự mâu thuẫn.
  - Ảnh VI hiển thị **`$14.99` / `$10.00` bằng USD**. Đây là giá cứng fallback ([RevenueCatManager.swift#L318-L339](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L318-L339)). Ở production, nếu tải product thất bại thì người dùng Việt Nam vẫn thấy giá USD **sai**, vì giá thật ở storefront VN là ₫.
  - Chiến lược giá: Annual $10 so với Lifetime $14.99 nghĩa là Lifetime hoàn vốn chỉ sau 1.5 năm, Annual gần như chỉ là gói mồi. Đây là lựa chọn kinh doanh hợp lệ, nhưng nên biết rằng doanh thu định kỳ sẽ gần bằng 0.

### 1.8 Settings (EN / VI) — `11`, `13` — **6.5/10** (màn hình yếu nhất)
- ❌ **Ký tự lỗi `[?]`** hiện giữa nhãn "App Language" và giá trị, ở cả EN lẫn VI. Nguồn là `Text(currentLang.flag)` với emoji 🌐 ([SettingsView.swift#L81-L92](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L81-L92), [Shared/L10n.swift#L33](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/L10n.swift#L33)). Byte trong source đúng (`F0 9F 8C 90`), nên có thể do font của Simulator; **cần xác minh trên máy thật**. Dù vậy emoji 🌐 vẫn trùng nghĩa với icon `globe` ngay bên trái, nên bỏ đi.
- ❌ Giá trị bị cắt: `System Def…` / `Mặc định hệ thố…`; bản VI còn làm nhãn xuống 2 dòng.
- ⚠️ "App Language" đặt trong section **"Currency & Exchange Rates"** là sai nhóm.
- ⚠️ Dòng `Manual FX Rate Overrides — Dec 2026`: giá trị "Dec 2026" khó hiểu (ý là ngày của bảng tỷ giá), lại là **chuỗi cứng** ([L123](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L123)).
- ⚠️ Export PDF/Excel/CSV (tính năng Free đáng giá) nằm **dưới màn hình đầu**, bị Tab Bar che.
- ⚠️ **Thẻ Pro không cho biết gói đang dùng (Lifetime hay Annual) và không có "Manage Subscription"** ([L404-L470](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L404-L470)).
- ⚠️ Nút "Load Sample Subscriptions" vẫn có trong bản production ([L260-L282](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L260-L282)).
- ⚠️ Footer nhắc "Google Play" ([L147](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L147)).

### 1.9 Widget — không có ảnh chụp, chỉ đọc code — **7/10**
- ✅ `containerBackground`, deep link từng item, refresh mỗi giờ ([UpcomingRenewalsWidget.swift#L23-L28](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/WidgetExtension/Sources/UpcomingRenewalsWidget.swift#L23-L28)), app gọi `reloadAllTimelines()` sau mỗi lần sync ([UIHelpers.swift#L145](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/UIHelpers.swift#L145)).
- ⚠️ Widget chỉ có dữ liệu khi App Group `group.com.paktool.subtracker` được provisioning thật. Các bản build trên máy thật hiện tại (#71, #74) **dùng entitlements rỗng**, nên widget trên iPhone thật **chưa từng được kiểm chứng**. Countdown "16h left" chỉ cập nhật mỗi giờ nên có thể lệch tới 59 phút; nên dùng `Text(date, style: .relative)`.

### 1.10 iPad — `AppStoreMetadata/screenshots/ipad-13-2064x2752/01_radar.png` — **6/10**
- Layout iPhone bị **kéo giãn full-width** trên iPad 13": nút Cancel Guide dài khoảng 1800px, dòng chữ rất dài. Toàn bộ source có **0** lần dùng `horizontalSizeClass` và `NavigationSplitView`. Hướng màn hình iPad đã khai báo đủ 4 chiều ([Info.plist#L64](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L64)), nên **không bị từ chối vì thiếu orientation**. Tuy vậy, chạy landscape trên iPad 13" sẽ rất thô.

### 1.11 Tổng hợp tiêu chí ngang

| Tiêu chí | Đánh giá |
|---|---|
| **Tải nhận thức** | Thấp ở Add/Cancel; **cao** ở Radar (4 khối trước danh sách) và Settings (5 section, 15+ dòng). |
| **Số chạm** | Thêm gói từ Catalog: 3 chạm ✅. Hủy gói: Radar → Cancel Guide → Open Apple Subscriptions = 2 chạm ✅. Export PDF: tab Settings → cuộn → chạm = 2 chạm + cuộn ⚠️. |
| **Khả năng khám phá** | Scan icon không nhãn, lịch không có legend, chip Cancel Guide không có gợi ý cuộn ⚠️. |
| **Phân cấp thị giác** | Tốt; riêng Trial Radar đang lấn át phần còn lại. |
| **Dark mode** | Palette ổn; **trượt tương phản ở nút cảnh báo** ❌. |
| **Bố cục tiếng Việt** | Tốt hơn EN ở hero card (tự wrap); kém ở dòng ngày tháng (2 dòng) và Settings (cắt chữ) ⚠️. |
| **Dynamic Type** | 16 chỗ dùng `.system(size:)` cố định trên 10 file (vd. [PaywallView.swift#L104](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L104)), chỉ 6 `accessibilityLabel`. Chưa test cỡ chữ AX ⚠️. |

---

## Phần 2: Đã sẵn sàng Production để upload App Store chưa?

# Verdict: 🔴 **CHƯA**

**Lý do:** Có **ít nhất 3 lỗi chặn upload/duyệt chắc chắn** (Privacy Manifest, Privacy Policy URL chết, metadata nhắc nền tảng khác) và **1 lỗ hổng doanh thu nghiêm trọng** (Pro miễn phí ở chế độ placeholder). Sau khi xử lý hết P0 thì có thể lên **GẦN ĐẠT → ĐẠT** khá nhanh, vì phần lõi sản phẩm (SwiftData, thông báo, widget, OCR on-device, export, 23 ngôn ngữ, 33/33 unit test) đã chắc.

### 2.1 Bảng kiểm production (✅ đạt / ❌ chưa / ⚠️ cần chú ý)

| # | Hạng mục | Trạng thái | Bằng chứng |
|---|---|---|---|
| 1 | `PrivacyInfo.xcprivacy` (App + Widget) | ❌ **KHÔNG TỒN TẠI** | `find . -name "*.xcprivacy"` không có kết quả; generator không add file nào ([generate_project.rb#L170-L183](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L170-L183)). App dùng `UserDefaults` ở [AppPreferences.swift#L85](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/State/AppPreferences.swift#L85), [RevenueCatManager.swift#L62](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L62), [Shared/L10n.swift#L81-L115](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/L10n.swift#L81-L115), [Shared/WidgetSnapshot.swift#L93-L116](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/WidgetSnapshot.swift#L93-L116) (Shared được compile vào cả Widget). |
| 2 | `ITSAppUsesNonExemptEncryption` | ✅ `false` | [Info.plist#L36](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L36) |
| 3 | Privacy Policy URL / Support email | ❌ **`kanso.app` SERVFAIL** | `nslookup kanso.app` cho `SERVFAIL`, `curl https://kanso.app/privacy` cho `000` (trong khi `apple.com` trả 200 trên cùng mạng). [AppConstants.swift#L43-L44](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/AppConstants.swift#L43-L44); [PRIVACY_POLICY.md#L6](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/PRIVACY_POLICY.md#L6), [L88](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/PRIVACY_POLICY.md#L88). |
| 4 | EULA | ✅ Apple Standard EULA | [AppConstants.swift#L42](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/AppConstants.swift#L42); có link trong description VI/EN. |
| 5 | RevenueCat key ở bản Release | ❌ Placeholder `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY` | [generate_project.rb#L31](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L31), [L59](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L59). App vẫn chạy được (rơi về StoreKit 2 thuần) nhưng có lỗ hổng ở #6. |
| 6 | IAP an toàn ở Release | ❌ **Pro miễn phí + giá giả + Annual không bao giờ hết hạn** | Xem P0-3. |
| 7 | Mạng yếu / offerings lỗi | ❌ Hiển thị giá USD cứng; ở chế độ placeholder **mở Pro miễn phí** | [RevenueCatManager.swift#L144-L148](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L144-L148), [L185-L189](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L185-L189) |
| 8 | "Manage Subscription" cho Annual Pro | ❌ Không có trong Settings | [SettingsView.swift#L404-L470](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L404-L470) |
| 9 | Paywall Guideline 3.1.2 | ⚠️ Có đủ thành phần (tên gói, thời hạn, giá, auto-renew, Restore, Terms, Privacy) nhưng **auto-renew/Terms/Privacy nằm dưới màn hình đầu** và auto-renew chỉ hiện khi chọn Annual | [PaywallView.swift#L307-L339](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L307-L339) |
| 10 | `#if DEBUG` cho `-uitest-*` | ❌ **Không có một `#if DEBUG` nào trong toàn bộ source** | [SubscriptionTrackerApp.swift#L46-L95](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/SubscriptionTrackerApp.swift#L46-L95), [L193-L195](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/SubscriptionTrackerApp.swift#L193-L195), [RevenueCatManager.swift#L250-L253](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L250-L253) |
| 11 | Bundle ID / App Group / Entitlements | ⚠️ Khớp nhau (`com.paktool.subtracker`, `.widgets`, `group.com.paktool.subtracker` ở cả 2 entitlements) nhưng **chưa provisioning**: Xcode chưa đăng nhập tài khoản (#71), chưa có profile chứa App Group | [generate_project.rb#L44-L71](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L44-L71) |
| 12 | iPad `TARGETED_DEVICE_FAMILY=1,2` + orientations | ✅ Đủ 4 hướng `~ipad`; ⚠️ layout chỉ là bản kéo giãn; ⚠️ `UIApplicationSupportsMultipleScenes=true` trong khi `AppRouter` dùng chung cho mọi cửa sổ | [Info.plist#L50](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L50), [L64](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L64) |
| 13 | iPhone landscape | ⚠️ Cho phép xoay ngang ([Info.plist#L58-L63](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L58-L63)) nhưng chưa có ảnh/test landscape nào | — |
| 14 | LaunchScreen | ✅ `UILaunchScreen` + `AccentColor` (một màn xanh đặc; chấp nhận được) | [Info.plist](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist) |
| 15 | Min iOS | ✅ 17.0 | [generate_project.rb#L24](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L24) |
| 16 | Camera purpose string | ✅ Có, đã dịch 23 ngôn ngữ trong `InfoPlist.xcstrings`; PhotosPicker không cần quyền | — |
| 17 | App Icon | ✅ Light/Dark/Tinted 1024 | `Assets.xcassets/AppIcon.appiconset` |
| 18 | Metadata Guideline 2.3.10 | ❌ **"Google Play" xuất hiện 48 lần** trong `description.txt` của 24 locale | vd. [en-US/description.txt#L6](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/metadata/en-US/description.txt#L6), [L15](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/metadata/en-US/description.txt#L15) |
| 19 | CSV formula injection | ✅ Có `guardFormula` | [ExportService.swift#L1331](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/ExportService.swift#L1331) |
| 20 | Giới hạn 64 thông báo của iOS | ✅ Giới hạn 60 + keep-alive | [NotificationScheduler.swift#L43](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/NotificationScheduler.swift#L43), [L170-L232](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/NotificationScheduler.swift#L170-L232) |
| 21 | Bulk import tôn trọng giới hạn Free | ✅ `remainingFreeSlots` | [QuickAddSheetView.swift#L136](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Add/QuickAddSheetView.swift#L136) |
| 22 | Tỷ giá FX | ⚠️ Bảng tĩnh 32 tiền tệ (`2026-12-09`), không cập nhật, không cảnh báo khi cũ; chuỗi "Dec 2026" bị hard-code ở 2 nơi | [CurrencyConverter.swift#L20-L56](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/CurrencyConverter.swift#L20-L56), [HeroSpendCard.swift#L78](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/HeroSpendCard.swift#L78), [SettingsView.swift#L123](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L123) |
| 23 | Lỗi store SwiftData | ⚠️ Rơi **âm thầm** về store in-memory: người dùng thấy mất hết dữ liệu và mọi thay đổi mới cũng mất khi mở lại app | [SubscriptionTrackerApp.swift#L97-L106](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/SubscriptionTrackerApp.swift#L97-L106) |
| 24 | Tên app / thương hiệu | ⚠️ App Store US đã có **14 app tên "Kanso…"**; "Kanso®" còn là thương hiệu máy trợ thính của Cochlear | iTunes Search API `term=kanso` |

> [!WARNING]
> **`scripts/generate_project.rb` chạy `FileUtils.rm_rf(PROJECT_PATH)` ở dòng 16.** Mọi thứ thêm tay trong Xcode (Privacy Manifest, capability, xcconfig, Release key) sẽ **bị xóa sạch** ở lần regenerate tiếp theo. **Tất cả các bản sửa P0 về project phải được viết vào generator.**

---

## Phần 3: Danh sách cần sửa chia theo 3 mức độ ưu tiên

### 🔴 P0 — BẮT BUỘC SỬA trước khi submit App Store

**P0-1. Thêm `PrivacyInfo.xcprivacy` cho App và Widget** *(App Store Connect từ chối upload với lỗi ITMS-91053 kể từ 01/05/2024)*
- Tạo `App/PrivacyInfo.xcprivacy` và `WidgetExtension/PrivacyInfo.xcprivacy`, thêm vào `resources_build_phase` của **từng target** trong [generate_project.rb#L170-L183](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L170-L183).
- Nội dung tối thiểu:
  - `NSPrivacyTracking = false`, `NSPrivacyTrackingDomains = []`
  - `NSPrivacyAccessedAPITypes`: `NSPrivacyAccessedAPICategoryUserDefaults` với reasons **`CA92.1`** (đọc/ghi trong app) **và `1C8F.1`** (App Group `group.com.paktool.subtracker` dùng chung với Widget; chỉ `CA92.1` là **không đủ** cho suite App Group).
  - `NSPrivacyCollectedDataTypes`: nếu bật RevenueCat thì khai báo `NSPrivacyCollectedDataTypePurchaseHistory` (Linked = false, Tracking = false, Purpose = App Functionality). SDK RevenueCat 5.x tự mang manifest riêng, nhưng App Privacy label trên App Store Connect vẫn phải khai "Purchases – Not linked to you".

**P0-2. Domain/URL pháp lý phải thật và hoạt động** *(App Store Connect bắt buộc có Privacy Policy URL; Guideline 5.1.1(i), 1.5 Support URL)*
- `kanso.app` hiện **không phân giải DNS**. Cần đăng ký domain mình thực sự sở hữu (hoặc GitHub Pages / Notion public) và host `PRIVACY_POLICY.md`, trang Support, sau đó sửa [AppConstants.swift#L43-L44](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/AppConstants.swift#L43-L44), [PRIVACY_POLICY.md#L6](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/PRIVACY_POLICY.md#L6), [L53](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/PRIVACY_POLICY.md#L53), [L88](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/PRIVACY_POLICY.md#L88).
- Email `support@…` phải có hộp thư nhận được thật. Các nút "Contact Support" ([SettingsView.swift#L562-L580](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L562-L580)) và "Report broken link" ([CancelGuideSheetView.swift#L377-L390](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Detail/CancelGuideSheetView.swift#L377-L390)) hiện đang gửi vào hư không.
- Ngày hiệu lực "December 2026" trong [PrivacyPolicySheetView.swift#L68](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/PrivacyPolicySheetView.swift#L68) cần khớp với bản host.

**P0-3. Bịt lỗ hổng IAP ở bản Release** *(mất doanh thu và rủi ro Guideline 2.1/3.1.1)*
- **a) Pro miễn phí:** ở chế độ placeholder, nếu `Product.products` trả về rỗng (product chưa "Ready to Submit", sandbox lỗi, **hoặc người dùng bật Airplane Mode**) thì bấm mua sẽ gọi `setLocalPro(true)` và **mở Pro vĩnh viễn miễn phí** ([RevenueCatManager.swift#L185-L189](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L185-L189)). Phải bọc trong `#if DEBUG`; ở Release trả `false` kèm thông báo "Không tải được sản phẩm, thử lại".
- **b) Giá giả:** `deterministicFallbackPackages()` hiển thị `$14.99`/`$10.00` USD cứng ([L66](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L66), [L318-L339](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L318-L339)). Ngay cả ở chế độ RevenueCat, khi offerings lỗi thì nhánh `catch` vẫn giữ giá giả vì `packages` không bao giờ rỗng ([L144-L148](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L144-L148)). Ở Release chỉ hiển thị giá thật từ StoreKit/RevenueCat; khi lỗi thì hiện trạng thái loading/retry.
- **c) Annual không bao giờ hết hạn, refund không bị thu hồi** (chế độ StoreKit thuần): `isPro` được đọc cache từ UserDefaults ([L65](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L65)), không kiểm tra lại `Transaction.currentEntitlements` khi khởi động, **không có listener `Transaction.updates`** (grep cho 0 kết quả), và `restorePurchases()` bắt đầu từ giá trị cache `true` ([L218](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L218)). Thiếu `Transaction.updates` còn làm **mất giao dịch Ask-to-Buy/pending** và khiến StoreKit log cảnh báo.
- **d) Khóa key RevenueCat cho Release:** đưa `REVENUECAT_API_KEY` vào `Config/Release.xcconfig` (gitignored) qua generator ([L31](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L31), [L59](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/scripts/generate_project.rb#L59)), rồi thêm Run Script phase chỉ chạy ở cấu hình `Release`: nếu key chứa `REPLACE` thì `exit 1`, để không bao giờ archive nhầm bản placeholder. (Nếu chủ động chọn ship **không** dùng RevenueCat thì bắt buộc làm đủ (a), (b), (c).)

**P0-4. Bọc toàn bộ hook `-uitest-*` trong `#if DEBUG`**
- [SubscriptionTrackerApp.swift#L46-L95](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/SubscriptionTrackerApp.swift#L46-L95) (`-uitest-pro`, `-uitest-free`, `-uitest-skip-onboarding`, `-uitest-screen`), [L193-L195](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/SubscriptionTrackerApp.swift#L193-L195) (`-uitest-demo-data` gọi `forceReset: true` và **xóa sạch dữ liệu người dùng**), và `applyUITestProOverride` ([RevenueCatManager.swift#L250-L253](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/RevenueCatManager.swift#L250-L253)) **ghi `localProUnlocked=true` vĩnh viễn vào UserDefaults**.
- *Đánh giá trung thực về mức độ:* người dùng cuối **không thể** truyền launch argument vào app tải từ App Store (chỉ làm được qua Xcode/`devicectl` với bản ký development), nên đây **không phải lỗ hổng khai thác từ xa**. Tuy vậy nó vẫn là P0 vì: (1) code test/đường mở Pro không được phép nằm trong binary production; (2) `-uitest-demo-data` xóa dữ liệu; (3) sửa chỉ mất 5 phút. Cấu hình Debug mặc định của xcodeproj đã có `SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG`, nên `#if DEBUG` hoạt động ngay. `scripts/capture_screenshots.sh` dùng bản Debug nên không bị ảnh hưởng.

**P0-5. Xóa "Google Play" khỏi metadata App Store** *(Guideline 2.3.10: không nhắc tên nền tảng di động khác trong metadata; đây là lý do từ chối phổ biến)*
- 48 dòng trong `AppStoreMetadata/metadata/*/description.txt` (vd. [en-US#L6](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/metadata/en-US/description.txt#L6), [en-US#L15](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/metadata/en-US/description.txt#L15), `vi/description.txt`). Thay bằng "các cửa hàng ứng dụng khác / thanh toán qua web hoặc nhà mạng".
- Trong app: footer Settings ([SettingsView.swift#L147](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L147)) nên bỏ chữ "Google Play". Chip Google Play trong Cancel Guide là chức năng hợp lệ (người dùng có thể bị tính phí qua Google), có thể giữ, nhưng tránh để nó xuất hiện trong ảnh chụp App Store.
- Kiểm tra lại các ảnh trong `AppStoreMetadata/screenshots/*/04_cancel.png`: nếu thấy chip "Google Play" thì nên chụp lại.

**P0-6. Đưa điều khoản 3.1.2 lên ngay cạnh nút mua**
- Đưa một dòng auto-renew rút gọn (khi chọn Annual) và link **Terms of Use · Privacy Policy** vào `stickyPurchaseFooter` ([PaywallView.swift#L343-L369](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L343-L369)). Hiện tại chúng nằm cuối ScrollView ([L307-L339](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L307-L339)), bị bảng so sánh che.
- Link Privacy nên mở **URL đã host** (P0-2) bằng `SafariView`, thay vì chỉ sheet nội bộ.

**P0-7. Thiết lập phát hành (không phải code nhưng chặn upload)**
- Đăng nhập Xcode → Accounts (Team `9S62582432`); trên Developer Portal bật **App Groups** cho `com.paktool.subtracker` **và** `com.paktool.subtracker.widgets`, đăng ký `group.com.paktool.subtracker`. Hiện các bản build trên máy thật đều dùng entitlements rỗng (#71, #74).
- App Store Connect: ký **Paid Apps Agreement** + thông tin thuế/ngân hàng; tạo IAP `pro_lifetime_v1` (Non-Consumable, **bật Family Sharing** vì paywall đã hứa) và `pro_annual_v1` (Auto-Renewable, trong 1 Subscription Group); **đính kèm cả hai IAP vào bản submit đầu tiên** (nếu không, reviewer sẽ thấy "plan unavailable" và từ chối theo 2.1).
- Điền App Privacy ("Purchases – Not linked" nếu có RevenueCat; ngoài ra "Data Not Collected"), Age Rating, Review Notes (giải thích Smart Scan có nút "Preview Sample Import" để test không cần ảnh thật).
- Tạo **Archive bằng cấu hình Release** và chạy thử trên TestFlight, gồm cả mua sandbox và Restore, trước khi submit.

---

### 🟡 P1 — NÊN SỬA trước khi bán thương mại

| # | Vấn đề | Vị trí | Đề xuất |
|---|---|---|---|
| P1-1 | Pill hero bị cắt `5 acti…` / `2 tri…` | [HeroSpendCard.swift#L146-L154](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/HeroSpendCard.swift#L146-L154) | `.fixedSize()` cho pill để `ViewThatFits` rơi sang VStack |
| P1-2 | Tương phản nút Cancel Guide ở Dark mode (1.7:1 – 2.8:1) | [ThemeColors.swift#L28-L34](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/ThemeColors.swift#L28-L34), [RadarDashboardView.swift#L742](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Radar/RadarDashboardView.swift#L742) | Chữ tối trên nền vàng/hồng ở Dark mode, hoặc làm nền đậm hơn |
| P1-3 | Settings: ký tự `[?]`, "System Def…" bị cắt, App Language sai section | [SettingsView.swift#L73-L94](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L73-L94) | Bỏ emoji, tách section "Chung", cho value xuống dòng, đưa Export lên trên |
| P1-4 | Thiếu "Manage Subscription" + không ghi gói đang dùng (Lifetime/Annual) | [SettingsView.swift#L404-L470](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L404-L470) | `.manageSubscriptionsSheet(isPresented:)` (iOS 15+) + nhãn gói; thêm `offerCodeRedemption` nếu muốn |
| P1-5 | Dữ liệu mẫu trộn với dữ liệu thật: 7 gói active/trial > giới hạn Free 5; người dùng Free nạp mẫu là **bị khóa thêm gói thật ngay**; sinh thông báo thật cho "Netflix" giả; "Saved $455" ảo | [DemoDataSeeder.swift](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/DemoDataSeeder.swift), [SettingsView.swift#L260-L282](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L260-L282), [OnboardingFlowView.swift#L412-L421](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift#L412-L421) | Thêm cờ `isSample`, không tính vào quota/thông báo, có banner "Đang xem dữ liệu mẫu · Xóa" |
| P1-6 | "Money Saved **So Far**" nhưng thực chất là dự phóng năm | [InsightsView.swift#L199](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Insights/InsightsView.swift#L199), [L219](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Insights/InsightsView.swift#L219) | Đổi thành "Projected yearly savings", hoặc tính số thật đã tiết kiệm từ ngày hủy |
| P1-7 | Lịch không có legend; `$89.47 due` mâu thuẫn với `$53.72/mo` | [RenewalCalendarView.swift](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Calendar/RenewalCalendarView.swift) | Thêm legend màu; đổi nhãn thành "Đến hạn trong tháng (gồm dùng thử & gói năm)" |
| P1-8 | Lượt Smart Scan Free bị trừ dù đã đủ 5/5 | [QuickAddSheetView.swift#L684-L693](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Add/QuickAddSheetView.swift#L684-L693) | Kiểm tra `canAddMore` **trước** khi gọi `recordSmartScanUsage()`; cảnh báo dòng có `amount = 0` |
| P1-9 | SwiftData lỗi thì âm thầm chạy in-memory (người dùng thấy mất dữ liệu) | [SubscriptionTrackerApp.swift#L97-L106](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/SubscriptionTrackerApp.swift#L97-L106) | Hiện màn hình lỗi + nút export/khôi phục; thêm `VersionedSchema` + `SchemaMigrationPlan` **ngay từ v1.0** để v1.1 migrate an toàn |
| P1-10 | iPhone cho xoay ngang chưa test; iPad kéo giãn; nhiều cửa sổ dùng chung `AppRouter` | [Info.plist#L50](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L50), [L58-L63](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Info.plist#L58-L63) | Khóa portrait trên iPhone; giới hạn `maxWidth` ~700pt trên iPad (regular size class); `UIApplicationSupportsMultipleScenes=false` cho v1.0 |
| P1-11 | Chuỗi "Dec 2026" hard-code; tỷ giá cũ không cảnh báo | [HeroSpendCard.swift#L78](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/DesignSystem/HeroSpendCard.swift#L78), [SettingsView.swift#L123](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L123), [L147 FX sheet](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Settings/SettingsView.swift#L746) | Lấy từ `CurrencyConverter.ratesAsOfDateString` + format theo locale; hiện badge "Tỷ giá đã cũ" sau 90 ngày |
| P1-12 | Tiêu đề paywall "pay once" mâu thuẫn với việc bán gói năm; giá Annual/Lifetime tự ăn mòn nhau | [PaywallView.swift#L103-L113](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L103-L113) | Đổi headline trung tính hơn; cân nhắc Annual $5.99–7.99 và Lifetime $19.99–24.99, hoặc bỏ hẳn Annual |
| P1-13 | Xin quyền thông báo ngay cuối onboarding, chồng với pre-prompt sau lần lưu đầu | [OnboardingFlowView.swift#L405-L410](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift#L405-L410), [MainTabView.swift#L88](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/MainTabView.swift#L88) | Chỉ giữ một luồng: sau khi lưu gói đầu tiên |
| P1-14 | Cancel Guide: chạm chip là ghi đè `billingPlatform`; chip bị cắt mà không có gợi ý cuộn | [CancelGuideSheetView.swift#L137-L143](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Detail/CancelGuideSheetView.swift#L137-L143) | Chỉ lưu khi xác nhận; thêm fade mép phải hoặc dùng layout wrap |
| P1-15 | Dynamic Type: 16 font cố định, 6 accessibilityLabel | vd. [PaywallView.swift#L104](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Paywall/PaywallView.swift#L104) | Dùng `.title`/`relativeTo:`, test ở cỡ AX3, VoiceOver cho các nút icon trên toolbar Radar |
| P1-16 | Tên/thương hiệu "Kanso" đông đúc (14 app) + Cochlear Kanso® | `AppStoreMetadata/metadata/*/name.txt` | Giữ tên đầy đủ "Kanso: Subscription Tracker", tra cứu nhãn hiệu (USPTO/WIPO) trước khi chạy marketing |
| P1-17 | Subtitle "**AI** Scan…", keyword `ai` trong khi thực chất là Vision OCR heuristic | [en-US/subtitle.txt](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/AppStoreMetadata/metadata/en-US/subtitle.txt), `vi/keywords.txt` | Dùng "Smart Scan" cho trung thực (tránh rủi ro Guideline 2.3.1 / bị xem là gây hiểu lầm) |
| P1-18 | Widget countdown chỉ cập nhật mỗi giờ; chưa test với App Group thật | [UpcomingRenewalsWidget.swift#L23-L28](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/WidgetExtension/Sources/UpcomingRenewalsWidget.swift#L23-L28) | `Text(deadline, style: .relative)` + nhiều entry/timeline; test trên TestFlight |
| P1-19 | Radar: icon toolbar không nhãn; Trial Radar chiếm cả màn hình đầu | [RadarDashboardView.swift#L232-L260](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/UI/Screens/Radar/RadarDashboardView.swift#L232-L260) | Gom các trial khẩn cấp thành một thẻ có thể thu gọn khi có từ 2 trial; thêm `accessibilityLabel` + menu cho icon scan |

---

### 🟢 P2 — Để dành bản v1.1

1. **Đồng bộ iCloud qua CloudKit** (đã có sẵn hằng số `iCloudContainerID` chưa dùng ở [AppConstants.swift#L9](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/Shared/AppConstants.swift#L9)). Cần `VersionedSchema` từ P1-9 và các thuộc tính model phải optional/có default.
2. **Tỷ giá FX trực tuyến** (ECB/Frankfurter, không cần API key), cache offline và giữ cơ chế override thủ công.
3. **Bố cục iPad thật sự** (`NavigationSplitView`: sidebar tab, cột chi tiết) và landscape.
4. **Widget tương tác** (App Intents: "Đánh dấu đã hủy"), **Live Activity** đếm ngược trong 24h cuối của trial, Siri/Shortcuts "Thêm gói".
5. **Nhập CSV** (đối xứng với tính năng export), backup tự động vào iCloud Drive.
6. **Ảnh chụp App Store bản địa hóa** cho các thị trường chính (VI/JA/KO/DE), tách bộ ảnh iPad riêng.
7. **Phân tích ẩn danh, tôn trọng quyền riêng tư** (TelemetryDeck) để đo funnel paywall; cập nhật Privacy Manifest tương ứng.
8. **Offer Code / Intro offer** cho gói Annual; prompt review (`requestReview`) sau lần "Mark Canceled" đầu tiên (đúng khoảnh khắc người dùng thấy giá trị).
9. Launch screen dịu hơn (nền `bgPrimary` thay cho màu xanh đặc), hỗ trợ multi-window an toàn (router theo từng scene).
10. Chia sẻ chi phí gói gia đình (Family plan split), nhắc theo vị trí/ngày lương.

---

## Phụ lục: Những điểm đã làm tốt

- Kiến trúc local-first đúng như lời hứa: không account, OCR chạy hoàn toàn trên máy (`VNRecognizeTextRequest`, [ReceiptOCRService.swift](file:///Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/App/Sources/Core/Services/ReceiptOCRService.swift)), PhotosPicker không cần quyền Photo Library.
- Lập lịch thông báo cẩn thận: giới hạn 60, keep-alive, ưu tiên trial khẩn cấp, deadline 24h theo nền tảng thanh toán.
- Export PDF/XLSX/CSV có chặn CSV injection; JSON import khử trùng lặp theo `id`.
- 23 ngôn ngữ, VND/JPY/KRW hiển thị không có số lẻ; bố cục tiếng Việt nhìn chung tốt.
- Khai báo mã hóa, camera purpose string đã dịch, đủ 4 hướng iPad, App Icon có biến thể Dark/Tinted, Restore có ở cả Paywall lẫn Settings.
- 33/33 unit test pass (#71).
