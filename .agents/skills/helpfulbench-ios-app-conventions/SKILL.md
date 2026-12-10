---
name: helpfulbench-ios-app-conventions
description: >-
  Enforces HelpfulBench (`com.helpfulbench.*`) reverse-DNS bundle identifiers,
  App Groups, StoreKit 2 setup, Xcode project generation, localization, and
  portfolio collision checks whenever creating, configuring, auditing, or
  updating any iOS/SwiftUI app project in this workspace.
---

# HelpfulBench iOS App Conventions

Use these standards whenever scaffolding, modifying, or auditing any iOS / SwiftUI project (`*-ios/`) in this repository.

## 1. Mandatory Reverse-DNS Naming (`com.helpfulbench.*`)

Never use `com.paktool.*`, `com.parktool.*`, or `com.example.*` in any code, config, plist, entitlement, test, or Xcode project generator. Always derive identifiers from a short lowercase app slug `<slug>` under `com.helpfulbench`:

| Identifier Type | Pattern | Example (`decibellab` / `decibelmeter`) |
|---|---|---|
| Main App Bundle ID | `com.helpfulbench.<slug>` | `com.helpfulbench.decibelmeter` |
| Widget Extension Bundle ID | `com.helpfulbench.<slug>.widgets` | `com.helpfulbench.decibelmeter.widgets` |
| Unit Test Bundle ID | `com.helpfulbench.<slug>.tests` | `com.helpfulbench.decibelmeter.tests` |
| App Group ID | `group.com.helpfulbench.<slug>` | `group.com.helpfulbench.decibelmeter` |
| iCloud Container (optional) | `iCloud.com.helpfulbench.<slug>` | `iCloud.com.helpfulbench.bptracker` |
| Widget `kind` | `com.helpfulbench.<slug>.<widget-id>` | `com.helpfulbench.decibelmeter.quick-meter` |
| `DispatchQueue` / Log Subsystem | `com.helpfulbench.<slug>.<subsystem>` | `com.helpfulbench.videocompressor.rw` |

> Note: "PakTool" remains solely the name of the root Python market-research CLI (`src/paktool/`) and niche reports (`data/exports/`). All iOS app package/bundle identifiers belong to **HelpfulBench** (`com.helpfulbench.*`).

## 2. Standard iOS Build, Signing & Architecture Conventions

- **Compiler & SDK Baseline:** `SWIFT_VERSION = '5.0'`, `IPHONEOS_DEPLOYMENT_TARGET = '17.0'`, zero external Swift Package Manager (SPM) dependencies (100% native Apple frameworks).
- **Signing & Regions:** `CODE_SIGN_STYLE = 'Automatic'`, `DEVELOPMENT_TEAM = '9S62582432'`, `KNOWN_REGIONS = %w[Base en vi]`, generated reproducibly via `scripts/generate_project.rb` (plus a shared `<App>.xcscheme` with `App/Configuration.storekit` attached).
- **StoreKit 2 Monetization:** Configure `App/Configuration.storekit` with `_developerTeamID: "9S62582432"`, one non-consumable lifetime product (`pro_lifetime_v1`), and one annual subscription (`pro_annual_v1`). Always verify active purchases with `Transaction.currentEntitlements` at launch and `AppStore.sync()` on restore so Lifetime purchases are never forgotten after updates.
- **Localization (`en` + `vi`):** Route UI text through `Shared/L10n.swift` (`L10n.tr(...)`) backed by `App/Resources/Localizable.xcstrings` and `App/Resources/InfoPlist.xcstrings`. Do not use `String(localized:)` outside `Shared/L10n.swift`, and avoid `Dictionary(uniqueKeysWithValues:)`.
- **Widget Target Isolation:** `WidgetExtension/Sources/` may import only Apple frameworks and `Shared/` symbols (zero references to `Core/` or `SwiftData`). Add `Localizable.xcstrings` to both the App and Widget resource build phases, and render `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular` Lock Screen widgets.

## 3. Existing Portfolio Registry (14 Apps)

Check this table before naming App #15+ so Bundle IDs, App Groups, and URL schemes never collide:

