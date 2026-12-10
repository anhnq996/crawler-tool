# BeamRemote — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `tv-remote-ios/`  
**Targets:** `TVRemote` (`com.helpfulbench.tvremote`), `TVRemoteWidget` (`com.helpfulbench.tvremote.widgets`), `TVRemoteTests` (`com.helpfulbench.tvremote.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.tvremote`, deep links `beamremote://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), free tier limits, external links.
2. `Shared/L10n.swift` — In-app live locale resolver (`system`, `en`, `vi`) matching `blood-pressure-tracker-ios`.
3. `Shared/TVBrand.swift` — `TVBrand` enum with ports, icons, colors, and capability flags.
4. `Shared/WidgetSnapshot.swift` — `WidgetTVSummary`, `WidgetSnapshot`, `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models & State (`App/Sources/Core/`)
5. `Core/Models/TVEnums.swift` — `TVCommand`, `TVStreamingApp` (with Samsung/LG/Roku IDs), `TVConnectionState`, `TouchpadSensitivity`, `TVMacroStep`, `DiscoveredTV`.
6. `Core/Models/TVDevice.swift` — SwiftData `@Model` for saved TVs with pairing token, MAC, IP/port validation helpers.
7. `Core/Models/TVMacro.swift` — SwiftData `@Model` for multi-step macros persisted cleanly via JSON `stepsJSON`.
8. `Core/State/AppPreferences.swift` — `@MainActor @Observable` user preferences.

### Core Networking, Drivers & Services (`App/Sources/Core/Services/`)
9. `Core/Services/LocalNetworkSecurity.swift` — `LANHostValidator` + `LocalNetworkTLSDelegate`.
10. `Core/Services/TVProtocolDriver.swift` — Driver protocol + key mapping utilities.
11. `Core/Services/SamsungTizenClient.swift` — Samsung Tizen WS/WSS driver + `/api/v2/` parser.
12. `Core/Services/LGWebOSClient.swift` — LG WebOS SSAP driver + command/handshake builders.
13. `Core/Services/RokuECPClient.swift` — Roku ECP HTTP driver + `/query/device-info` XML parser.
14. `Core/Services/AndroidTVClient.swift` — Android TV LAN TCP driver + pairing status feedback.
15. `Core/Services/WakeOnLANService.swift` — Strict MAC validator + 102-byte magic packet builder + UDP sender.
16. `Core/Services/DemoTVDriver.swift` — Interactive virtual TV state + driver for offline/Simulator testing.
17. `Core/Services/TVDiscoveryService.swift` — Bonjour `NWBrowser` + SSDP UDP M-SEARCH + SSDP response parser + IP probe.
18. `Core/Services/TVConnectionManager.swift` — Active connection state machine, command dispatcher, macro runner, token saver.
19. `Core/Services/TVStoreManager.swift` — StoreKit 2 Pro Lifetime (`$9.99`) & Annual (`$4.99/yr`) manager.
20. `Core/Services/TVBackupService.swift` — JSON backup/restore (deduplicated, per-call `ISO8601DateFormatter`) + formula-safe CSV export.
21. `Core/Services/DemoDataSeeder.swift` — Seeds Interactive Demo TV + starter macros (`Movie Night`, `Bedtime Off`).

### SwiftUI Design System & Screens (`App/Sources/UI/`)
22. `UI/DesignSystem/ThemeColors.swift`
23. `UI/DesignSystem/Typography.swift`
24. `UI/DesignSystem/CardSurface.swift`
25. `UI/DesignSystem/RemoteButtonStyle.swift`
26. `UI/DesignSystem/HapticEngine.swift`
27. `UI/DesignSystem/UIHelpers.swift` (`TVSyncService`, `SafariView`, `ShareSheet`, `JSONDocumentExporter`)
28. `UI/BeamRemoteApp.swift` (`@main`, `AppRouter`, `ModelContainer`, idle timer sync, StoreKit launch init)
29. `UI/Screens/Onboarding/OnboardingFlowView.swift`
30. `UI/Screens/MainTabView.swift`
31. `UI/Screens/Remote/RemoteControlView.swift`
32. `UI/Screens/Remote/TVKeyboardSheetView.swift`
33. `UI/Screens/AppsMacros/AppsAndMacrosView.swift`
34. `UI/Screens/Devices/DevicesView.swift`
35. `UI/Screens/Paywall/PaywallView.swift`
36. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension (`WidgetExtension/`)
37. `WidgetExtension/Info.plist` & `WidgetExtension/WidgetExtension.entitlements`
38. `WidgetExtension/Sources/BeamRemoteWidgetBundle.swift`
39. `WidgetExtension/Sources/QuickRemoteWidget.swift`

### Resources, Tests & Scripts
40. `App/Info.plist`, `App/TVRemote.entitlements`, `App/Configuration.storekit`
41. `App/Resources/Assets.xcassets/` (with Light/Dark/Tinted `1024×1024` AppIcons), `Localizable.xcstrings` (`en`/`vi`), `InfoPlist.xcstrings` (`en`/`vi`)
42. `Tests/`: `TVProtocolPayloadTests.swift`, `WakeOnLANTests.swift`, `TVDiscoveryParserTests.swift`, `TVBackupServiceTests.swift`
43. `scripts/generate_project.rb`
44. `docs/05-code-audit.md`
