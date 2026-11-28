#!/bin/bash
# Builds Sola Slideshow and installs it on your iPhone.
#
#   ./build.sh                  build for the iPhone and install it,
#                               plus the Mac app into ~/Applications
#   ./build.sh --no-mac         only the iPhone app, skip the Mac app
#   ./build.sh --no-install     build for the iPhone, don't install
#   ./build.sh --install-only   don't build, install the last build
#   ./build.sh --sim            build for the simulator without signing (quick compile check)
#   ./build.sh --test           run the unit tests in the simulator
#   ./build.sh --mac-check      compile the Mac app without signing or installing it
#   ./build.sh --icloud         build with iCloud sync (needs a paid developer team)
#   ./build.sh --testflight     archive with iCloud and upload to App Store Connect for
#                               TestFlight: the iPhone/iPad app, plus the Mac app unless
#                               --no-mac (needs a paid team and its account in Xcode)
#
# Environment:
#   DEVICE_ID     iPhone to install on (default: the one paired physical iPhone;
#                 "xcrun devicectl list devices" shows the IDs)
#   TEAM_ID       Apple team for signing (default: SOLA_TEAM from Config/Config.xcconfig,
#                 overridable in ../sola-local.xcconfig)
#   BUILD_DIR     builds and logs (default: /tmp/sola-build, shared with ../build-sola-apps.sh)
#   BUILD_NUMBER  build number for --testflight (default: date and time, YYYYMMDDHHMM,
#                 so every upload gets a new, higher one)
#
# For your own copy, set SOLA_TEAM and BUNDLE_ID_PREFIX in ../sola-local.xcconfig
# (see Config/Config.xcconfig). The free Personal Team can sign
# the app as long as you leave out --icloud and --testflight.

APP_KEY=slideshow
NAME="Sola Slideshow"
SCHEME=SolaSlideshow
APPFILE="Sola Slideshow.app"

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE" || exit 1
PROJECT="$SCHEME.xcodeproj"
OUT="${BUILD_DIR:-/tmp/sola-build}"   # keep out of ~/Documents, iCloud file attributes break code signing
DEVICE_APP="$OUT/$APP_KEY-device/Build/Products/Release-iphoneos/$APPFILE"
MAC_APP="$OUT/$APP_KEY-mac/Build/Products/Release-maccatalyst/$APPFILE"
MAC=1   # also build the Mac (Catalyst) app

MODE=device
INSTALL=1
SETTINGS=()   # build settings passed to xcodebuild
[ -n "$TEAM_ID" ] && SETTINGS+=("SOLA_TEAM=$TEAM_ID")
for arg in "$@"; do
  case "$arg" in
    --no-install)   INSTALL=0 ;;
    --install-only) MODE=install ;;
    --sim)          MODE=sim ;;
    --test)         MODE=test ;;
    --mac-check)    MODE=maccheck ;;
    --icloud)       SETTINGS+=("SOLA_ICLOUD=YES") ;;
    --testflight)   MODE=testflight ;;
    --no-mac)       MAC=0 ;;
    -h|--help)      sed -n '2,/^$/p' "$HERE/$(basename "$0")" | sed -e '$d' -e 's/^# \{0,1\}//'; exit 0 ;;
    *)              echo "Unknown argument: $arg (see --help)"; exit 2 ;;
  esac
done

if [ "$MODE" = install ] && [ "$INSTALL" = 0 ]; then
  echo "--install-only and --no-install exclude each other."
  exit 2
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild not found. Install Xcode and open it once."
  exit 1
fi
mkdir -p "$OUT"

FAILED=0
SUMMARY=""

