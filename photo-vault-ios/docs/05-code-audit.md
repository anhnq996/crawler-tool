# 05 — Code & Localization Static Audit Report (`photo-vault-ios`)

> **Environment Note (Important):** This audit was conducted as a **static source-level code audit on Ubuntu Linux** (`xcodebuild` and iOS Simulator runtime execution were not performed on this host). All cryptographic, concurrency, UI, localization, and project configuration findings below reflect direct inspection of all Swift files, `.xcstrings` catalogs, plists, entitlements, StoreKit config, and `PhotoVault.xcodeproj/project.pbxproj`, plus automated Python/shell static validators.

---

## 1. Scope & File Inventory

- **Targets:** `PhotoVault` (`com.helpfulbench.photovault`), `PhotoVaultWidget` (`com.helpfulbench.photovault.widgets`), `PhotoVaultTests` (`com.helpfulbench.photovault.tests`)
- **Total Swift Source Files Verified:** **40** (`Shared/`: 4, `App/`: 29, `WidgetExtension/`: 2, `Tests/`: 5)
- **Project Configuration:** `SWIFT_VERSION = 5.0`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `DEVELOPMENT_TEAM = 9S62582432`, App Group `group.com.helpfulbench.photovault`, zero SPM dependencies.

---

## 2. Localization Expansion (System Default + 23 Languages)

| Component | Status | Details |
|---|---|---|
| `Shared/L10n.swift` | Remediated | Expanded `AppLanguages.all` to **24 entries** matching Kanso (`"system"` System Default + 23 locales: `en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`). Preserved `storageKey = "aegisvault.selectedLanguageCode"` and `"system"` default. Added Norwegian macro-code `"no" -> "nb"` fallback in `localizationBundle(for:)`. |
| `App/Sources/UI/Screens/Settings/LanguagePickerView.swift` | Added | Searchable language picker matching Kanso UX, with **every UI label, search placeholder, empty-state label, and section header/footer** routed explicitly through `L10n.tr(..., locale: locale)` so in-app switching renders immediately across all screens. |
| `App/Sources/UI/Screens/Settings/SettingsView.swift` | Updated | Replaced the inline `Picker` with `NavigationLink` to `LanguagePickerView()`, passed `.environment(\.locale, locale)` onto sheets, and exposed `Terms (EULA)` in `Privacy & Support`. |
| `App/Resources/Localizable.xcstrings` | Complete (100%) | Translated **328 unique runtime `L10n.tr` keys × 23 locales = 7,544 string units** using idiomatic native copy and verified format specifier parity (`%@`, `%lld`). |
| `App/Resources/InfoPlist.xcstrings` | Complete (100%) | Translated all **3 keys** (`CFBundleDisplayName`, `NSFaceIDUsageDescription`, `NSPhotoLibraryUsageDescription`) across all **23 locales** (69 string units). |
| `Tests/L10nTests.swift` | Added | Verifies `AppLanguages.all.count == 24`, `"system"` default, `"aegisvault.selectedLanguageCode"` storage key, `"no" -> "nb"` bundle mapping, `AppPreferences` live switching, `PVStoreManager.refreshLocalizedCopy()`, 100% 23-locale coverage across both `.xcstrings` files, and specifier parity. |
| `PhotoVault.xcodeproj/project.pbxproj` & `scripts/generate_project.rb` | Updated | Updated `KNOWN_REGIONS` to `Base` + all 23 locales (`24` entries), added `LanguagePickerView.swift` and `L10nTests.swift`, and attached `PrivacyInfo.xcprivacy` to both App and Widget targets. |

---

## 3. Deep Feature Code Audit & Remediations