| Folder | App Name | Main Bundle ID | App Group | URL Scheme |
|---|---|---|---|---|
| `baby-tracker-ios` | CribNote | `com.helpfulbench.babytracker` | `group.com.helpfulbench.babytracker` | `cribnote://` |
| `blood-pressure-tracker-ios` | PulseLog | `com.helpfulbench.bptracker` | `group.com.helpfulbench.bptracker` | `pulselog://` |
| `bluetooth-finder-ios` | SignalPing | `com.helpfulbench.bluetoothfinder` | `group.com.helpfulbench.bluetoothfinder` | `signalping://` |
| `decibel-meter-ios` | DecibelLab | `com.helpfulbench.decibelmeter` | `group.com.helpfulbench.decibelmeter` | `decibellab://` |
| `outfit-planner-ios` | ClosetCraft | `com.helpfulbench.outfitplanner` | `group.com.helpfulbench.outfitplanner` | `closetcraft://` |
| `pdf-scanner-ios` | VaultScan | `com.helpfulbench.pdfscanner` | `group.com.helpfulbench.pdfscanner` | `vaultscan://` |
| `photo-cleaner-ios` | CleanRoll | `com.helpfulbench.photocleaner` | `group.com.helpfulbench.photocleaner` | `cleanroll://` |
| `photo-vault-ios` | AegisVault | `com.helpfulbench.photovault` | `group.com.helpfulbench.photovault` | `aegisvault://` |
| `subscription-tracker-ios` | Kanso | `com.helpfulbench.subtracker` | `group.com.helpfulbench.subtracker` | `kanso://` |
| `teleprompter-ios` | CueLens | `com.helpfulbench.teleprompter` | `group.com.helpfulbench.teleprompter` | `cuelens://` |
| `tv-remote-ios` | BeamRemote | `com.helpfulbench.tvremote` | `group.com.helpfulbench.tvremote` | `beamremote://` |
| `video-compressor-ios` | ClipSlim | `com.helpfulbench.videocompressor` | `group.com.helpfulbench.videocompressor` | `clipslim://` |
| `white-noise-ios` | HushDrift | `com.helpfulbench.whitenoise` | `group.com.helpfulbench.whitenoise` | `hushdrift://` |
| `work-hours-tracker-ios` | ShiftLedger | `com.helpfulbench.workhours` | `group.com.helpfulbench.workhours` | `shiftledger://` |

*(iCloud-enabled schemas: `iCloud.com.helpfulbench.bptracker`, `iCloud.com.helpfulbench.outfitplanner`, `iCloud.com.helpfulbench.subtracker`.)*

## 4. Verification Command

Run this check from the repository root after scaffolding or renaming any `*-ios/` project to confirm zero legacy package prefixes and full internal consistency across `AppConstants.swift`, `App/Info.plist`, `.entitlements`, and `scripts/generate_project.rb`:

```bash
python3 - << 'EOF'
import os, re, glob

root = "."
app_dirs = sorted(d for d in os.listdir(root) if d.endswith("-ios") and os.path.isdir(os.path.join(root, d)))
errors = []

for app in app_dirs:
    app_path = os.path.join(root, app)
    for dp, _, fns in os.walk(app_path):
        for fn in sorted(fns):
            if fn.endswith((".png", ".jpg", ".jpeg", ".pdf", ".mp4", ".zip")):
                continue
            p = os.path.join(dp, fn)
            try:
                txt = open(p, encoding="utf-8").read()
            except Exception:
                continue
            if re.search(r"com\.paktool|parktool", txt, re.I):
                errors.append(f"Legacy package string in {os.path.relpath(p, root)}")

    consts = open(os.path.join(app_path, "Shared/AppConstants.swift"), encoding="utf-8").read()
    bundle_id = re.search(r'bundle(?:ID|Identifier)\s*=\s*"([^"]+)"', consts).group(1)
    group_id = re.search(r'appGroupID\s*=\s*"([^"]+)"', consts).group(1)
    rb_txt = open(os.path.join(app_path, "scripts/generate_project.rb"), encoding="utf-8").read()
    wid_ent = open(os.path.join(app_path, "WidgetExtension/WidgetExtension.entitlements"), encoding="utf-8").read()

    if not bundle_id.startswith("com.helpfulbench."):
        errors.append(f"{app}: bundle_id {bundle_id} must start with com.helpfulbench.")
    if f"'{bundle_id}'" not in rb_txt or f"'{bundle_id}.widgets'" not in rb_txt:
        errors.append(f"{app}: generate_project.rb missing {bundle_id} targets")
    if group_id not in wid_ent:
        errors.append(f"{app}: WidgetExtension.entitlements missing {group_id}")

assert not errors, "\n".join(errors)
print(f"OK: {len(app_dirs)} HelpfulBench iOS projects verified clean.")
EOF
```