# step "label" logfile command...
step() {
  local label="$1" log="$2"; shift 2
  printf '%-34s' "$label …"
  if "$@" >"$log" 2>&1; then
    echo "✓"
    SUMMARY="$SUMMARY
  ✓ $label"
    return 0
  else
    echo "✗"
    grep -E 'error:' "$log" | sort -u | head -5 | sed 's/^/    /'
    if grep -q "maximum App ID limit" "$log"; then
      echo "    The free Personal Team may register only 10 new App IDs per 7 days. Wait, or sign"
      echo "    with a paid team: TEAM_ID=<team> ./build.sh, or SOLA_TEAM in ../sola-local.xcconfig."
    fi
    echo "    Log: $log"
    SUMMARY="$SUMMARY
  ✗ $label"
    FAILED=1
    return 1
  fi
}

# Sets DEVICE_ID to the only paired physical iPhone unless it is already set.
find_device() {
  [ -n "$DEVICE_ID" ] && return 0
  local json
  json="$(mktemp)"
  xcrun devicectl list devices --quiet --json-output "$json" >/dev/null 2>&1
  DEVICE_ID="$(/usr/bin/python3 -I - "$json" <<'PY'
import json, sys
try:
    devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    devices = []
phones = [d for d in devices
          if d["hardwareProperties"].get("reality") == "physical"
          and d["hardwareProperties"].get("platform") == "iOS"
          and d["connectionProperties"].get("pairingState") == "paired"]
if len(phones) == 1:
    print(phones[0]["hardwareProperties"]["udid"])
PY
)"
  rm -f "$json"
  if [ -z "$DEVICE_ID" ]; then
    echo "Found no paired iPhone, or more than one. Pick one with DEVICE_ID=<id> ./build.sh"
    xcrun devicectl list devices
    return 1
  fi
}

# Sets SIM_ID to an iPhone simulator of the newest installed iOS.
find_simulator() {
  SIM_ID="$(xcrun simctl list devices available --json 2>/dev/null | /usr/bin/python3 -I -c '
import json, re, sys
try:
    runtimes = json.load(sys.stdin)["devices"]
except Exception:
    runtimes = {}
def version(runtime):
    return [int(n) for n in re.findall(r"\d+", runtime.rsplit("iOS", 1)[-1])]
for runtime in sorted((r for r in runtimes if "SimRuntime.iOS" in r), key=version, reverse=True):
    phones = [d["udid"] for d in runtimes[runtime] if d["name"].startswith("iPhone")]
    if phones:
        print(phones[0])
        break
')"
  if [ -z "$SIM_ID" ]; then
    echo "Found no iPhone simulator. Install one in Xcode › Settings › Components."
    return 1
  fi
}

install_device() {
  if [ ! -d "$DEVICE_APP" ]; then
    echo "$NAME: no iPhone build in $OUT, build first."
    SUMMARY="$SUMMARY
  ✗ $NAME on the iPhone (no build)"
    FAILED=1
    return 1
  fi
  find_device || { FAILED=1; return 1; }
  step "$NAME on the iPhone" "$OUT/$APP_KEY-install.log" \
    xcrun devicectl device install app --device "$DEVICE_ID" "$DEVICE_APP"
}

install_mac() {
  if [ ! -d "$MAC_APP" ]; then
    echo "$NAME: no Mac build in $OUT, build first."
    SUMMARY="$SUMMARY
  ✗ $NAME in ~/Applications (no build)"
    FAILED=1
    return 1
  fi
  mkdir -p "$HOME/Applications"
  step "$NAME in ~/Applications" "$OUT/$APP_KEY-mac-install.log" \
    ditto "$MAC_APP" "$HOME/Applications/$APPFILE"
}

# testflight_upload "label" key destination: archives for the destination and uploads the
# archive to App Store Connect. Signing is automatic; Xcode creates the distribution
# certificate and profile if the team doesn't have them yet.
testflight_upload() {
  local label="$1" key="$2" destination="$3"
  local archive="$OUT/$APP_KEY-$key.xcarchive"
  rm -rf "$archive" "$OUT/$APP_KEY-$key-export"
  step "$NAME ($label, archive)" "$OUT/$APP_KEY-$key-archive.log" \
    xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
      -destination "$destination" -archivePath "$archive" -allowProvisioningUpdates \
      "${SETTINGS[@]}" SOLA_ICLOUD=YES CURRENT_PROJECT_VERSION="$BUILD_NUMBER" archive || return 1
  step "$NAME ($label) to App Store Connect" "$OUT/$APP_KEY-$key-upload.log" \
    xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$EXPORT_OPTIONS" \
      -exportPath "$OUT/$APP_KEY-$key-export" -allowProvisioningUpdates
}

