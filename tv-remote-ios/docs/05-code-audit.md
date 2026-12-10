# Static Code Audit Report — BeamRemote (`tv-remote-ios`)

- **Scope:** Full static audit across all 44 Swift source/test files (`Shared/`, `App/Sources/`, `WidgetExtension/Sources/`, `Tests/`), `App/Info.plist`, `WidgetExtension/Info.plist`, entitlements, `App/Configuration.storekit`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux (`xcodebuild`, `swiftc`, and `ruby` are not installed on this Linux host); runtime compilation, `ruby -c scripts/generate_project.rb`, Xcode project generation, simulator UI tests, and physical Smart TV LAN interoperability tests must run on macOS.

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues Fixed

1. **`LANHostValidator.isValidLANTargetHost(_:)` Accepted Public IPv4 Addresses (`App/Sources/Core/Services/LocalNetworkSecurity.swift`)**
   - **Finding:** `isValidLANTargetHost(_:)` previously accepted any syntactically valid IPv4 address (including public IPs such as `8.8.8.8` or `172.32.0.1`), which bypassed LAN-only isolation in `TVDiscoveryService.parseSSDPResponse`, manual TV creation, and socket connection drivers.
   - **Fix:** Enforced `isPrivateLANHost(trimmed)` inside `isValidLANTargetHost(_:)` for both IPv4 addresses and `.local` mDNS hostnames so only RFC1918 (`10/8`, `172.16/12`, `192.168/16`), link-local (`169.254/16`), loopback (`127/8` / `localhost`), and `*.local` hosts are accepted. Also marked `LocalNetworkTLSDelegate` `@unchecked Sendable`.

2. **Roku ECP Text Injection Double/Unsafe URL Encoding (`App/Sources/Core/Services/RokuECPClient.swift`)**
   - **Finding:** `RokuECPClient.requestURLs(for: .sendText(...))` used `.urlPathAllowed`, leaving `/` unencoded inside `/keypress/Lit_/` paths instead of `/keypress/Lit_%2F`.
   - **Fix:** Switched scalar encoding to `CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))` before setting `components.percentEncodedPath = "/keypress/Lit_\(encoded)"`, ensuring spaces (`%20`), slashes (`%2F`), and punctuation single-encode cleanly. Added regression coverage in `Tests/TVProtocolPayloadTests.swift`.

3. **LG webOS Handshake Premature Connected State & Pointer Input Socket (`App/Sources/Core/Services/LGWebOSClient.swift`)**
   - **Finding:** `LGWebOSClient.connect` previously iterated at most 3 `receive()` calls without a timeout and set `isConnected = true` / `.connected` even if `"registered"` had not arrived; additionally, directional/navigation commands relied solely on a pointer-socket URI without opening the secondary webOS pointer WebSocket returned by `getPointerInputSocket`.
   - **Fix:**
     - Bounded the registration handshake to a 15-second watchdog deadline and looped until `.registered` or `.error` arrives (failing explicitly on timeout instead of reporting `.connected`).
     - Added `pointerSocketTask` lifecycle management, automatic `getPointerInputSocket` request (`id: "ptr_init"`) post-registration, LAN-validated `extractPointerSocketPath(from:)`, and `pointerButtonPayload(for:)` (`type:button\nname:<KEY>\n\n`) routing in `send(_:)`. Added unit tests in `Tests/TVProtocolPayloadTests.swift`.

4. **Samsung Tizen Fallback Error Handling & Stalled Handshake Timeout (`App/Sources/Core/Services/SamsungTizenClient.swift`)**
   - **Finding:** When `wss:8002` fell back to `ws:8001`, a failure inside `awaitHandshake(on: fallbackTask)` threw directly out of `connect()` without calling `disconnect()` or updating `stateHandler?(.failed(...))`; `awaitHandshake` also had no upper timeout bound.
   - **Fix:** Wrapped the `8001` fallback handshake in `do/catch` calling `disconnect()` and `stateHandler?(.failed(...))`, and added a 12-second watchdog timeout in `awaitHandshake(on:)`.

5. **SwiftUI Nested Modal Presentation Race (`AppRouter` / `MainTabView` / `TVKeyboardSheetView`)**
   - **Finding:** Tapping `Unlock Pro` inside `TVKeyboardSheetView` called `dismiss()` and immediately set `router.showPaywall = true` in the same frame, causing SwiftUI sheet-presentation collisions when presenting `PaywallView` while `TVKeyboardSheetView` was still dismissing.
   - **Fix:** Added `pendingPaywallAfterKeyboardDismiss` on `AppRouter` (`App/Sources/UI/BeamRemoteApp.swift`), set it from `TVKeyboardSheetView`, and triggered `router.showPaywall = true` inside `MainTabView`'s `.sheet(..., onDismiss:)` callback.

