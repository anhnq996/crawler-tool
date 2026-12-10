# AegisVault — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `photo-vault-ios/`  
**Targets:** `PhotoVault` (`com.helpfulbench.photovault`), `PhotoVaultWidget` (`com.helpfulbench.photovault.widgets`), `PhotoVaultTests` (`com.helpfulbench.photovault.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), `KNOWN_REGIONS = %w[Base en vi]`, zero external SPM dependencies.

---

## Target & File Inventory

### `Shared/` (Compiled into Both `PhotoVault` & `PhotoVaultWidget`)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.photovault`, `aegisvault://` deep links, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), `freeItemLimit = 50`, `freeAlbumLimit = 2`, cryptographic iteration defaults.
2. `Shared/L10n.swift` — Immediate EN/VI `.lproj` resolution (`aegisvault.selectedLanguageCode`).
3. `Shared/VaultEnums.swift` — `VaultScope`, `VaultMediaKind`, `VaultMediaFilter`, `VaultSortOrder`, `VaultSecurityEventKind`, `AutoLockTimeout`.
4. `Shared/WidgetSnapshot.swift` — Strictly discreet lock & backup-check snapshot (zero private media exposure).

### `App/Sources/Core/`
5. `Core/Models/VaultAlbum.swift` — SwiftData `@Model` scoped albums (`primary` / `decoy`).
6. `Core/Models/VaultItem.swift` — SwiftData `@Model` encrypted media items (`photo`, `video`, `pdf`).
7. `Core/Models/FailedAccessAttempt.swift` — SwiftData `@Model` break-in attempt log (`primary` scoped).
8. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted to `group.com.helpfulbench.photovault`.
9. `Core/Services/PinKeyDerivation.swift` — RFC 8018 PBKDF2-HMAC-SHA256 (`CryptoKit`), constant-time equality, AES-GCM Master Vault Key wrapping.
10. `Core/Services/KeychainStore.swift` — `SystemKeychainStore` (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`) + `InMemoryKeychainStore` for tests.
11. `Core/Services/VaultCryptoService.swift` — Per-file `AES.GCM` 256-bit blob & thumbnail encryption (`FileProtectionType.complete`), filename sanitization, cascade deletion, tracked temp video playback file lifecycle.
12. `Core/Services/VaultAuthService.swift` — `@MainActor @Observable` Primary & Decoy PIN verification, cooldown lockout, and `LocalAuthentication` biometric quick-unlock.
13. `Core/Services/MediaImportService.swift` — `PhotosUI` batch photo/video import, PDF/file import, optional `PHPhotoLibrary` original removal helper, and `VaultDeletionHelper`.
14. `Core/Services/EncryptedBackupService.swift` — Password-protected `.aegisvault` archive export & cross-device deduplicated restore.
15. `Core/Services/PVStoreManager.swift` — Native StoreKit 2 (`$11.99` Lifetime / `$5.99/yr` Annual, `Transaction.currentEntitlements`, `AppStore.sync()`).
16. `Core/Services/DemoVaultSeeder.swift` — Synthetic local sample items & PDFs for Simulator evaluation.

### `App/Sources/UI/`
17. `UI/DesignSystem/` — `ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift` (`VaultSyncService`, `PrivacyCurtainView`, `PrivacyCurtainWindowController`, `ShareSheet`, `SafariView`).
18. `UI/Components/PinPadView.swift` — Reusable tactile PIN keypad with biometric shortcut.
19. `UI/Screens/Onboarding/OnboardingFlowView.swift`
20. `UI/Screens/Lock/VaultLockScreenView.swift`
21. `UI/Screens/MainTabView.swift`
22. `UI/Screens/Vault/VaultHomeView.swift` & `MediaDetailView.swift`
23. `UI/Screens/Albums/AlbumsView.swift`
24. `UI/Screens/Security/SecurityView.swift`
25. `UI/Screens/Paywall/PaywallView.swift`
26. `UI/Screens/Settings/SettingsView.swift`
27. `UI/AegisVaultApp.swift`

### `WidgetExtension/`, Resources, Configs, Tests & Scripts
28. `WidgetExtension/Sources/PhotoVaultWidgetBundle.swift` & `VaultStatusWidget.swift`
29. `App/Info.plist`, `App/PhotoVault.entitlements`, `App/Configuration.storekit`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`
30. `App/Resources/Assets.xcassets/` (1024px Light/Dark/Tinted icons), `Localizable.xcstrings`, `InfoPlist.xcstrings`
31. `Tests/` — `VaultCryptoTests.swift`, `PinKeyDerivationTests.swift`, `EncryptedBackupTests.swift`, `VaultFreeTierAndPrivacyTests.swift`
32. `scripts/generate_project.rb` & `docs/05-code-audit.md`
