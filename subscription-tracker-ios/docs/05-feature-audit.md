# Kanso — Full Feature, UX & Real-Device Audit (`05-feature-audit.md`)

**Scope:** Complete code-level & metadata audit of all Swift sources under `Shared/`, `App/Sources/Core/`, `App/Sources/UI/`, `WidgetExtension/Sources/`, and `Tests/`, plus `Info.plist`, `.entitlements`, `Configuration.storekit`, `Localizable.xcstrings`, `InfoPlist.xcstrings`, `PrivacyInfo.xcprivacy`, `SubscriptionTracker.xcodeproj/project.pbxproj`, and `scripts/generate_project.rb`.  
**Initial Target Device Baseline:** `Anh Ngo` — iPhone 14 Pro (`iPhone15,2`, `58090B24-3DB3-506E-8519-9AD4DB720EDB`, paired), Team `9S62582432` (Apple Development + Apple Distribution identities present in Keychain).  
**December 10, 2026 Compliance & Localization Pass (Linux Host):** Static code-level and manifest audit only — `xcodebuild`, simulator execution, and on-device runtime tests were **not** run in this Linux environment (`ruby` is also unavailable on the Linux host for `ruby -c`).

---

## Section A: Core Fixes (Owner: `@core-updater`)

### P0 — Critical Bugs & Real iPhone Deployment Blockers

1. **Vision OCR ignores EXIF / Camera image orientation (`App/Sources/Core/Services/ReceiptOCRService.swift:24-60`)**
   - **Bug:** `recognizeLines(from image: CGImage, ...)` creates `VNImageRequestHandler(cgImage: image, options: [:])` with implicit `.up` orientation. On a physical iPhone 14 Pro, raw sensor `CGImage` frames from `UIImagePickerController(.camera)` and portrait camera photos from `PhotosPicker` have `imageOrientation == .right` (90° rotated), breaking OCR recognition and top-to-bottom line sorting (`boundingBox.midY`).
   - **Fix:** `import ImageIO`, add `orientation: CGImagePropertyOrientation = .up` to `recognizeLines(from:orientation:preferredLanguages:)`, and pass `orientation` to `VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])`.

2. **"Morning of deadline" (`offsetMinutes == 0`) reminder is silently discarded (`App/Sources/Core/Services/NotificationScheduler.swift:110, 248-275, 277-312`)**
   - **Bug:** `SubscriptionFormView` offers `ReminderOffsetOption.morningOf = 0`, but `rescheduleAll` line 110 runs `item.reminderOffsetsMinutes.filter { $0 > 0 }`, silently dropping `0` so no notification is ever scheduled.
   - **Fix:** Change filter to `{ $0 >= 0 }`. In `computeFireDate(...)`, when `offsetMinutes == 0`, compute `calendar.date(bySettingHour: deliveryHour, minute: deliveryMinute, second: 0, of: deadline)` and return it if `preferred > referenceDate && preferred < deadline`. In `buildNotificationCopy(...)`, add an explicit `offsetMinutes == 0` branch using `L10n.tr(...)` (e.g. trial due today / renews today).

3. **ReceiptParser ISO currency codes match inside normal words (`App/Sources/Core/Services/ReceiptParser.swift:300-376, 402`)**
   - **Bug:** `currencyTokens` checks case-insensitive substring containment without word boundaries, and 3-letter ISO codes appear *before* `"$"`. As a result:
     - `"Audible $14.95"` matches `"AUD"` → parsed as **AUD** instead of **USD**.
     - `"Apple Arcade $6.99"` matches `"CAD"` → parsed as **CAD** instead of **USD**.
     - `"Try Pro free $9.99"` or `"Country: US $9.99"` matches `"TRY"` → parsed as **TRY** instead of **USD**.
   - **Fix:** For alphabetic currency codes (tokens made of letters like `TRY`, `AUD`, `CAD`, `EUR`, `USD`, `INR`, `IDR`, `PLN`, `SEK`, `NOK`, `DKK`, `CNY`, `VND`, etc.), require a word-boundary match `(?i)\b\(escaped)\b` (never matching inside another word) and store the matched `Range<String.Index>` directly for `tokenRange` instead of re-searching with `trimmed.range(of:)`.
   - **Related (`App/Sources/Core/Models/ServiceCatalog.swift:1084-1096`):** In `matchTemplate(forMerchantLine:)`, require word-boundary matching for short candidates (`normCandidate.count <= 4`, e.g. `"max"`, `"sky"`, `"nyt"`, `"hbo"`, `"psn"`, `"grab"`, `"zoom"`) so `"iPhone 15 Pro Max"` or `"Maximum"` doesn't falsely match HBO `"Max"`.