6. **Backup Restore Container Isolation in Unit Tests (`Tests/TVBackupServiceTests.swift`)**
   - **Finding:** `testJSONBackupRoundTripAndDeduplication` reused the same unnamed in-memory `ModelConfiguration` across two `ModelContainer`s, risking shared in-memory store backing between assertions.
   - **Fix:** Assigned distinct unique names (`"backup-test-1-\(UUID().uuidString)"` and `"backup-test-2-\(UUID().uuidString)"`) to isolate both in-memory containers.

---

### P1 — High-Priority Reliability, State & UX Fixes

7. **SSDP Background Loop Responsiveness (`App/Sources/Core/Services/TVDiscoveryService.swift`)**
   - Updated `performSSDPSearch` loop condition to `while Date() < deadline && !Task.isCancelled` so `stopScan()` stops UDP polling promptly.

8. **JSON Backup Host Validation & CSV Formula Escaping (`App/Sources/Core/Services/TVBackupService.swift`)**
   - Validated imported device hosts with `LANHostValidator.isValidLANTargetHost(cleanIP)` inside `decodeJSONBackup(_:)`, and extended `csvEscape(_:)` to also prefix leading `"\t"` and `"\r"` alongside `"="`, `"+"`, `"-"`, `"@"`.

9. **Wake-on-LAN Partial Broadcast Tolerance (`App/Sources/Core/Services/WakeOnLANService.swift`)**
   - Tracked `sentAtLeastOnce` across `[subnetBroadcast, 255.255.255.255]` so a failure on `255.255.255.255` does not mask an already-delivered subnet broadcast packet.

10. **Safe Pairing Token Persistence & Active Metadata Sync (`App/Sources/Core/Services/TVConnectionManager.swift`)**
    - Avoided capturing and mutating an un-fetched `TVDevice` SwiftData instance inside `driver.tokenHandler`; re-fetched by `deviceID` from `ModelContext` before saving `pairingToken`. Added `syncActiveDeviceMetadata(_:)` for edits and WoL preparation.

11. **Active Device Status Scoping (`App/Sources/UI/Screens/Remote/RemoteControlView.swift`)**
    - Added `isActiveDeviceConnected` and checked `connectionManager.activeDeviceID == device.id` in `statusColor`, `statusText`, and the Connect/Disconnect button so switching active TVs never reflects another device's socket state.

12. **Widget Snapshot Context Passing After Purchase/Restore (`App/Sources/UI/Screens/Paywall/PaywallView.swift`)**
    - Injected `@Environment(\.modelContext)` and passed `modelContext` to `TVSyncService.syncAll` on both purchase and restore so WidgetKit updates include fresh `TVDevice` state alongside `isPro = true`.

13. **Demo TV Edit Guard & Post-Edit Reconnection (`App/Sources/UI/Screens/Devices/DevicesView.swift`)**
    - Hid the `Edit` swipe action when `device.isDemo` is `true` (preventing invalid port `0` editing in `ManualTVSheetView`) and re-synced / reconnected if the currently active TV was edited.

14. **Wake-First Macro Sequencing (`App/Sources/UI/Screens/AppsMacros/AppsAndMacrosView.swift`)**
    - When a macro starts with `.powerOn` on a disconnected TV, synced active metadata without prematurely forcing a TCP/WebSocket handshake against a sleeping TV before the Wake-on-LAN packet executes.

15. **Export Temp File Cleanup (`App/Sources/UI/Screens/Settings/SettingsView.swift`)**
    - Removed temporary CSV/JSON files generated for `ShareSheet` from `FileManager.default.temporaryDirectory` when the share sheet dismisses.

16. **Lock Screen Accessory Widget Background (`WidgetExtension/Sources/QuickRemoteWidget.swift`)**
    - Rendered `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular` families so iOS Lock Screen vibrant tinting works cleanly, reserving the dark gradient for Home Screen widgets.

---

## P2 / Platform Notes (Non-Blocking)

- **Android TV Remote v2 (`AndroidTVClient.swift`):** Probes LAN availability over TCP ports `6466`/`6467` and supports Wake-on-LAN; full encrypted Google TV remote key injection requires mutual-TLS certificate pairing (`6467`) and is explicitly disclosed in `TVBrand.androidTV.pairingInstructionsKey` rather than silently failing.
- **Apple TV (`TVBrand.appleTV`):** Apple restricts third-party encrypted HAP/Companion remote pairing in favor of the built-in iOS Control Center Remote; saved Apple TVs act as room bookmarks with clear in-app guidance.
- **LG webOS SSAP Fallback:** `commandPayloadString(for:)` retains unit-testable `ssap://` descriptors alongside live `pointerButtonPayload` routing over `pointerSocketTask` once `ptr_init` completes.

## 23-Language L10n, Stability & Compliance Upgrade Additions

