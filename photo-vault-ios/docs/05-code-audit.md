# Static Code Audit Report — AegisVault (`photo-vault-ios`)

- **Scope:** Full static audit across all `38` Swift source/test files (`4` `Shared/`, `12` `App/Sources/Core/`, `16` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/PhotoVault.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and statically audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, simulator UI tests, and physical iPhone Face ID / StoreKit / PhotosPicker tests must run on macOS (`ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved During Self-Audit

### P0 — Blocking / Correctness Issues Fixed

1. **Missing `import CryptoKit` in `VaultHomeView.swift`**
   - **Finding:** `EncryptedThumbnailView` referenced `SymmetricKey?` without importing `CryptoKit`, which would fail compilation on macOS.
   - **Fix (`App/Sources/UI/Screens/Vault/VaultHomeView.swift` line 1):** Added `import CryptoKit` and expanded `.task(id:)` to include `item.id`, `item.vaultScopeRaw`, and key presence.

---

### P1 — Concurrency, Sheet Lifecycle, & Security Isolation Fixes

1. **SwiftData `@Model` Crossing `Task.detached` & Mid-Flight Temp Video Cleanup (`App/Sources/UI/Screens/Vault/MediaDetailView.swift`)**
   - **Finding:** `EncryptedVideoPlayerSheet.preparePlayback()` previously captured `@Model` `VaultItem` directly inside `Task.detached` and did not check cancellation if the sheet dismissed while decrypting.
   - **Fix (`MediaDetailView.swift` lines 353–375):** Extracted `Sendable` primitives (`fileName`, `scope`, `ext`) on `@MainActor` before `Task.detached`, verified `isSheetActive && !Task.isCancelled` upon completion (deleting the temp file immediately if dismissed mid-flight), and cleared `player?.replaceCurrentItem(with: nil)` + `deleteAllTemporaryPlaybackFiles()` on `.onDisappear` and `scenePhase != .active`.

2. **SwiftUI Sheet Dismissal Collision on `.aegisvault` Export (`App/Sources/UI/Screens/Security/SecurityView.swift`)**
   - **Finding:** `SecurityView` previously toggled `showBackupExportSheet = false` and assigned `exportedBackupURL = url` in the same synchronous turn, risking a presentation collision before the password prompt dismissed.
   - **Fix (`SecurityView.swift` lines 228–244):** Added `@State private var pendingExportShareURL: URL?` and promoted `exportedBackupURL` inside `.sheet(isPresented: $showBackupExportSheet, onDismiss:)`.

3. **Decoy PIN Setup Transient Scope Switch Eliminated (`App/Sources/Core/Services/VaultAuthService.swift` & `SecurityView.swift`)**
   - **Finding:** Seeding optional decoy sample photos after `setupDecoyPIN` temporarily switched `authService.activeScope` to `.decoy` and back.
   - **Fix (`VaultAuthService.swift` line 214, `SecurityView.swift` lines 492–506):** Returned `@discardableResult SymmetricKey` directly from `setupDecoyPIN(_:verifyingPrimaryPIN:)` so `DemoVaultSeeder.seedDecoySamplesIfEmpty` encrypts into `.decoy` storage without flipping `activeScope`.

4. **Transient `.inactive` -> `.active` Transitions No Longer Trigger Premature Auto-Lock (`App/Sources/Core/Services/VaultAuthService.swift`)**
   - **Finding:** `applyAutoLockIfNeeded(timeout:)` previously locked whenever `backgroundedAt == nil` or `timeout == .immediate`, which would lock the vault during transient `.inactive` system prompts (Face ID confirmation, StoreKit purchase sheets, Photos permission alerts, or Control Center) that never entered `.background`.
   - **Fix (`VaultAuthService.swift` lines 384–399):** Guarded `guard let backgroundedAt else { return }` strictly *before* checking `timeout == .immediate` and cleared `backgroundedAt` cleanly when `!isUnlocked`, ensuring only genuine `.background` transitions trigger auto-lock (covered by `PinKeyDerivationTests`).

5. **Cancelled Cooldown Task CPU Spin Eliminated (`App/Sources/UI/Screens/Lock/VaultLockScreenView.swift`)**
   - **Finding:** `runCooldownCountdown()` previously ignored `CancellationError` inside `while authService.remainingCooldownSeconds > 0`, which could spin without delay if `.task(id:)` cancelled while cooldown remained active.
   - **Fix (`VaultLockScreenView.swift` lines 137–149):** Added `!Task.isCancelled` loop/exit guards and explicitly returned on `try await Task.sleep(for: .seconds(1))` cancellation.

6. **Protected & Tracked ShareSheet Temporary Export Hardening (`VaultCryptoService.swift`, `VaultHomeView.swift`, `MediaDetailView.swift`, `AegisVaultApp.swift`, `SettingsView.swift`)**
   - **Finding:** Decrypted `ShareSheet` temporary files in `VaultHomeView` and `MediaDetailView` previously wrote with `[.atomic]` only and were not tracked for purge on `lockVault()` or app relaunch.
   - **Fix (`VaultCryptoService.swift` lines 325–394, `VaultAuthService.swift` lines 371–377, `AegisVaultApp.swift` lines 60–62):** Centralized temporary export creation inside `VaultCryptoService.createTemporaryExportFile(...)` with `[.atomic, .completeFileProtection]` inside a `FileProtectionType.complete`-protected `AegisExports` directory, purging on ShareSheet `onDismiss`, `lockVault()`, Settings cache purge, and app launch (without deleting mid-`.inactive` ShareSheet handoff; covered by `VaultCryptoTests`).

---

## Architecture & Security Checks Verified

- **Cryptography & Keychain (`PinKeyDerivation`, `KeychainStore`, `VaultCryptoService`, `VaultAuthService`):**
  - Per-file `AES.GCM` 256-bit sealing for both full media blobs and thumbnails under `FileProtectionType.complete`, strict path-traversal validation (`sanitizedFileName`), and cascade deletion (`VaultDeletionHelper`).
  - Standard RFC 8018 PBKDF2-HMAC-SHA256 (`100,000` rounds for PIN KEK wrapping, `150,000` rounds for `.aegisvault` backups) with 32-byte random salts, constant-time verifier tag comparison, and Keychain items pinned to `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
  - Strict Dual-Vault Decoy PIN isolation: separate Decoy MVK, separate `VaultBlobs/decoy/` directory, scoped queries, matching PIN length requirement, and Primary-only concealment of break-in logs / Decoy settings / Primary backups when in Decoy mode.
- **Privacy Curtain & Ephemeral Playback (`AegisVaultApp`, `UIHelpers`, `MediaDetailView`):**
  - On `scenePhase != .active`, `PrivacyCurtainWindowController` presents an opaque `UIWindow` over the entire `UIWindowScene` (covering all sheets/modals) alongside root `ZStack` `PrivacyCurtainView`, while `deleteAllTemporaryPlaybackFiles()` immediately purges decrypted video files.
- **Encrypted `.aegisvault` Backups (`EncryptedBackupService`):**
  - Binary header `"AEGISVLT01"` + big-endian iteration count + 32-byte salt authenticated as AES-GCM AAD; excludes `.decoy` scope; deduplicates UUIDs and re-encrypts under the replacement device's Primary MVK.
- **Discreet `WidgetExtension` & StoreKit 2 (`VaultStatusWidget`, `PVStoreManager`):**
  - `WidgetSnapshot` contains ONLY lock status & last backup check date (zero thumbnails, zero media counts, zero album names); imports only Apple frameworks + `Shared/`; renders `Color.clear` for Lock Screen widgets.
  - `PVStoreManager` verifies `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check) and runs `AppStore.sync()` on restore; `ITSAppUsesNonExemptEncryption = false` documented accurately for standard Apple OS `CryptoKit` / Data Protection usage.

---

## Static Verification Checklist (Post-Final-Edit)

All checks passed via `python3` static verification on Ubuntu Linux after the final edits (**0 errors**):
- **JSON & Assets (`6` JSON, `3` PNG):** Validated `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit` (`pro_lifetime_v1` `$11.99`, `pro_annual_v1` `$5.99`, `_developerTeamID: "9S62582432"`, `3.0`), `Assets.xcassets/Contents.json`, `AccentColor.colorset/Contents.json`, `AppIcon.appiconset/Contents.json`, and verified 3 `1024x1024` PNG icons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- **XML & Project Config (`4` XML/plist + `<Scheme>` heredoc):** Validated `App/Info.plist` (`NSFaceIDUsageDescription`, `NSPhotoLibraryUsageDescription`, `ITSAppUsesNonExemptEncryption = false`, `aegisvault://`), `App/PhotoVault.entitlements` (App Group only), `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements` (App Group only), and the dedented `<Scheme>` heredoc in `scripts/generate_project.rb`.
- **Swift Delimiters & Rules (`38` `.swift` files):** Verified comment- and string-aware `{}`/`()`/`[]` balance across `4` `Shared/`, `12` `Core/`, `16` `UI/`, `2` `WidgetExtension/`, and `4` `Tests/` files; confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` deferred task markers, `0` 1-arg `.onChange` usages, clean Widget isolation, and unique `aegisvault.selectedLanguageCode` storage key.
- **Localization (`318` keys / `367` `L10n.tr(...)` calls):** Verified 100% EN+VI coverage across `Localizable.xcstrings` and `InfoPlist.xcstrings`, non-empty UTF-8 values, `0` unused/missing keys, and 100% matching format specifiers & argument counts.