### 3.1 Cryptography, Key Derivation & Memory Hygiene (`App/Sources/Core/Services/`)
- **`PinKeyDerivation.swift` (Fixed):** Added `defer` `resetBytes(in:)` memory zeroing for transient key/secret `Data` buffers in `generateRandomBytes(count:)`, `deriveKey(secret:salt:iterations:keyByteCount:)`, `createKeyBundle(pin:masterKey:)`, and `verifyAndUnwrapMasterKey(pin:bundle:)`, preventing lingering raw PIN UTF-8 bytes and intermediate unwrapped master keys in heap memory.
- **`VaultAuthService.swift` (Fixed):** Zeroed raw `SymmetricKey` byte buffers (`bioKeyData`, `rawData`) immediately after deriving/storing the biometric-wrapped key bundle in `authenticateWithBiometrics()` and `storeBiometricMasterKey(_:)`.
- **`EncryptedBackupService.swift` & `VaultCryptoService.swift` (Fixed):**
  - Replaced `buf.load(as: UInt32.self)` and zero-based `subdata(in:)` offsets with unaligned-safe big-endian byte shifting indexed from `archiveData.startIndex` so `Data` subslices with non-zero or non-4-byte-aligned `startIndex` cannot trap or misread header fields. Added regression test `testUnalignedArchiveSliceParsesSafely()` in `Tests/EncryptedBackupTests.swift`.
  - Rejected whitespace-only backup passwords (`backupPassword.trimmingCharacters(in: .whitespacesAndNewlines).count >= 8`). Added regression check in `Tests/EncryptedBackupTests.swift`.
  - Wrapped `JSONDecoder().decode` failures in `.invalidPasswordOrCorruptedArchive` rather than leaking raw decoding errors.
  - Added atomic rollback in `restoreArchive(...)`: if any item encryption or insertion throws mid-restore, newly written blob/thumbnail files and inserted SwiftData models are cleaned up before rethrowing.
  - Added `VaultCryptoService.writeProtectedTemporaryArchive(_:fileName:)` inside `exportDirectory` (`FileProtectionType.complete` + URL resource `isExcludedFromBackup = true`), ensuring `.aegisvault` exports share lifecycle cleanup with `deleteAllTemporaryExportFiles()` on lock, purge, and relaunch.

### 3.2 Vault Isolation, Decoy Vault Hygiene & Deletion Flows
- **`SettingsView.swift` (Fixed):** Fixed `resetCurrentScope()` when triggered in `.primary` scope so that wiping the primary vault (which wipes Keychain and resets PINs) also purges orphaned `.decoy` vault items/blobs and calls `deleteAllTemporaryExportFiles()`. Previously, resetting Primary orphaned unrecoverable Decoy files on disk.
- **`SecurityView.swift` (Fixed):**
  - Hid the `Biometric Quick Unlock` toggle whenever `activeScope != .primary` and guarded against mutating `preferences.biometricUnlockEnabled` from Decoy mode (biometric unlock always targets `.primary` only — never leaking `.primary` state inside `.decoy` settings).
  - Ignored/cleared stale `router.pendingBackupSheet` deep-link routes while unlocked in Decoy mode (`unlock(scope: .decoy)`), blocking `.aegisvault` backup/restore UI when not in `.primary`.
  - Shredded exported `.aegisvault` and decrypted temporary files cleanly after `ShareSheet` dismissal via `VaultCryptoService.shared.deleteTemporaryExportFile(at:)`.

### 3.3 UI, Concurrency, Media Viewer & Privacy Curtain
- **`UIHelpers.swift` (Fixed):** Updated `PrivacyCurtainWindowController` so the solid opaque shield window (`UIWindow(windowScene:)`) uses `.isHidden = false` at `UIWindow.Level.alert.rawValue + 10` **without** calling `makeKeyAndVisible()` (avoiding key-window hijacking on return from background), and cleared `rootViewController = nil` in `hide()`.
- **`MediaDetailView.swift` (Fixed):**
  - Fixed pinch-to-zoom state snapback by separating `committedZoomScale` and `@GestureState private var activePinchScale: CGFloat = 1.0`.
  - Added `Task.isCancelled` / `!Task.isCancelled` guards before applying async decrypted media results.
  - Surfaced explicit `exportErrorMessage` alerts when `exportSingleItem()` fails instead of silently discarding errors.
  - Added a `Coordinator` to `PDFKitRepresentableView` tracking `loadedData` so switching or updating encrypted PDFs reliably reloads the `PDFDocument`.
  - Respects `@Environment(\.accessibilityReduceMotion)` around zoom animations and adds VoiceOver `.accessibilityLabel`s on action buttons.
