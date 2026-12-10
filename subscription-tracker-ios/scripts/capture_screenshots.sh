#!/usr/bin/env bash
set -euo pipefail

# Kanso Automated App Store Screenshot Capture & Compositing Pipeline
# Captures raw Simulator frames on iPhone 17 Pro Max & iPad Pro 13-inch (M5)
# and composites all 25 App Store Connect PNGs (5 frames x 5 required sizes).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

BUNDLE_ID="com.helpfulbench.subtracker"
SCHEME="SubscriptionTracker"
PROJECT_PATH="$PROJECT_ROOT/SubscriptionTracker.xcodeproj"

IPHONE_NAME="${IPHONE_SIM_NAME:-iPhone 17 Pro Max}"
IPAD_NAME="${IPAD_SIM_NAME:-iPad Pro 13-inch (M5)}"
IOS_RUNTIME="${IOS_SIM_RUNTIME:-iOS 26.3}"

APP_PATH=""
RAW_DIR="$PROJECT_ROOT/AppStoreMetadata/screenshots/raw"
OUT_DIR="$PROJECT_ROOT/AppStoreMetadata/screenshots"
DERIVED_DATA="/tmp/kanso-screenshots-dd"
SKIP_BUILD=0
APPEARANCE="light"
LANG_CODE="en"
LOCALE_CODE="en_US"
LOCALE_EXPLICIT=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  --app <path>          Use prebuilt .app bundle (skips xcodebuild)
  --raw-dir <dir>       Directory for raw simulator captures (default: AppStoreMetadata/screenshots/raw)
  --out-dir <dir>       Output directory for composited App Store PNGs (default: AppStoreMetadata/screenshots)
  --iphone <name>       iPhone simulator name (default: "$IPHONE_NAME")
  --ipad <name>         iPad simulator name (default: "$IPAD_NAME")
  --appearance <mode>   Simulator appearance: light | dark (default: light)
  --lang <code>         AppleLanguages launch override (default: en)
  --locale <id>         AppleLocale launch override (default: en_US)
  -h, --help            Show this help message
EOF
}

default_locale_for_lang() {
  case "$1" in
    en)      echo "en_US" ;;
    en-GB)   echo "en_GB" ;;
    vi)      echo "vi_VN" ;;
    ja)      echo "ja_JP" ;;
    ko)      echo "ko_KR" ;;
    de)      echo "de_DE" ;;
    fr)      echo "fr_FR" ;;
    es)      echo "es_ES" ;;
    it)      echo "it_IT" ;;
    pt-BR)   echo "pt_BR" ;;
    pt-PT)   echo "pt_PT" ;;
    nl)      echo "nl_NL" ;;
    pl)      echo "pl_PL" ;;
    sv)      echo "sv_SE" ;;
    da)      echo "da_DK" ;;
    nb)      echo "nb_NO" ;;
    fi)      echo "fi_FI" ;;
    cs)      echo "cs_CZ" ;;
    tr)      echo "tr_TR" ;;
    zh-Hans) echo "zh_Hans_SG" ;;
    zh-Hant) echo "zh_Hant_TW" ;;
    th)      echo "th_TH" ;;
    id)      echo "id_ID" ;;
    *)       echo "en_US" ;;
  esac
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --app)
      APP_PATH="$2"
      SKIP_BUILD=1
      shift 2
      ;;
    --raw-dir)
      RAW_DIR="$2"
      shift 2
      ;;
    --out-dir)
      OUT_DIR="$2"
      shift 2
      ;;
    --iphone)
      IPHONE_NAME="$2"
      shift 2
      ;;
    --ipad)
      IPAD_NAME="$2"
      shift 2
      ;;
    --appearance)
      APPEARANCE="$2"
      shift 2
      ;;
    --lang)
      LANG_CODE="$2"
      if [[ "$LOCALE_EXPLICIT" -eq 0 ]]; then
        LOCALE_CODE="$(default_locale_for_lang "$2")"
      fi
      shift 2
      ;;
    --locale)
      LOCALE_CODE="$2"
      LOCALE_EXPLICIT=1
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
  esac