4. **Physical iPhone signing settings & StoreKit `$10.00` Annual price (`scripts/generate_project.rb:42-90`, `App/Configuration.storekit:25, 97`, `App/Info.plist`)**
   - **Bug:** `generate_project.rb` does not configure `CODE_SIGN_STYLE` or `DEVELOPMENT_TEAM` on `SubscriptionTracker`, `SubscriptionTrackerWidget`, or `SubscriptionTrackerTests`, so building for physical iPhone `Anh Ngo` fails unless manually overridden. `App/Configuration.storekit` still has `"displayPrice" : "7.99"` (line 97) and `"_developerTeamID" : "TEAMID0001"` (line 25).
   - **Fix:**
     - In `scripts/generate_project.rb`, set `s['CODE_SIGN_STYLE'] = 'Automatic'` and `s['DEVELOPMENT_TEAM'] = '9S62582432'` on `app_target`, `widget_target`, and `test_target` (Simulator builds continue passing with `CODE_SIGNING_ALLOWED=NO`).
     - In `App/Configuration.storekit`, update `pro_annual_v1` `displayPrice` to `"10.00"` and `_developerTeamID` to `"9S62582432"`.
     - In `App/Info.plist`, add `LSApplicationQueriesSchemes` containing `<string>mailto</string>` for reliable mail capability checks on real devices.
     - *(Verified OK)* Both `App/SubscriptionTracker.entitlements` and `WidgetExtension/WidgetExtension.entitlements` match `group.com.helpfulbench.subtracker`, and `App/Resources/InfoPlist.xcstrings` has `NSCameraUsageDescription` localized across all 23 locales.

---

### P1 — High-Priority Core Correctness & Localization Fixes

5. **Zero-decimal input vs. display currency mismatch (`Shared/CurrencyFormatting.swift:4-10`)**
   - **Bug:** `zeroDecimalDisplayCurrencies` includes `HUF`, `TWD`, `IDR` (and `CurrencyConverter.supportedCurrencies` sets `isZeroDecimal: true` for them), but `zeroDecimalInputCurrencies` only lists `JPY`, `KRW`, `VND`, `CLP`, `ISK`. Entering `99.50` TWD/IDR/HUF silently rounds to `100` on display.
   - **Fix:** Align `zeroDecimalInputCurrencies` with `zeroDecimalDisplayCurrencies` (add `HUF`, `TWD`, `IDR`).

6. **Core strings & formatters ignore in-app locale (`L10n.activeLocale`)**
   - `App/Sources/Core/Services/NotificationScheduler.swift:119, 208-209, 235-236, 285-309`: Pass `locale: L10n.activeLocale` into `CurrencyFormatting.format(...)` and replace all `String(localized:)` with `L10n.tr(...)`.
   - `App/Sources/Core/Models/ServiceCatalog.swift:1058-1060`: `search(_:locale:)` only matches `template.category.localizedTitleKey` (English). Also match `template.category.localizedTitle` so non-English users can search by localized category name.
   - `Shared/WidgetSnapshot.swift:73-86, 107-122`: Default `WidgetSnapshot.placeholder(locale:)` to `L10n.activeLocale`.
   - `App/Sources/Core/Services/RevenueCatManager.swift:123-131, 170, 176, 193, 272-280, 300-313`: Update fallback Annual price `"$7.99"` → `"$10.00"`, replace `String(localized:)` with `L10n.tr(...)`, and expose `refreshLocalizedCopy()` so switching language in-app immediately refreshes cached `packages` strings.

