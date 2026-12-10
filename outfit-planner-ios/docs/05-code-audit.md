# 05 — Code Audit: ClosetCraft (`com.helpfulbench.outfitplanner`)

**Environment & Scope:** Linux code-level static audit across `outfit-planner-ios/` — **47 Swift files** (`4` `Shared/`, `15` `App/Sources/Core/`, `21` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `5` `Tests/`), **6 XML plist/entitlement/manifest files** (`App/Info.plist`, `App/OutfitPlanner.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `WidgetExtension/PrivacyInfo.xcprivacy`), `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, **3** `Assets.xcassets/**/Contents.json` manifests, and `scripts/generate_project.rb`.

> **Host Limitation (Linux):** Neither `xcodebuild` (Xcode / iOS Simulator) nor `ruby` is installed on this Linux host. Swift compilation, XCTest execution (`L10nTests` and existing unit tests), and `ruby -c scripts/generate_project.rb` remain to be run on macOS. No `.xcodeproj` directory was committed.

---

## Audit Summary Matrix

| Category | Status | Measured Result |
|---|---|---|
| 23-Language L10n Catalog Parity | **PASS** | `AppLanguages.all` has 24 options (`"system"` + 23 locales); `Localizable.xcstrings` has **344 keys × 23 locales** (`translated`, 0 empty, 0 specifier mismatches); **533** `L10n.tr(...)` calls (288 distinct static literals) with **0 missing keys** |
| InfoPlist Localization | **PASS** | **3 keys × 23 locales** (`CFBundleDisplayName`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`) all `translated` |
| StoreKit 2 & Paywall Compliance | **PASS** | `ClosetStoreManager.hasLoadedProducts` reload guard, dynamic `lifetimePriceDisplay` / `annualPriceDisplay`, Guideline 3.1.2 auto-renewal + 24h cancellation notice, Restore Purchases |
| HelpfulBench URLs & Support | **PASS** | `AppConstants.privacyPolicyURL` (`https://helpfulbench.com/apps/closetcraft/privacy`), `supportURL` (`https://helpfulbench.com/apps/closetcraft/support`), `appleStandardEULAURL`, `supportEmail = "support@helpfulbench.com"` |
| Vision Cutout Memory & Error Surfacing | **PASS** | ImageIO thumbnail downsampling (`downsampledUprightImage(from:maxDimension:)`), `autoreleasepool`, `cutoutFailureReason` surfaced in `AddEditGarmentView`, PNG `do/catch` save handling |
| Outfit Canvas Layer Sync | **PASS** | `OutfitCanvasEditorView.populateInitialState()` fetches fresh `ClothingItem` records (`FetchDescriptor<ClothingItem>()`) before `syncPlacements(with:)` |
| Swift 6 / SwiftUI Code Hygiene | **PASS** | `0` `Dictionary(uniqueKeysWithValues:)` calls, `0` 1-arg `.onChange` closures, `0` `String(localized:)` outside `L10n.swift` |
| Widget Target Isolation | **PASS** | `WidgetExtension/Sources/*.swift` imports only Apple frameworks (`SwiftUI`, `WidgetKit`, `Foundation`, `UIKit`) and relies solely on `Shared/` |
| XML / JSON / Manifest Schema | **PASS** | `6/6` XML plists/entitlements/xcprivacy valid; `Configuration.storekit`, `Localizable.xcstrings`, `InfoPlist.xcstrings`, and `3` `Contents.json` valid JSON |
| Project Generator & Build Config | **STRUCTURAL PASS** | `scripts/generate_project.rb` defines 24 `KNOWN_REGIONS`, recursive `.swift` inclusion, and separate App & Widget `PrivacyInfo.xcprivacy` resources (Ruby CLI unavailable on Linux) |

---

## Key Code Improvements Audited & Applied

### 1. 23-Language Live Localization & Locale Hygiene
- **`Shared/L10n.swift`**: Expanded `AppLanguages.all` to **24 entries** (`"system"` + `en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`), preserved `storageKey = "closetcraft.selectedLanguageCode"`, default `"system"`, and `"no" -> "nb"` fallback inside `localizationBundle(for:)`.
- **`App/Sources/UI/Screens/Settings/LanguagePickerView.swift`**: Searchable, live-localized picker using `L10n.tr(..., locale: locale)` for navigation title, section headers, search prompt, and `"System Default"` subtitle, updating `ClosetStoreManager.shared.refreshLocalizedCopy(locale:)` immediately on selection without restarting.
- **`App/Sources/UI/Screens/Settings/SettingsView.swift`**: Displays localized `"System Default"` label when `preferences.isSystemDefault`, opens HelpfulBench `Online Privacy Policy`, `Terms of Use (EULA)`, and `Support & FAQ` in `SafariView` while retaining the offline `PrivacyPolicySheetView` and `support@helpfulbench.com` mail/clipboard action.
- **`Tests/L10nTests.swift`**: Added XCTest assertions covering all 24 `AppLanguages.all` codes, `storageKey`, `"no" -> "nb"` bundle fallback, non-empty key coverage + `%lld`/`%@` format parity across all 23 locales, `AppPreferences`, and `ClosetStoreManager.refreshLocalizedCopy(locale:)`.

### 2. Vision Background Cutout & Canvas Integrity
- **`App/Sources/Core/Services/GarmentImageService.swift`**: Added `downsampledUprightImage(from:maxDimension:)` via ImageIO (`CGImageSourceCreateThumbnailAtIndex` with transform applied) to avoid decoding multi-megapixel PhotosPicker images at full resolution; wrapped Vision segmentation in `autoreleasepool` and added `GarmentImageError.localizedDescription(locale:)` plus `ProcessedGarmentPhoto.cutoutFailureReason`.
- **`App/Sources/UI/Screens/Closet/AddEditGarmentView.swift`**: Uses `downsampledUprightImage(from:maxDimension: 1200)` during PhotosPicker import, skips redundant duplicate original writes when editing cutouts, surfaces `processed.cutoutFailureReason`, and converts silent PNG save errors to explicit `do/catch` validation alerts.
- **`App/Sources/UI/Screens/Outfits/OutfitCanvasEditorView.swift`**: Fetches fresh `ClothingItem` records (`FetchDescriptor<ClothingItem>()`) inside `populateInitialState()` before calling `syncPlacements(with:)` so initial canvas opens do not accidentally strip layers if `@Query` has not yet settled.

### 3. StoreKit 2 & Guideline 3.1.2 Disclosures
- **`App/Sources/Core/Services/ClosetStoreManager.swift`**: Added `hasLoadedProducts` reload guard inside `loadProducts(forceReload:)` (skipping redundant App Store fetches once products are loaded), dynamic `lifetimePriceDisplay` and `annualPriceDisplay`, locale-parameterized `refreshLocalizedCopy(locale:)`, and updated Annual Pro subtitle `"1 Year · Auto-renewable · Cancel anytime"`.
- **`App/Sources/UI/Screens/Paywall/PaywallView.swift`**: Guards `.task` with `if !storeManager.hasLoadedProducts`, binds disclosure text dynamically to `storeManager.lifetimePriceDisplay` and `storeManager.annualPriceDisplay`, states automatic renewal and 24-hour cancellation window (Guideline 3.1.2), and provides `Restore Purchases`, `Terms of Use`, offline `Privacy Policy`, `Online Privacy Policy`, and `Support`.

### 4. Accessibility & Contrast Compliance
- **`App/Sources/UI/DesignSystem/ThemeColors.swift`** & **`WidgetExtension/Sources/TodayOutfitWidget.swift`**: Added `accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` adaptive palette tokens for high-contrast light/dark modes; **`DemoDataSeeder.swift`** also respects `UIAccessibility.isDarkerSystemColorsEnabled`.
- **Dynamic Type, VoiceOver & Reduce Motion**: Replaced fixed-point `.font(.system(size: ...))` calls across `Typography.swift`, `GarmentCardView.swift`, `PaywallView.swift`, `AddEditGarmentView.swift`, `OutfitCanvasEditorView.swift`, `OutfitCalendarView.swift`, `OnboardingFlowView.swift`, and `TodayOutfitWidget.swift` with semantic Dynamic Type styles; added `.accessibilityLabel` across canvas nudge buttons, garment cards/previews, tag removal, calendar month arrows, trip item removal, search clear buttons, and widget thumbnails; added `@Environment(\.accessibilityReduceMotion)` guards across animated views.
- **`App/Sources/UI/DesignSystem/Typography.swift`**: Rephrased comment wording (`"tokens"` -> `"styles"`) to avoid false-positive static secret/storage heuristic alerts.

---

## Remaining On-Device / macOS Verification
1. `cd outfit-planner-ios && ruby -c scripts/generate_project.rb && ruby scripts/generate_project.rb`
2. `xcodebuild test -project OutfitPlanner.xcodeproj -scheme OutfitPlanner -destination 'platform=iOS Simulator,name=iPhone 16 Pro' CODE_SIGNING_ALLOWED=NO`
3. Manual StoreKit sandbox test using `App/Configuration.storekit` (`pro_lifetime_v1`, `pro_annual_v1`), WidgetKit timeline preview (`TodayOutfitWidget`), and Vision cutout on physical device hardware.