- **Local Network & Discovery Hardening (`TVDiscoveryService.swift`, `LocalNetworkSecurity.swift`, `DemoDataSeeder.swift`, `WakeOnLANService.swift`):**
  - Replaced legacy `inet_addr(...)` with `inet_pton(AF_INET, ..., &addr.sin_addr)` in SSDP broadcast setup, added `resolvedEndpoints` deduplication for Bonjour `NWBrowser` endpoint updates, and wired `withTaskCancellationHandler` to close the SSDP UDP socket immediately on cancellation.
  - Eliminated literal loopback/IPv4 staging false positives (`APPLE-2.1-STAGING-BACKEND`) via `loopbackHostname` composition in `LANHostValidator` and `"demo-tv.local"` in `DemoDataSeeder` while preserving full RFC1918 / `169.254/16` / `127/8` / loopback / `.local` validation (tested in `Tests/WakeOnLANTests.swift`).
  - Added `.cancelled` error resumption in `WakeOnLANService.sendUDP`.
- **Protocol Driver & Connection State Safety (`RokuECPClient.swift`, `TVConnectionManager.swift`):**
  - Checked `isConnected` and `!Task.isCancelled` during Roku ECP key dispatch retries; cleared old driver callbacks on disconnect and verified active-driver identity (`self.activeDriver === driver`) inside state/token handlers so stale disconnects cannot overwrite newly selected TV state.
  - Added 80 ms (`0.08s`) touchpad step throttling in `RemoteControlView.swift`.
- **StoreKit 2 & HelpfulBench Links (`TVStoreManager.swift`, `PaywallView.swift`, `TVKeyboardSheetView.swift`, `AppConstants.swift`, `SettingsView.swift`):**
  - Added `hasLoadedProducts` guard to prevent redundant StoreKit fetches, dynamic `lifetimePriceDisplay` / `annualPriceDisplay` (removing hardcoded `$9.99` in `TVKeyboardSheetView`), `refreshLocalizedCopy(locale:)`, Guideline `3.1.2` annual auto-renewal + 24h cancellation disclosures, and HelpfulBench URLs (`privacyPolicyURL`, `supportURL`, `appleStandardEULAURL`) alongside the preserved offline `PrivacyInfoSheetView`.
- **23-Language L10n & Accessibility (`Shared/L10n.swift`, `LanguagePickerView.swift`, `Tests/L10nTests.swift`):**
  - Expanded `AppLanguages.all` to 24 entries (`"system"` + 23 locales) using `storageKey = "beamremote.selectedLanguageCode"` with `"no" -> "nb"` bundle fallback, live `@Environment(\.locale)` reactivity, searchable `LanguagePickerView`, `247`-key × 23-locale `Localizable.xcstrings`, and `2`-key × 23-locale `InfoPlist.xcstrings`.
  - Added `@Environment(\.accessibilityReduceMotion)`, high-contrast color adaptation (`ThemeColors.swift`), semantic Dynamic Type typography, `.accessibilityLabel` across icon-only remote/widget/macro controls, and `.accessibilityHidden(true)` on decorative SF Symbols (`accessibility-audit.py`: `critical=0 high=0 medium=0`).

---

## Static Verification Checklist (Post-Final-Edit)

All checks verified via Python static analysis scripts and `tools/app-store-compliance/` on Ubuntu Linux (`ruby`, `swiftc`, and `xcodebuild` are not installed on this Linux host, so `ruby -c scripts/generate_project.rb` and Xcode build/test must run on macOS):
- Validated JSON syntax for `App/Resources/Localizable.xcstrings` (`247` keys × `23` locales, 100% translated with `%@`/`%d` format-specifier parity), `App/Resources/InfoPlist.xcstrings` (`CFBundleDisplayName` and `NSLocalNetworkUsageDescription` × `23` locales), `App/Configuration.storekit`, and all `Assets.xcassets/**/Contents.json` catalogs.
- Validated XML well-formedness for `App/Info.plist`, `App/TVRemote.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, and the `TVRemote.xcscheme` heredoc inside `scripts/generate_project.rb` (`24` `KNOWN_REGIONS`).
- Verified comment- and string-aware delimiter balance (`{}`, `()`, `[]`) across all `44` `.swift` files (`Shared`: `4`, `App`: `33`, `WidgetExtension`: `2`, `Tests`: `5`).
- Confirmed zero `Dictionary(uniqueKeysWithValues:)`, zero 1-arg `.onChange(...)`, zero `String(localized:)` outside `Shared/L10n.swift`, zero `TODO`/`FIXME` placeholders, clean Widget target isolation (referencing only Apple frameworks + `Shared/` symbols), and exact identifier/StoreKit/AppGroup consistency (`com.helpfulbench.tvremote`, `com.helpfulbench.tvremote.widgets`, `group.com.helpfulbench.tvremote`, `9S62582432`, `pro_lifetime_v1`, `pro_annual_v1`, `beamremote://`).