7. **Data validation & export hardening (`SubscriptionItem.swift`, `ExportService.swift`, `DemoDataSeeder.swift`)**
   - `App/Sources/Core/Models/SubscriptionItem.swift:59`: Clamp `amount < 0 ? 0 : amount` in `init` (currently only clamped in the `amount` setter at line 89).
   - `App/Sources/Core/Services/ExportService.swift:120-124, 151-176, 221-232`:
     - Avoid shared mutable `private static let isoFormatter` (instantiate `ISO8601DateFormatter` per call for thread safety).
     - In `decodeJSONBackup(_:)`, deduplicate repeated `id`s inside the JSON payload itself and drop/sanitize corrupt entries with blank `name` or negative `amount`.
     - Guard CSV formula injection (for text fields starting with `=`, `+`, `-`, `@`) and XML-escape all strings in the new `.xlsx` exporter.
   - `App/Sources/Core/Services/DemoDataSeeder.swift:6-16`: Change `seedIfNeeded(...)` to `@discardableResult public static func seedIfNeeded(...) -> Int` returning the number of inserted items so UI doesn't show a false "Sample Data Loaded" alert when items already exist.

8. **StoreKit 2 restore sync & placeholder safety (`App/Sources/Core/Services/RevenueCatManager.swift:186-189, 216-226`)**
   - **Bug:** In `restorePurchases()` placeholder/StoreKit 2 branch, `Transaction.currentEntitlements` is iterated without `try? await AppStore.sync()`, and `transaction.revocationDate == nil` is not checked.
   - **Fix:** Call `try? await AppStore.sync()` before checking `Transaction.currentEntitlements` and verify `transaction.revocationDate == nil`. *(Note for release checklist: line 187 auto-unlocks Pro locally when `REVENUECAT_API_KEY` is still placeholder and no StoreKit products are found — fine for local dev/demo on `Anh Ngo`, must use real RevenueCat key before App Store release.)*

---

### P2 — Core Polish

9. **Same-day renewal advancement (`App/Sources/Core/Models/SubscriptionItem.swift:230`)**
   - `status == .active && nextRenewalDate < referenceDate` can advance a subscription to next month mid-day on its billing date if its stored timestamp is earlier than current time. Prefer comparing `nextRenewalDate < calendar.startOfDay(for: referenceDate)` for active renewals (keeping `trialEndDate <= referenceDate` exact for trials; verify `SubscriptionMathTests` stays green).
10. **ReceiptParser minor cleanup (`App/Sources/Core/Services/ReceiptParser.swift:102-104, 128`)**
    - Remove duplicate `"abonnements"` check on line 104 and add `"inactif"`, `"inaktiv"`, `"inactivo"`, `"inattivo"`, `"không hoạt động"`, `"非アクティブ"` to inactive-section detection on line 128.

---

## Section B: UI/UX Fixes (Owner: `@ui-updater`)

### P0 — Critical Runtime, Crash & Real iPhone Bugs

1. **Foreground notifications are invisible & tapping notifications doesn't deep-link (`App/Sources/UI/SubscriptionTrackerApp.swift`)**
   - **Bug:** No `UNUserNotificationCenterDelegate` is registered. On a real iPhone, tapping **"Send Test Notification"** in Settings produces **zero banner or sound** while Kanso is open in the foreground, and tapping a scheduled notification does not route `userInfo["deepLink"]` to `AppRouter`.
   - **Fix:** Create a `KansoNotificationDelegate: NSObject, UNUserNotificationCenterDelegate` bound to `router` and assign `UNUserNotificationCenter.current().delegate` on app launch:
     - `willPresent`: return `[.banner, .sound, .badge]`.
     - `didReceive`: parse `response.notification.request.content.userInfo["deepLink"] as? String` into `URL` and call `router.handleDeepLink(url)` on `@MainActor`.

