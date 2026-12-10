# AegisVault — UX & Security Architecture (`02-ux-and-architecture.md`)

---

## 1. Visual Design System: Stealth Slate & Cobalt Shield

- **Surfaces (`ThemeColors`):**
  - Dark Shield (`#0A0E14` canvas, `#121822` card surface, `#1A2332` elevated controls) for discreet private viewing.
  - Daylight Mode (`#F4F7FA` canvas, `#FFFFFF` elevated cards) for clean document and PDF readability.
- **Opaque Privacy Curtain (`#0A0E14`):** Solid non-transparent curtain rendered simultaneously in root `ZStack` and via a dedicated `UIWindowScene` overlay (`PrivacyCurtainWindowController`) on `scenePhase != .active`, covering all active modal sheets and video players before iOS captures an App Switcher snapshot.

---

## 2. Cryptographic & Key Management Pipeline

```
User PIN (4–6 digits) + 32-byte random salt
   │  PinKeyDerivation.pbkdf2HMACSHA256 (100,000 rounds)
   ▼
256-bit Key Encryption Key (KEK)
   ├──► Constant-time HMAC verifier tag check
   └──► AES.GCM.open(wrappedMasterKey) ──► 256-bit Master Vault Key (MVK) in RAM only
                                             │
        ┌────────────────────────────────────┴───────────────────────────────────┐
        ▼                                                                        ▼
Primary Scope (`VaultBlobs/primary/`)                              Decoy Scope (`VaultBlobs/decoy/`)
- Primary MVK (wrapped by Primary PIN)                             - Separate Decoy MVK (wrapped by Decoy PIN)
- Optional Biometric Keychain copy                                 - ZERO biometric bypass
  (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`)                 - Isolated albums/items (`vaultScope == .decoy`)
```

- **Per-File Encryption (`VaultCryptoService`):** Both full media blobs (`<UUID>.enc`) and thumbnails (`<UUID>-thumb.enc`) are individually sealed with `AES.GCM.seal` and written with `[.atomic, .completeFileProtection]`. Filenames pass strict path-traversal validation (`sanitizedFileName`).
- **Cascade Cleanup (`VaultDeletionHelper`):** Deleting an item or album+contents removes both the encrypted media blob and encrypted thumbnail from sandbox storage alongside the SwiftData record.
- **Ephemeral Video Playback:** Videos decrypt to `temporaryDirectory/AegisPlayback/<UUID>.<ext>` protected with `.completeFileProtection` and are immediately shredded when the player dismisses, when `scenePhase != .active`, when the vault locks, and on app launch.

---

## 3. Password-Protected `.aegisvault` Backup Format (v1)

```
Bytes  0..9   : Magic "AEGISVLT01" (10 bytes)
Bytes 10..13  : UInt32 big-endian PBKDF2 iteration count (default 150,000)
Bytes 14..45  : Random 32-byte cryptographic salt
Bytes 46..EOF : AES.GCM combined box (12B nonce + ciphertext + 16B tag)
                authenticated with Bytes 0..45 as Additional Authenticated Data (AAD)
```

- **Cross-Device Portability:** Backups decrypt all Primary media & thumbnails using the source device's Primary MVK, encrypt inside the user-password-protected `.aegisvault` container, and on restore re-encrypt each asset under the replacement device's fresh Primary MVK with UUID deduplication.
- **Decoy Exclusion:** `EncryptedBackupService` filters strictly on `vaultScope == .primary`, guaranteeing Decoy contents never leak into Primary backups.

---

## 4. Discreet `WidgetExtension` Architecture

- `PhotoVaultWidget` (`WidgetExtension/Sources/`) imports ONLY Apple frameworks + `Shared/` (`AppConstants`, `L10n`, `WidgetSnapshot`, `WidgetSnapshotStore`).
- `WidgetSnapshot` stores ONLY `isPro`, `isVaultLocked`, `isPinConfigured`, `privacyCurtainEnabled`, `lastBackupDate`, and `updatedAt` — zero thumbnails, zero item counts, zero album names, and zero decoy status.
- Lock screen widgets (`.accessoryCircular`, `.accessoryRectangular`) render `Color.clear` inside `.containerBackground(for: .widget)`.