START=$(date +%s)
case "$MODE" in
  testflight)
    BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"
    EXPORT_OPTIONS="$OUT/$APP_KEY-export-options.plist"
    cat > "$EXPORT_OPTIONS" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>upload</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
	<key>uploadSymbols</key>
	<true/>
</dict>
</plist>
PLIST
    echo "Build $BUILD_NUMBER"
    testflight_upload "iPhone, iPad" ios 'generic/platform=iOS'
    [ "$MAC" = 1 ] && testflight_upload "Mac" mac 'generic/platform=macOS,variant=Mac Catalyst'
    ;;
  install)
    install_device
    [ "$MAC" = 1 ] && install_mac
    ;;
  sim)
    step "$NAME (simulator)" "$OUT/$APP_KEY-sim.log" \
      xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
        -destination 'generic/platform=iOS Simulator' -derivedDataPath "$OUT/$APP_KEY-sim" \
        CODE_SIGNING_ALLOWED=NO "${SETTINGS[@]}" build
    ;;
  test)
    if find_simulator; then
      if step "$NAME (tests)" "$OUT/$APP_KEY-test.log" \
          xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
            -destination "id=$SIM_ID" -derivedDataPath "$OUT/$APP_KEY-test" \
            "${SETTINGS[@]}" test; then
        # How many tests ran, so a green run can't mean "found none". xcodebuild reports
        # each test on a line of its own ("Test case '…' passed on '…'").
        PASSED=$(grep -cE "^Test case '.*' passed" "$OUT/$APP_KEY-test.log")
        if [ "$PASSED" -gt 0 ]; then
          echo "    $PASSED tests passed"
        elif ! grep -E 'Test run with [0-9]+ tests?' "$OUT/$APP_KEY-test.log" | tail -1 | sed 's/^[^T]*/    /' | grep .; then
          echo "    No test results in the log: $OUT/$APP_KEY-test.log"
          grep -iE "test (run|suite|case|session)|Executed [0-9]+ test|Testing (started|failed)|TEST (SUCCEEDED|FAILED)" "$OUT/$APP_KEY-test.log" | tail -20 | sed 's/^/      /'
          FAILED=1
        fi
      else
        grep -E '✘|recorded an issue|Expectation failed' "$OUT/$APP_KEY-test.log" | sort -u | head -40 | sed 's/^/    /'
      fi
    else
      FAILED=1
    fi
    ;;
  maccheck)
    step "$NAME (Mac, compile only)" "$OUT/$APP_KEY-mac-check.log" \
      xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
        -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$OUT/$APP_KEY-mac-check" \
        CODE_SIGNING_ALLOWED=NO "${SETTINGS[@]}" build
    ;;
  device)
    if step "$NAME (iPhone)" "$OUT/$APP_KEY-device.log" \
        xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
          -destination 'generic/platform=iOS' -derivedDataPath "$OUT/$APP_KEY-device" \
          -allowProvisioningUpdates "${SETTINGS[@]}" build; then
      [ "$INSTALL" = 1 ] && install_device
    fi
    if [ "$MAC" = 1 ] && step "$NAME (Mac)" "$OUT/$APP_KEY-mac.log" \
        xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
          -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$OUT/$APP_KEY-mac" \
          -allowProvisioningUpdates "${SETTINGS[@]}" build; then
      [ "$INSTALL" = 1 ] && install_mac
    fi
    ;;
esac

echo
echo "Done in $(( $(date +%s) - START )) s:$SUMMARY"
exit $FAILED