2. **Stale `@Query` synced to Widget & Notifications + concurrent reschedule race (`App/Sources/UI/DesignSystem/UIHelpers.swift:25-105`, `SettingsView.swift:179-181, 435-436, 469-478`, `SubscriptionDetailView.swift:74-76`, `CancelGuideSheetView.swift:147-153`, `RadarDashboardView.swift:643-667`, `OnboardingFlowView.swift:413-416`)**
   - **Bug:** Calling `KansoSyncService.syncAll(items: allItems, ...)` right after `modelContext.delete`, `deleteAllData()`, `DemoDataSeeder.seedIfNeeded`, or JSON import passes SwiftUI's **stale pre-mutation `@Query` array** — writing deleted items *back* into `WidgetSnapshot` and rescheduling deleted reminders! Additionally, rapid `syncAll` calls spawn overlapping `Task`s that race `cancelAllNotifications()` against `add(request)`. Furthermore:
     - `CancelGuideSheetView` (lines 147-153) saves `item.billingPlatform` (which changes trial `cancelDeadlineDate` by 24h) without calling `KansoSyncService.syncAll`.
     - `FXOverridesSheet` (`SettingsView.swift:557-632`) never calls `KansoSyncService.syncAll`.
     - `OnboardingFlowView.completeOnboarding` (lines 413-416) never calls `KansoSyncService.syncAll` after seeding sample items.
     - `RadarDashboardView.deleteItem` (lines 663-667) never calls `KansoSyncService.syncAll`.
   - **Fix:**
     - Inside `KansoSyncService.syncAll`, always fetch fresh items when `modelContext != nil`: `let freshItems = (try? modelContext?.fetch(FetchDescriptor<SubscriptionItem>(sortBy: [SortDescriptor(\.nextRenewalDate)]))) ?? items`.
     - Store `private static var pendingRescheduleTask: Task<Void, Never>?`, cancel it before launching a new reschedule task, and pass `locale: preferences.effectiveLocale` to `CurrencyFormatting.format(...)` when creating `WidgetSnapshot`.
     - Call `KansoSyncService.syncAll(...)` from `CancelGuideSheetView` platform switch, `FXOverridesSheet` on dismiss/change, `OnboardingFlowView` after seeding, `RadarDashboardView.deleteItem`, and `LanguagePickerView` on language change.
     - In `SettingsView.deleteAllData()`, remove the redundant standalone `NotificationScheduler().cancelAllNotifications()` task so it doesn't race with `resyncAll()`.

3. **Camera & Photo Library OCR orientation + denied Camera permission handling (`App/Sources/UI/Screens/Add/QuickAddSheetView.swift:116-123, 452-461, 531-556`)**
   - **Bug:** Passing raw `uiImage.cgImage` to `ReceiptOCRService` drops `uiImage.imageOrientation` (sideways OCR on real iPhone 14 Pro camera photos). Presenting `UIImagePickerController(.camera)` when camera permission is `.denied`/`.restricted` shows a blank black viewfinder.
   - **Fix:** Map `UIImage.Orientation` → `CGImagePropertyOrientation` and pass it to `ocr.recognizeLines(from: cgImage, orientation: orientation, preferredLanguages: ...)`; prepend `preferences.selectedLanguageCode` to `preferredLanguages` when not `"system"`; check `AVCaptureDevice.authorizationStatus(for: .video)` before opening `showCameraPicker` and show an actionable error with an "Open Settings" action if denied.

4. **`SafariView` crash risk on malformed URLs (`App/Sources/UI/DesignSystem/UIHelpers.swift:8-20`, `CancelGuideSheetView.swift:32-45`, `SubscriptionFormView.swift:403, 425, 445`)**
   - **Bug:** `SFSafariViewController(url:)` throws an uncatchable `NSInvalidArgumentException` crash if scheme is not strictly `http`/`https` or `url.host` is nil/empty. `CancelGuideSheetView` line 36 uses `url.scheme?.hasPrefix("http") == true` (passes `"https://"` and `"httpfoo://bar"`!). Also entering bare domains like `"netflix.com/cancel"` in `SubscriptionFormView` fails validation.
   - **Fix:** Normalize user-entered URLs in `SubscriptionFormView` (prepend `"https://"` if no scheme and text contains `.`). Strictly validate `(scheme == "http" || scheme == "https") && !(url.host?.isEmpty ?? true)` in `CancelGuideSheetView.resolvedDirectURL` and defensively in `SafariView.makeUIViewController` (falling back to `AppConstants.privacyPolicyURL`).

