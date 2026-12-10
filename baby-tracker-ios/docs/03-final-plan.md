# CribNote — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `baby-tracker-ios/`  
**Targets:** `BabyTracker` (`com.helpfulbench.babytracker`), `BabyTrackerWidget` (`com.helpfulbench.babytracker.widgets`), `BabyTrackerTests` (`com.helpfulbench.babytracker.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), `KNOWN_REGIONS = %w[Base en vi]`, zero external SPM dependencies.

---

## File Inventory (`37` Swift Files)

### Shared (`Shared/` — compiled into App & Widget targets)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.babytracker`, URL scheme `cribnote`, `.cribnote` UTI (`com.helpfulbench.babytracker.syncpack`), StoreKit product IDs (`pro_lifetime_v1`, `pro_annual_v1`), conversion constants.
2. `Shared/L10n.swift` — Instant in-app `.lproj` locale resolver (`cribnote.selectedLanguageCode`, `en`/`vi`/`system`).
3. `Shared/BabyEnums.swift` — `BreastSide`, `FeedingType`, `BottleContentType`, `SleepType`, `DiaperKind`, `BabySex`, `VolumeUnit`, `GrowthUnitSystem`, `TimelineFilterKind`, `BabyAvatarTheme`, `BabyDurationFormatting`.
4. `Shared/WidgetSnapshot.swift` — `WidgetSnapshot`, `WakeWindowState`, `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models, State & Services (`App/Sources/Core/`)
5. `Core/Models/BabyProfile.swift` — `@Model` with cascading relationships to all 5 log models and age formatters.
6. `Core/Models/FeedingLog.swift` — Nursing (`leftDurationSeconds`, `rightDurationSeconds`, `lastSide`), bottle (`amountML`, `bottleContent`), and solids logs.
7. `Core/Models/SleepSession.swift` — Nap / Night sleep sessions.
8. `Core/Models/DiaperLog.swift` — Wet / Dirty / Mixed diaper entries.
9. `Core/Models/PumpingLog.swift` — Left/Right pumping output & duration.
10. `Core/Models/GrowthMeasurement.swift` — Weight (`kg`), Length (`cm`), Head Circumference (`cm`).
11. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted to `group.com.helpfulbench.babytracker`.
12. `Core/Services/BabyTimerEngine.swift` — `@MainActor @Observable` persistent L/R nursing & Nap/Night sleep wall-clock timers.
13. `Core/Services/WHOGrowthCalculator.swift` — WHO 0–24m LMS percentiles, wake-window calculator, daily summary aggregator.
14. `Core/Services/CNStoreManager.swift` — StoreKit 2 (`$12.99` Lifetime / `$5.99/yr` Annual, `Transaction.currentEntitlements`, `AppStore.sync()`).
15. `Core/Services/BabyNotificationScheduler.swift` — `UserNotifications` feed interval & nap sweet-spot alerts with injectable test client.
16. `Core/Services/BabyExportSyncService.swift` — `.cribnote` UUID-deduplicated Partner Sync Pack export/merge, `UIGraphicsPDFRenderer` Pediatrician Visit PDF, RFC-4180 formula-safe CSV, JSON backup.
17. `Core/Services/DemoDataSeeder.swift` — Seeds sample baby (`Maya`) with 7 days of logs and 4 multi-month WHO growth points.

### SwiftUI Design System & Screens (`App/Sources/UI/`)
18. `UI/DesignSystem/` (`5` files) — `ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift` (`CNSyncService`, `ShareSheet`, `SafariView`, `BabyAvatarBadge`).
19. `UI/CribNoteApp.swift` — `@main App`, `AppRouter` (`cribnote://` + `.cribnote` file URL import), `CribNoteNotificationDelegate`, SwiftData `ModelContainer`.
20. `UI/Screens/MainTabView.swift` & `AddEditBabySheet`
21. `UI/Screens/Onboarding/OnboardingFlowView.swift`
22. `UI/Screens/Dashboard/DashboardView.swift` & `QuickLogSheets.swift`
23. `UI/Screens/Timeline/TimelineLogView.swift`
24. `UI/Screens/Trends/TrendsGrowthView.swift`
25. `UI/Screens/Paywall/PaywallView.swift`
26. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension, Resources, Tests & Scripts
27. `WidgetExtension/Sources/` (`2` files) — `BabyTrackerWidgetBundle.swift`, `CribNoteStatusWidget.swift`
28. `Tests/` (`4` files) — `BabyTimerEngineTests.swift`, `WHOGrowthCalculatorTests.swift`, `BabyExportSyncServiceTests.swift`, `BabyNotificationSchedulerTests.swift`
29. `App/Info.plist`, `App/BabyTracker.entitlements`, `App/Configuration.storekit`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`
30. `App/Resources/` (`Assets.xcassets`, `InfoPlist.xcstrings`, `Localizable.xcstrings`)
31. `scripts/generate_project.rb` & `docs/05-code-audit.md`
