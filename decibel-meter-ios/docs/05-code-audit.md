# Code Audit Report — DecibelLab (`decibel-meter-ios`)

- **Scope:** Full code-level audit across all `33` Swift source/test files (`4` `Shared/`, `8` `App/Sources/Core/`, `15` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/DecibelMeter.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Code-level audit and static compliance checks were performed on Ubuntu Linux without macOS Xcode/`xcodebuild` or `ruby` installed. Project generation (`ruby -c scripts/generate_project.rb && ruby scripts/generate_project.rb`), unit/UI test execution (`xcodebuild test`), StoreKit 2 sandbox testing, and physical iPhone microphone/interruption testing must run on macOS.

---

## 1. Summary of Resolved P0 / P1 Findings

### P0 — Blocking / Correctness Issues
- **0 P0 issues** remaining (`0` missing symbols, `0` unbalanced delimiters across all `33` `.swift` files, `0` Widget target isolation violations, `0` JSON/XML syntax failures).

### P1 — Concurrency, Audio Lifecycle, StoreKit 2, Localization & Compliance Fixes

1. **`AVAudioSession` Interruption, Route-Change & Settings-Return Recovery (`App/Sources/Core/Services/AudioMeterEngine.swift`, `App/Sources/UI/DecibelLabApp.swift`)**
   - **Finding:** `AudioMeterEngine` previously did not observe `AVAudioSession.interruptionNotification`, `AVAudioSession.routeChangeNotification`, or `AVAudioEngineConfigurationChange`, leaving `isRunning == true` on frozen audio hardware after phone calls/Siri interruptions or headphone/Bluetooth route changes. Additionally, `startRecordingSession()` skipped permission checks when `authorizationStatus == .notDetermined`, and returning from iOS Settings after granting microphone permission left `lastErrorMessage` populated.
   - **Fix:** Registered main-queue observers (`audioSessionObservers` cleaned up in `deinit`) handling `.began`/`.ended` interruptions (preserving active `isRecordingSession` state across interruptions and resuming via `.shouldResume`), route/configuration changes (`scheduleTapRestartForRouteOrConfigChange`), `.notDetermined` permission prompt path in `startRecordingSession()`, and `handleAppBecameActive()` invoked from `DecibelLabApp` when `scenePhase == .active`.

2. **`startLiveMeter(preferDemoIfDenied: false)` & Dangling Tap Cleanup (`App/Sources/Core/Services/AudioMeterEngine.swift`)**
   - Resolved early return on denied mic permission so `tapBridge.stop()`, `stopDemoTaskOnly()`, `isDemoMode = false`, and `isRunning = false` execute before surfacing `lastErrorMessage`.
   - Wrapped `audioEngine.prepare()` / `try audioEngine.start()` in `do/catch` removing the bus `0` tap if startup throws.

3. **StoreKit 2 Reload Guard & Dynamic Pricing (`App/Sources/Core/Services/DMStoreManager.swift`, `PaywallView.swift`, `LiveMeterView.swift`, `RoomMonitorView.swift`, `OnboardingFlowView.swift`)**
   - **Finding:** `PaywallView` `.task` only checked `storeManager.packages.isEmpty`, which prevented retrying `Product.products(for:)` after an offline cold launch populated deterministic fallback packages. Hardcoded `"$8.99"` / `"$4.99"` strings appeared in `PaywallView`, `RoomMonitorView`, `OnboardingFlowView`, and `SaveSessionSheetView`.
   - **Fix:** Added `hasLoadedProducts` (set `true` in `loadProducts()` only when `!storeProducts.isEmpty`), `lifetimePriceDisplay` / `annualPriceDisplay`, locale-aware `refreshLocalizedCopy(locale:)`, and `PaywallView` `.task` guard `if !storeManager.hasLoadedProducts`. Replaced hardcoded USD prices in all views with dynamic localized values.

4. **23-Language Live Localization & Catalog Parity (`Shared/L10n.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, `App/Resources/*.xcstrings`, `Tests/L10nTests.swift`)**
   - Expanded `AppLanguages.all` to `24` entries (`"system"` + `23` locales, keeping `"decibellab.selectedLanguageCode"` and adding `"no" -> "nb"` fallback).
   - Added searchable `LanguagePickerView.swift` using `L10n.tr(..., locale: locale)` for all visible text, wired via `NavigationLink` in `SettingsView.swift`, and updated `DecibelLabApp` to pass `preferences.effectiveLocale` to `storeManager.refreshLocalizedCopy(locale:)`.
   - Translated `100%` of `App/Resources/Localizable.xcstrings` (`317` keys) and `App/Resources/InfoPlist.xcstrings` (`2` keys: `CFBundleDisplayName`, `NSMicrophoneUsageDescription`) across all `23` locales with `0` missing/unused keys and `0` specifier mismatches; added `Tests/L10nTests.swift`.

5. **HelpfulBench Privacy/Support URLs & Non-Calibrated Disclaimer (`Shared/AppConstants.swift`, `UIHelpers.swift`, `LiveMeterView.swift`, `RoomMonitorView.swift`, `OnboardingFlowView.swift`, `SettingsView.swift`, `PaywallView.swift`, `NoiseReportPDFService.swift`)**
   - Updated `AppConstants` to `privacyPolicyURL = https://helpfulbench.com/apps/decibellab/privacy`, `supportURL = https://helpfulbench.com/apps/decibellab/support`, `appleStandardEULAURL`, and `supportEmail = "support@helpfulbench.com"`; wired online links in `SettingsView` and `PaywallView` while keeping the offline `LocalPrivacySheetView` sheet intact.
   - Added visible localized indicative-only / non-certified Type 1/2 SLM / non-occupational-safety / non-medical disclaimers across `LiveMeterView`, `RoomMonitorView`, `OnboardingFlowView`, `SettingsView`, `LocalPrivacySheetView`, and PDF exports.

6. **Accessibility, Sheet Safety & Export Temp Cleanup (`ThemeColors.swift`, `Typography.swift`, `OnboardingFlowView.swift`, `SessionHistoryView.swift`, `SessionDetailView.swift`, `SettingsView.swift`, `PaywallView.swift`, `QuickMeterWidget.swift`)**
   - Added `accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` support in `ThemeColors.swift`, `@Environment(\.accessibilityReduceMotion)` guards in `OnboardingFlowView.swift` and `DecibelArcGaugeView`, semantic Dynamic Type styles across all SwiftUI views and `QuickMeterWidget`, VoiceOver labels/hidden attributes, single-enum `.sheet(item:)` presentation in `SettingsView`/`PaywallView`, and pre-export temp file cleanup (`cleanupTempShareFile()`).

---

## 2. Static Verification Checklist (Post-Final-Edit)

All checks passed via `python3` and compliance scripts on Ubuntu Linux after the final edits:
- **Swift Files (`33` `.swift` files):** Verified lexer-backed delimiter balance across `4` `Shared/`, `8` `Core/`, `15` `UI/`, `2` `WidgetExtension/`, and `4` `Tests/` files; confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` `TODO`/`FIXME`, `0` 1-arg `.onChange`, strict Widget isolation (`SwiftUI` + `WidgetKit` + `Shared/` only, `Color.clear` for Lock Screen widgets), and zero legacy non-HelpfulBench bundle IDs or `.app` domains.
- **Localization (`317` UI keys + `2` InfoPlist keys × `23` locales):** `0` missing keys, `0` unused keys, `0` empty values, `0` format-specifier mismatches.
- **Privacy Manifests & Compliance Scripts:** `validate-privacy-manifest.py` exited `0` for both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`; `app-store-compliance-guard.sh decibel-meter-ios` reported `CLEAR.` (`critical=0 high=1 medium=1`); `accessibility-audit.py decibel-meter-ios` reported `critical=0 high=0` (`medium=42` strictly in `NoiseReportPDFService.swift` print PDF renderer, `0` UI/Widget medium findings).