- **`VaultHomeView.swift` (Fixed):** Added bounds checking in `onDelete`, passed explicit active `locale` into `MediaImportService`, reported partial free-tier limit skips in `handleFileImport`, handled empty export failures with alert feedback + selection clearing in `exportSelectedItems()`, and added `!Task.isCancelled` in `EncryptedThumbnailView`.
- **`MediaImportService.swift` (Fixed):** Added explicit `locale: Locale = L10n.activeLocale` parameter passed to `L10n.tr(...)` for generated item titles.
- **`OnboardingFlowView.swift` (Fixed):** Guarded `withAnimation` with `@Environment(\.accessibilityReduceMotion)` and removed hardcoded currency figure `($11.99)` from static copy.
- **`AlbumsView.swift` (Fixed):** Added localized VoiceOver `.accessibilityLabel` on the add button and icon picker buttons (`"Album Icon %lld"`).

### 3.4 StoreKit 2, WidgetKit & Code Hygiene Checks
- **`PVStoreManager.swift` & `PaywallView.swift`:** Added `hasLoadedStoreProducts` (`PVStoreManager`) and switched `PaywallView` `.task` guard from `packages.isEmpty` to `!storeManager.hasLoadedStoreProducts` so offline cold starts retry `loadProducts()` when the paywall opens. Updated Annual Pro subtitle and `legalSection` copy for App Store Guideline `3.1.2` with dynamic localized prices from StoreKit 2 (`annualPrice` / `lifetimePrice`), full duration (`1 year`), auto-renewal notice (`24 hours`), Apple Account cancellation path, and live Privacy Policy sheet, EULA Safari view, and **Manage Subscriptions** (`openURL(AppConstants.appleSubscriptionsManageURL)`). Verified StoreKit 2 `VerificationResult` handling and `Transaction.updates` singleton listener task (`transactionListenerTask`).
- **`WidgetExtension/Sources/VaultStatusWidget.swift`:** Verified complete vault isolation — imports only SwiftUI/WidgetKit/`Shared/`, reads ONLY discreet status metadata (`isPro`, `isVaultLocked`, `isPinConfigured`, `privacyCurtainEnabled`, `lastBackupDate`, `updatedAt`) via App Group `WidgetSnapshot`, and NEVER exposes vault media items, counts, titles, or thumbnails. Uses `Color.clear` for Lock Screen accessory widgets.
- **Banned Pattern Audit (Passed):** Verified zero occurrences of `Dictionary(uniqueKeysWithValues:)`, 1-argument `.onChange(of:)`, `String(localized:)` outside `Shared/L10n.swift`, or `TODO`/`FIXME` placeholders across all 40 Swift files.

---

## 4. Static Verification Summary (Post-Final Edit)

| Check | Command | Outcome |
|---|---|---|
| Swift Syntax & Delimiter Balance | Python brace/paren/bracket balance check across 40 `.swift` files | Passed (`0` imbalances) |
| Banned Pattern & Widget Isolation Scan | Python static scan across `Shared/`, `App/`, `WidgetExtension/`, `Tests/` | Passed (`0` violations) |
| Localization Parity (`Localizable.xcstrings` + `InfoPlist.xcstrings`) | Python validation (`328` keys + `3` plist keys × `23` locales) | `100%` coverage (`0` missing/empty, exact specifier parity) |
| HelpfulBench PhotoVault & Portfolio Collision Audit | Static verification of team `9S62582432`, `SWIFT_VERSION = 5.0`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `com.helpfulbench.photovault*` IDs, `group.com.helpfulbench.photovault`, `aegisvault://` against all `*-ios/` sibling apps | `OK: PhotoVault HelpfulBench invariants & zero portfolio collisions verified.` |
| App Store Compliance Guard | `bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh photo-vault-ios` | `CLEAR. 0 critical risks` (`critical=0`, `high=1` accepted custom scheme `BOTH-UNSAFE-DEEPLINK`, `medium=1` manual `APPLE-2.3-AGE-RATING-2026`) |
| Privacy Manifest Validator | `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py` on App & Widget manifests | Passed (`exit 0`) |
| Accessibility Compliance Audit | `python3 tools/app-store-compliance/scripts/accessibility-audit.py photo-vault-ios` | `critical=0 high=0 medium=13 low=9` (all 13 `medium` are offscreen bitmap/PDF renderers in `DemoVaultSeeder.swift` & `MediaImportService.swift`; `0` UI view issues) |