5. **Form price input silently saves `$0.00` + stuck numeric keypad on real iPhone (`App/Sources/UI/Screens/Add/SubscriptionFormView.swift:57-63, 70, 135-140, 238-246, 362, 387-392, 413-416`, `SettingsView.swift:569-622`)**
   - **Bug 1 (Silent `$0.00`):** `parsedDecimalAmount` replaces all `,` with `.`, so `"1,299.99"` or `"299,000"` parses as `nil`, and line 387 (`parsedDecimalAmount ?? Decimal(0)`) silently saves `$0.00` with zero warning!
   - **Fix 1:** Use `ReceiptParser.parseLocalizedNumber(cleaned, currencyCode: currencyCode)` (stripping whitespace/currency symbols). If `amountText` is non-empty and parsing fails, show `validationMessage` and abort save.
   - **Bug 2 (Stuck keypad):** `.decimalPad` / `.numberPad` has no Return key on iPhone, and neither `SubscriptionFormView` nor `FXOverridesSheet` has `.scrollDismissesKeyboard(.interactively)` or a keyboard `Done` button.
   - **Fix 2:** Add `@FocusState`, `.scrollDismissesKeyboard(.interactively)`, and `ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(L10n.tr("Done")) { focusedField = nil } }` to `SubscriptionFormView` and `FXOverridesSheet` (also add `.scrollDismissesKeyboard(.interactively)` to `QuickAddSheetView.catalogView` and `RadarDashboardView`).
   - **Bug 3 (Canceled → Trial edit):** At `SubscriptionFormView.swift:413-416`, clear `existing.canceledAt = nil` and `existing.savedAnnualAmountDecimalString = nil` when toggling `isTrial = true` on a canceled item.
   - **Bug 4 (Row tap targets):** Add `.contentShape(Rectangle())` to reminder `Button` labels (`SubscriptionFormView.swift:238-246`) and checklist `Button` labels (`CancelGuideSheetView.swift:215-248`).

---

### P1 — High-Priority UX, Localization & Widget Fixes

6. **Live In-App Language Switching Across ALL Screens & Widget**
   - Inject `.environment(\.locale, preferences.effectiveLocale)` on `RootContainerView` (`SubscriptionTrackerApp.swift`) and `.environment(\.locale, L10n.activeLocale)` on `UpcomingRenewalsWidgetEntryView` (`UpcomingRenewalsWidget.swift`).
   - Replace every `String(localized:)` in UI views with `L10n.tr(...)` (or direct `Text("...")` localized keys) and pass `locale: preferences.effectiveLocale` to all `CurrencyFormatting.format(...)`, `CurrencyFormatting.symbol(...)`, `Date.formatted(...)`, and `Calendar` instances:
     - `HeroSpendCard.swift:24, 29, 160, 167`
     - `TrialCountdownPill.swift:25-32`
     - `UIHelpers.swift:66, 82-83, 148-152` (`ReminderOffsetOption.label`)
     - `RadarDashboardView.swift:30-32, 427, 430, 554, 708-709, 801, 808, 838, 871, 888, 900`
     - `RenewalCalendarView.swift:22, 119-123, 206, 231, 245, 368, 413, 416, 444` *(build `var calendar` with `cal.locale = preferences.effectiveLocale` so weekday headers & month title translate immediately!)*
     - `InsightsView.swift:117, 149, 200, 261, 290, 337, 352`
     - `SubscriptionDetailView.swift:124, 148, 215, 271, 277, 301-314, 374`
     - `CancelGuideSheetView.swift:71, 77-85, 90` *(use `ServiceCatalog.localizedSteps(for:)`)*
     - `QuickAddSheetView.swift:53-54, 216, 535, 540, 559, 586, 735`
     - `PaywallView.swift:163, 242-248, 363`
     - `PrivacyPolicySheetView.swift:35-68` *(also update Section 6 to mention PDF, Excel, and CSV (Free) + JSON Backup (Pro))*
     - `SettingsView.swift:76, 183-184, 371-385, 401, 414, 421, 439-445, 458-464, 480-481`
     - `WidgetExtension/Sources/UpcomingRenewalsWidget.swift:401, 450`