done

# Resolve exact available Simulator UDID by device name (preferring IOS_RUNTIME)
resolve_sim_udid() {
  local device_name="$1"
  local udid=""

  udid="$(xcrun simctl list devices available | awk -v runtime="-- ${IOS_RUNTIME} --" -v dev="$device_name" '
    $0 == runtime { in_section=1; next }
    /^-- / { in_section=0 }
    in_section && index($0, dev " (") > 0 {
      if (match($0, /[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}/)) {
        print substr($0, RSTART, RLENGTH)
        exit
      }
    }
  ')"

  if [[ -z "$udid" ]]; then
    udid="$(xcrun simctl list devices available | awk -v dev="$device_name" '
      index($0, dev " (") > 0 {
        if (match($0, /[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}/)) {
          print substr($0, RSTART, RLENGTH)
          exit
        }
      }
    ')"
  fi

  if [[ -z "$udid" ]]; then
    echo "ERROR: Could not find available Simulator named '$device_name'" >&2
    exit 1
  fi
  echo "$udid"
}

IPHONE_UDID="$(resolve_sim_udid "$IPHONE_NAME")"
IPAD_UDID="$(resolve_sim_udid "$IPAD_NAME")"

echo "==> Kanso Screenshot Pipeline"
echo "    iPhone Simulator: $IPHONE_NAME ($IPHONE_UDID)"
echo "    iPad Simulator:   $IPAD_NAME ($IPAD_UDID)"

if [[ "$SKIP_BUILD" -eq 0 ]]; then
  echo "==> Building $SCHEME for iOS Simulator..."
  if [[ ! -d "$PROJECT_PATH" ]]; then
    echo "ERROR: Xcode project not found at $PROJECT_PATH. Run 'ruby scripts/generate_project.rb' first." >&2
    exit 1
  fi
  xcodebuild build \
    -project "$PROJECT_PATH" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$IPHONE_UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    ONLY_ACTIVE_ARCH=YES \
    | tail -n 20

  APP_PATH="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/SubscriptionTracker.app"
fi

if [[ ! -d "$APP_PATH" ]]; then
  echo "ERROR: Built .app not found at: $APP_PATH" >&2
  exit 1
fi

echo "==> Using app bundle: $APP_PATH"
mkdir -p "$RAW_DIR/iphone" "$RAW_DIR/ipad" "$OUT_DIR"

# Frame mapping: "<filename_key>:<uitest_screen_arg>"
FRAMES=(
  "01_radar:radar"
  "02_scanner:scanner"
  "03_calendar:calendar"
  "04_cancel:cancel"
  "05_insights_payonce:insights"
)

