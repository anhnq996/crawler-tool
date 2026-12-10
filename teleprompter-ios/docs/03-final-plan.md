# CueLens — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `teleprompter-ios/`  
**Targets:** `Teleprompter` (`com.helpfulbench.teleprompter`), `TeleprompterWidget` (`com.helpfulbench.teleprompter.widgets`), `TeleprompterTests` (`com.helpfulbench.teleprompter.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), `KNOWN_REGIONS = %w[Base en vi]`, zero external SPM dependencies.

---

## 1. File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.teleprompter`, URL scheme `cuelens://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), free tier script limit (`5`), WPM/layout bounds, external URLs.
2. `Shared/L10n.swift` — Live in-app locale switcher (`system`, `en`, `vi`) backed by `UserDefaults.standard` and `group.com.helpfulbench.teleprompter`.
3. `Shared/TeleprompterEnums.swift` — `ScriptCategory`, `PrompterScrollMode`, `VideoResolutionPreset`, `CameraLensPosition`, `StudioOrientationLock`, `CountdownDurationOption`, `PrompterDockMode`.
4. `Shared/WidgetSnapshot.swift` — `WidgetScriptSummary`, `WidgetSnapshot`, `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models, State & Services (`App/Sources/Core/`)
5. `Core/Models/TeleprompterScript.swift` — SwiftData `@Model` script entity with per-script teleprompter styling, `Mirror X/Y`, WPM bounds, word count & duration estimators, and cascading `takes`.
6. `Core/Models/RecordingTake.swift` — SwiftData `@Model` take entity with relative `videoFileName` resolution inside `Documents/CueLensTakes/` and local video deletion helper.
7. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted to `group.com.helpfulbench.teleprompter`.
8. `Core/Services/VoiceSyncMatcher.swift` — Pure tokenizer, fuzzy lookahead matcher, Levenshtein similarity, and silence pause detector.
9. `Core/Services/VoiceTrackingEngine.swift` — `@MainActor @Observable` on-device `SFSpeechRecognizer` engine with `NSLock` audio bridge and clean Constant-WPM fallback.
10. `Core/Services/CameraRecorderEngine.swift` — `@MainActor @Observable` `AVCaptureSession` + `AVCaptureMovieFileOutput` + `AVCaptureAudioDataOutput` + `SimulatorTakeVideoGenerator` + `PHPhotoLibrary` `.addOnly` exporter.
11. `Core/Services/ScriptImportParser.swift` — Reliable local parser for `.txt`, `.md`, `.rtf`, and `.pdf` (`PDFKit`) with security-scoped URL access.
12. `Core/Services/ScriptBackupService.swift` — Lossless UUID-deduplicated JSON script backup/restore + `.md` export.
13. `Core/Services/DemoScriptSeeder.swift` — Seeds 4 creator scripts on demand.
14. `Core/Services/CLStoreManager.swift` — StoreKit 2 manager (`$14.99` Lifetime / `$6.99/yr` Annual, `AppStore.sync()`, honest free tier checks).

### SwiftUI Design System & Screens (`App/Sources/UI/`)
15. `UI/DesignSystem/` — `ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift` (`CLSyncService`, `DocumentPickerRepresentable`, `RemoteKeyCommandBridge`, `OrientationLockHelper`, `SafariView`, `ShareSheet`).
16. `UI/CueLensApp.swift` — `@main App`, `AppRouter` (`cuelens://`), `ModelContainer([TeleprompterScript.self, RecordingTake.self])`, launch setup & background hardware teardown.
17. `UI/Screens/Onboarding/OnboardingFlowView.swift`
18. `UI/Screens/MainTabView.swift`
19. `UI/Screens/Scripts/` — `ScriptsLibraryView.swift`, `ScriptEditorSheet.swift`
20. `UI/Screens/Studio/` — `PrompterStudioView.swift`, `CameraPreviewRepresentable.swift`
21. `UI/Screens/Takes/` — `TakesLibraryView.swift`, `TakeDetailView.swift`
22. `UI/Screens/Paywall/PaywallView.swift`
23. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension, Resources, Tests & Config
24. `WidgetExtension/` — `Info.plist`, `WidgetExtension.entitlements`, `Sources/TeleprompterWidgetBundle.swift`, `Sources/QuickPromptWidget.swift`.
25. `App/` — `Info.plist`, `Teleprompter.entitlements`, `Configuration.storekit`, `Resources/Assets.xcassets/` (with 3 `1024x1024` icons), `InfoPlist.xcstrings`, `Localizable.xcstrings`.
26. `Tests/` — `VoiceSyncMatcherTests.swift`, `ScriptImportParserTests.swift`, `ScriptBackupServiceTests.swift`.
27. `scripts/generate_project.rb` & `docs/05-code-audit.md`.
