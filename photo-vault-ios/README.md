# AegisVault — AES-256 Local Photo, Video & Document Vault (iOS & WidgetKit)

**AegisVault** is a zero-server, ad-free, privacy-first encrypted media vault for iOS 17+ built exclusively with native Apple frameworks (**SwiftUI**, **SwiftData**, **CryptoKit**, **Security**, **LocalAuthentication**, **PhotosUI**, **AVKit**, **PDFKit**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero telemetry, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_41_photo-vault.md`) to fix the biggest complaints against incumbent photo vault apps:
- **Zero Blurred App-Switcher Leak:** Covers the entire window (including active modal sheets/players) with a solid opaque **Privacy Curtain** the instant `scenePhase != .active` (`inactive` or `background`).
- **True Per-File `CryptoKit` AES-GCM 256-Bit Encryption:** Full media blobs and thumbnails are individually encrypted and written under `FileProtectionType.complete`, with path-traversal filename sanitization and cascade deletion.
- **Iterated `HMAC<SHA256>` Key Derivation & Keychain Isolation:** Master Vault Keys are wrapped via 100,000-iteration PBKDF2-HMAC-SHA256 with random 32-byte salts and stored in iOS Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`), paired with Face ID / Touch ID (`LocalAuthentication`) and a custom PIN keypad with a Failed Attempt Access Log.
- **Dual-Vault Decoy PIN:** Entering a distinct Decoy PIN unlocks a cryptographically separate decoy key and isolated album space with zero leakage of primary vault items, break-in logs, or backup metadata.
- **Encrypted `.aegisvault` Backup & Restore:** Password-protected archives (150,000-round PBKDF2-HMAC-SHA256 + AES-GCM with header AAD authentication) export to Files / iCloud Drive so upgrading or servicing an iPhone at the Genius Bar never causes permanent photo loss.
- **Honest Free Tier (`50` Items, 0 Ads Forever) + Pay-Once `$11.99` Lifetime / `$5.99/yr` Annual:** Native StoreKit 2 (`Transaction.currentEntitlements` + `AppStore.sync()` restore).

---

## Project Structure

- `Shared/` — `AppConstants`, `L10n` (System Default + 23 locales), `VaultEnums`, and discreet `WidgetSnapshot` compiled into both App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`VaultAlbum`, `VaultItem`, `FailedAccessAttempt`), `AppPreferences`, `PinKeyDerivation` (RFC 8018 PBKDF2-HMAC-SHA256), `KeychainStore`, `VaultCryptoService` (`AES.GCM` + temp video playback cleanup), `VaultAuthService`, `MediaImportService`, `EncryptedBackupService` (`.aegisvault`), `PVStoreManager`, and `DemoVaultSeeder`.
- `App/Sources/UI/` — Design System, reusable `PinPadView`, Onboarding, Custom PIN Lock Screen, Encrypted Vault Grid/List & `MediaDetailView` (`UIImage`, `PDFKit`, `AVKit` video player), Albums, Security & Backup, Paywall, and Settings.
- `WidgetExtension/` — Discreet Home & Lock Screen Shield widgets (`aegisvault://`) displaying ONLY lock status & last backup check (never thumbnails, counts, or album names).
- `Tests/` — XCTest unit test suites (`VaultCryptoTests`, `PinKeyDerivationTests`, `EncryptedBackupTests`, `VaultFreeTierAndPrivacyTests`).
- `scripts/generate_project.rb` — Reproducible `PhotoVault.xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`).

---

## Export Compliance Note

AegisVault sets `ITSAppUsesNonExemptEncryption = true` (`YES`) in `App/Info.plist` because the app uses standard Apple OS-provided cryptography (`CryptoKit` AES-256-GCM, `PBKDF2-HMAC-SHA256`, and iOS `FileProtectionType.complete`) to encrypt user photos, videos, and PDFs at rest and export portable password-protected `.aegisvault` backup archives outside the device. Because only Apple OS standard cryptographic algorithms are used, no CCATS or French ANSSI filing is required for App Store Connect submission (`export.md` / `PLATFORM-MECHANICS-2026.md` §1.4).

---

## macOS Setup, Build & Test

> Note: Source files were authored on Ubuntu Linux without Xcode installed. Generate the `.xcodeproj` and execute unit tests on macOS:

```bash
cd photo-vault-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open PhotoVault.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project PhotoVault.xcodeproj \
  -scheme PhotoVault \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Simulator & Real-Device Testing
1. Tap **Try Demo Vault (PIN: `2580`)** in Onboarding to provision encrypted sample photos & a sample PDF locally.
2. Test **Privacy Curtain** by opening any media item and entering the iOS App Switcher (`scenePhase != .active`).
3. Test **StoreKit 2** `$11.99` Lifetime / `$5.99/yr` Annual purchases and **Restore Purchases** using `App/Configuration.storekit` (attached to `PhotoVault.xcscheme`).