7. **Widget displays frozen countdowns when app stays closed (`WidgetExtension/Sources/UpcomingRenewalsWidget.swift:166, 260, 298, 324-331, 399-407, 448-456`)**
   - **Bug:** The widget renders static `item.daysRemaining`, `item.hoursRemaining`, and `item.urgencyRaw` captured during the last app launch instead of recalculating from `item.deadlineDate` against `entry.date`.
   - **Fix:** Compute dynamic hours/days/urgency relative to `entry.date` from `item.deadlineDate` inside `UpcomingRenewalsWidgetEntryView` and `WidgetCountdownBadge`. Also guard `UIImage(systemName: symbol) != nil` in `WidgetAvatar` (line 422).

8. **Safe `mailto:` fallback when Mail app is not configured (`SettingsView.swift:231-238`, `CancelGuideSheetView.swift:366-380`)**
   - **Bug:** Calling `openURL(mailURL)` with no completion handler silently fails on real iPhones without Apple Mail configured.
   - **Fix:** Use `openURL(mailURL) { accepted in if !accepted { UIPasteboard.general.string = AppConstants.supportEmail; showAlert(...) } }` to copy `support@helpfulbench.com` and notify the user.

9. **Functional Logic & UX Fixes Across Screens**
   - **Foreign-currency hint hidden on active items (`RadarDashboardView.swift:909-922`):** `convertedMonthlyText` (`≈ $X/mo`) is in the `else if` branch of `if item.status == .trial || item.status == .active`, so it ONLY shows on paused/canceled items! Show `convertedMonthlyText` alongside/below `TrialCountdownPill` for active & trial items too.
   - **Empty blank sheet on stale deep link (`MainTabView.swift:63-78`):** If `.cancel(itemID)` or `.detail(itemID)` fails `resolveItem(id:)`, SwiftUI displays a blank modal. Show a clean fallback card with a `Done` button (or dismiss).
   - **Resume bypasses Free 5-slot cap (`SubscriptionDetailView.swift:405-415`):** Check `revenueCat.canAddActiveSubscription(currentActiveCount:)` before resuming a canceled/paused item (present Paywall if at limit) and clear `item.savedAnnualAmountDecimalString = nil`.
   - **JSON Import duplicate & empty-result UX (`SettingsView.swift:428-441`):** Track `var seenIDs = Set(allItems.map(\.id))` and insert `dto.id` per iteration to prevent duplicates *within* the same JSON file; skip blank-name rows; show a clear message when `importedCount == 0 && !dtos.isEmpty`.
   - **Misleading "Sample Data Loaded" alert (`SettingsView.swift:177-186`):** Use the returned count from `DemoDataSeeder.seedIfNeeded(...)`; if `0`, inform the user they already have subscriptions tracked instead of claiming samples were loaded.
   - **Paywall clarity & error preservation (`PaywallView.swift:4, 141-151, 248, 358-364`):**
     - Add trust note below pricing cards/CTA: *"No account required. Pro is securely linked to your Apple ID — tap Restore Purchases anytime on any device."*
     - Update comparison row (`line 248`) to cover **PDF, Excel & CSV Export** (Free) + **JSON Backup** (Pro), and update header doc comment `$7.99` → `$10.00`.
     - In `handleRestore` (line 363), show `revenueCat.errorMessage ?? L10n.tr("No previous Pro purchases were found for this Apple Account.")` so real StoreKit errors aren't hidden.
   - **Settings Upgrades (`SettingsView.swift`):**
     - Replace iOS Settings link with `NavigationLink` to `LanguagePickerView` (23 locales + System Default).
     - Add **Export PDF Report (`.pdf`)** and **Export Excel (`.xlsx`)** (Free) alongside CSV (Free) and JSON Backup/Restore (Pro) via `ActivityShareSheet`.
     - Add *"No login needed · Linked to Apple ID"* clarity note near Restore Purchases / Pro card.
     - In `sendTestNotification()` denied-permission alert (lines 370-374), include an `"Open Settings"` button.