capture_device_frames() {
  local udid="$1"
  local label="$2"
  local subdir="$3"

  echo "==> Booting $label ($udid)..."
  local was_booted=0
  if xcrun simctl list devices booted | grep -q "$udid"; then
    was_booted=1
  else
    xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$udid" -b
  fi

  # Clean deterministic appearance & 9:41 status bar
  xcrun simctl ui "$udid" appearance "$APPEARANCE" >/dev/null 2>&1 || true
  xcrun simctl status_bar "$udid" override \
    --time "9:41" \
    --dataNetwork wifi \
    --wifiMode active \
    --wifiBars 3 \
    --cellularMode active \
    --cellularBars 4 \
    --batteryState charged \
    --batteryLevel 100 >/dev/null 2>&1 || true

  echo "==> Installing $BUNDLE_ID on $label..."
  xcrun simctl install "$udid" "$APP_PATH"

  for entry in "${FRAMES[@]}"; do
    local frame_key="${entry%%:*}"
    local screen_arg="${entry##*:}"
    local out_png="$RAW_DIR/$subdir/${frame_key}.png"

    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    echo "    Capturing [$label] $frame_key (-uitest-screen $screen_arg, lang=$LANG_CODE, locale=$LOCALE_CODE)..."

    xcrun simctl launch "$udid" "$BUNDLE_ID" \
      -AppleLanguages "($LANG_CODE)" \
      -AppleLocale "$LOCALE_CODE" \
      -uitest-skip-onboarding \
      -uitest-demo-data \
      -uitest-pro \
      -uitest-screen "$screen_arg" >/dev/null

    # Wait until SwiftUI dismisses UILaunchScreen (solid blue launch screen is ~85-120 KB;
    # real rendered app UI is 400 KB - 1.4 MB), then allow extra settle time for sheets/charts.
    sleep 2.0
    local attempt=0
    local max_attempts=10
    local fsize=0
    while [[ "$attempt" -lt "$max_attempts" ]]; do
      xcrun simctl io "$udid" screenshot --type=png "$out_png" >/dev/null
      fsize="$(stat -f%z "$out_png" 2>/dev/null || echo 0)"
      if [[ "$fsize" -gt 180000 ]]; then
        break
      fi
      attempt=$((attempt + 1))
      sleep 1.5
    done

    # Allow 0.8s sheet triggers + SwiftUI/Swift Charts transitions to settle cleanly
    sleep 2.0
    xcrun simctl io "$udid" screenshot --type=png "$out_png" >/dev/null
    fsize="$(stat -f%z "$out_png" 2>/dev/null || echo 0)"
    echo "      -> captured ${fsize} bytes (ready after ${attempt} poll(s))"
    if [[ ! -s "$out_png" || "$fsize" -le 180000 ]]; then
      echo "WARNING: Screenshot $out_png is unusually small (${fsize} bytes) — check launch screen dismissal." >&2
    fi
  done

  xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
  xcrun simctl status_bar "$udid" clear >/dev/null 2>&1 || true

  if [[ "$was_booted" -eq 0 ]]; then
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
  fi
}

capture_device_frames "$IPHONE_UDID" "$IPHONE_NAME" "iphone"
capture_device_frames "$IPAD_UDID" "$IPAD_NAME" "ipad"

echo "==> Compositing all 25 App Store Connect screenshots..."
swift "$SCRIPT_DIR/generate_assets.swift" --compose-screenshots "$RAW_DIR" "$OUT_DIR"

echo "==> Verifying output dimensions and opacity (hasAlpha: no)..."
verify_slot() {
  local folder="$1"
  local exp_w="$2"
  local exp_h="$3"
  local count=0
  for entry in "${FRAMES[@]}"; do
    local frame_key="${entry%%:*}"
    local file="$OUT_DIR/$folder/${frame_key}.png"
    if [[ ! -f "$file" ]]; then
      echo "ERROR: Missing output file $file" >&2
      exit 1
    fi
    local info
    info="$(sips -g pixelWidth -g pixelHeight -g hasAlpha "$file")"
    local w h alpha
    w="$(echo "$info" | awk '/pixelWidth:/{print $2}')"
    h="$(echo "$info" | awk '/pixelHeight:/{print $2}')"
    alpha="$(echo "$info" | awk '/hasAlpha:/{print $2}')"
    if [[ "$w" != "$exp_w" || "$h" != "$exp_h" || "$alpha" != "no" ]]; then
      echo "ERROR: Invalid PNG $file (got ${w}x${h} hasAlpha=${alpha}, expected ${exp_w}x${exp_h} hasAlpha=no)" >&2
      exit 1
    fi
    count=$((count + 1))
  done
  echo "    [OK] $folder: $count PNGs verified (${exp_w}x${exp_h}, hasAlpha=no)"
}

verify_slot "iphone-6.9-1320x2868" 1320 2868
verify_slot "iphone-6.9-1290x2796" 1290 2796
verify_slot "iphone-6.5-1284x2778" 1284 2778
verify_slot "iphone-5.5-1242x2208" 1242 2208
verify_slot "ipad-13-2064x2752"   2064 2752

echo "==> All 25 App Store Connect screenshots generated and verified at $OUT_DIR"