---

### P2 — Visual & Edge-Case Polish

10. **Calendar historical projection & hit targets (`RenewalCalendarView.swift:47-55, 199, 218`):** Avoid projecting recurring dots strictly before `calendar.startOfDay(for: item.startDate)` when scrolling to past months; expand prev/next month button hit targets to `44×44pt` with `.accessibilityLabel`.
11. **Dynamic sample preview dates (`QuickAddSheetView.swift:563-574`):** Format `runSampleBulkScanPreview()` dates relative to `Date()` instead of hardcoded `"Dec 22, 2026"` / `"Jan 3, 2027"`.
12. **Onboarding dead state & locale (`OnboardingFlowView.swift:13, 414`):** Remove unused `@State private var currencySearchText = ""`; pass `preferences.effectiveLocale` to `DemoDataSeeder.seedIfNeeded`.

---

## C. December 10, 2026 Compliance, 23-Language L10n & HelpfulBench URL Audit (Linux Code-Level)

- **Environment Constraint:** Audited at code/project/manifest level on Linux (`xcodebuild`, Simulator, device tests, and `ruby -c` not executed on this host).
- **HelpfulBench URL Unification (`Shared/AppConstants.swift`, `SettingsView.swift`, `PaywallView.swift`, `PrivacyPolicySheetView.swift`, `AppStoreMetadata/metadata/en-US/description.txt`):** Updated `privacyPolicyURL` to `https://helpfulbench.com/apps/kanso/privacy`, added `supportURL` (`https://helpfulbench.com/apps/kanso/support`), kept `appleStandardEULAURL` (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`) and `supportEmail` (`support@helpfulbench.com`), wired in-app `SafariView` links in Settings, Paywall, and Privacy sheet while preserving offline `PrivacyPolicySheetView`.
- **StoreKit 2 & RevenueCat (`RevenueCatManager.swift`, `PaywallView.swift`):** Added `hasLoadedStoreProducts` reload guard on `.task`, `Transaction.updates` listener + `Transaction.currentEntitlements` validation (`revocationDate == nil`, unexpired `expirationDate`), lazy `Product.products(for:)` fetch, unconditional Guideline `3.1.2` auto-renewal/24-hour cancellation disclosures with dynamic `pkg.localizedPriceString`, and localized fallback copy (`refreshLocalizedCopy(locale:)`).
- **23-Language L10n & Widget Localization (`Shared/L10n.swift`, `LanguagePickerView.swift`, `UpcomingRenewalsWidget.swift`, `Localizable.xcstrings`, `InfoPlist.xcstrings`, `Tests/L10nTests.swift`):** Verified `"system"` + 23 locales and `"no" -> "nb"` normalization; routed all `LanguagePickerView` and `UpcomingRenewalsWidget` UI strings through `L10n.tr(..., locale:)`; verified `479` `Localizable.xcstrings` keys and `2` `InfoPlist.xcstrings` keys across all `23` locales (`0` missing).
- **Privacy Manifests, Accessibility & Project Wiring (`PrivacyInfo.xcprivacy`, `scripts/generate_project.rb`, `project.pbxproj`):** Added isolated XML `PrivacyInfo.xcprivacy` files (`CA92.1`, `1C8F.1`, `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`) for App and Widget targets; resolved all `critical`/`high` accessibility findings (`critical=0 high=0`); confirmed `app-store-compliance-guard.sh` reports `CLEAR.`. See [06-app-store-compliance-audit.md](file:///media/anhnq1/Data/Document/Freelancer/PakTool/subscription-tracker-ios/docs/06-app-store-compliance-audit.md).
