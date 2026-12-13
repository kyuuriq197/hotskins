#!/bin/bash
#
# Build a Release IPA. Unsigned builds are intended for later signing with a
# provisioning profile and identity owned by the user.
#
#   ./build-ipa.sh                         # unsigned Release IPA
#   BUILD_MODE=signed TEAM_ID=ABCDE12345 ./build-ipa.sh
#   BUILD_MODE=signed EXPORT_METHOD=enterprise ./build-ipa.sh
#
set -euo pipefail

cd "$(dirname "$0")"

PROJECT="Skins.xcodeproj"
SCHEME="Skins"
CONFIG="${CONFIG:-Release}"
MODE="${BUILD_MODE:-unsigned}"
BUNDLE_ID="${BUNDLE_ID:-com.kyuuriq197.hotskins}"
EXPORT_METHOD="${EXPORT_METHOD:-development}"
BUILD_DIR="$PWD/build"
DD="${BUILD_DIR}/DD"
OUT="${BUILD_DIR}/Skins-${CONFIG}-${MODE}.ipa"
ARCHIVE="${BUILD_DIR}/Skins.xcarchive"
STAGE=""
OPTIONS_DIR=""
VERIFY_DIR=""

fail() {
  echo "error: $*" >&2
  exit 1
}

for tool in xcodebuild zip unzip plutil ditto /usr/libexec/PlistBuddy; do
  command -v "$tool" >/dev/null 2>&1 || fail "required tool '$tool' is not installed (run this script on macOS with Xcode)."
done
[[ -d "$PROJECT" ]] || fail "Xcode project not found: $PROJECT"
[[ "$CONFIG" == "Release" ]] || fail "this script is for Release builds; set CONFIG=Release."
[[ "$MODE" == "unsigned" || "$MODE" == "signed" ]] || fail "BUILD_MODE must be 'unsigned' or 'signed'."
[[ "$BUNDLE_ID" =~ ^[A-Za-z0-9-]+([.][A-Za-z0-9-]+)+$ ]] || fail "BUNDLE_ID is not a valid reverse-DNS identifier."

if [[ "$MODE" == "signed" ]]; then
  case "$EXPORT_METHOD" in
    app-store-connect|ad-hoc|enterprise|development) ;;
    *) fail "unsupported EXPORT_METHOD '$EXPORT_METHOD'." ;;
  esac
  command -v codesign >/dev/null 2>&1 || fail "codesign is required to verify a signed IPA."
  [[ -n "${TEAM_ID:-}" ]] || fail "signed export requires TEAM_ID; no team is hard-coded in the project."
  if [[ ! "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
    fail "TEAM_ID must be a 10-character Apple Developer Team ID."
  fi
fi

mkdir -p "$BUILD_DIR"
cleanup() {
  [[ -z "$STAGE" ]] || rm -rf "$STAGE"
  [[ -z "$OPTIONS_DIR" ]] || rm -rf "$OPTIONS_DIR"
  [[ -z "$VERIFY_DIR" ]] || rm -rf "$VERIFY_DIR"
}
trap cleanup EXIT
rm -f "$OUT"

if [[ "$MODE" == "unsigned" ]]; then
  echo "==> building unsigned ${CONFIG} app for iOS device"
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIG" \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$DD" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    EXCLUDED_SOURCE_FILE_NAMES="HDWallet.m Hotd0gShim.m" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    build

  APP="${DD}/Build/Products/${CONFIG}-iphoneos/Skins.app"
  [[ -d "$APP" ]] || fail "Xcode did not produce the expected app: $APP"
  [[ ! -e "$APP/_CodeSignature" && ! -e "$APP/embedded.mobileprovision" ]] \
    || fail "unsigned build unexpectedly contains a signature or provisioning profile."
  APP_EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist" 2>/dev/null)" \
    || fail "app Info.plist does not define CFBundleExecutable."
  APP_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist" 2>/dev/null)" \
    || fail "app Info.plist does not define CFBundleIdentifier."
  [[ "$APP_BUNDLE_ID" == "$BUNDLE_ID" ]] || fail "built app has unexpected bundle identifier: $APP_BUNDLE_ID"
  [[ -x "$APP/$APP_EXECUTABLE" ]] || fail "app executable is missing: $APP_EXECUTABLE"
  plutil -lint "$APP/Info.plist" >/dev/null || fail "app Info.plist is invalid."

  STAGE="$(mktemp -d "${TMPDIR:-/tmp}/hotskins-ipa.XXXXXX")"
  mkdir -p "$STAGE/Payload"
  ditto "$APP" "$STAGE/Payload/Skins.app"
  (cd "$STAGE" && zip -qry "$OUT" Payload)
else
  OPTIONS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hotskins-export-options.XXXXXX")"
  OPTIONS="$OPTIONS_DIR/ExportOptions.plist"
  cat > "$OPTIONS" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>destination</key><string>export</string>
  <key>method</key><string>${EXPORT_METHOD}</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>${TEAM_ID}</string>
</dict>
</plist>
EOF

  echo "==> archiving signed ${CONFIG} app for iOS device"
  SIGNING_ARGS=(
    CODE_SIGN_STYLE=Automatic
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID"
    EXCLUDED_SOURCE_FILE_NAMES="HDWallet.m Hotd0gShim.m"
  )
  SIGNING_ARGS+=(DEVELOPMENT_TEAM="$TEAM_ID")
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIG" \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$DD" \
    -archivePath "$ARCHIVE" \
    "${SIGNING_ARGS[@]}" \
    -allowProvisioningUpdates \
    archive

  [[ -d "$ARCHIVE/Products/Applications/Skins.app" ]] \
    || fail "archive does not contain Products/Applications/Skins.app."
  STAGE="$(mktemp -d "${TMPDIR:-/tmp}/hotskins-export.XXXXXX")"
  xcodebuild -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportPath "$STAGE" \
    -exportOptionsPlist "$OPTIONS" \
    -allowProvisioningUpdates
  [[ -f "$STAGE/Skins.ipa" ]] || fail "Xcode did not export an IPA."
  cp "$STAGE/Skins.ipa" "$OUT"
fi

[[ -f "$OUT" ]] || fail "IPA was not created: $OUT"
unzip -tq "$OUT" >/dev/null || fail "IPA is not a valid ZIP archive."
IPA_FILES="$(unzip -Z1 "$OUT")"
grep -Fxq 'Payload/Skins.app/Info.plist' <<<"$IPA_FILES" \
  || fail "IPA is missing Payload/Skins.app/Info.plist."
VERIFY_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hotskins-verify.XXXXXX")"
unzip -q "$OUT" -d "$VERIFY_DIR"
IPA_APP="$VERIFY_DIR/Payload/Skins.app"
plutil -lint "$IPA_APP/Info.plist" >/dev/null || fail "IPA Info.plist is invalid."
APP_EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$IPA_APP/Info.plist" 2>/dev/null)" \
  || fail "IPA Info.plist does not define CFBundleExecutable."
APP_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$IPA_APP/Info.plist" 2>/dev/null)" \
  || fail "IPA Info.plist does not define CFBundleIdentifier."
[[ "$APP_BUNDLE_ID" == "$BUNDLE_ID" ]] || fail "IPA has unexpected bundle identifier: $APP_BUNDLE_ID"
grep -Fxq "Payload/Skins.app/$APP_EXECUTABLE" <<<"$IPA_FILES" \
  || fail "IPA is missing its app executable."

if [[ "$MODE" == "unsigned" ]]; then
  if grep -Eq '(^|/)(_CodeSignature/|embedded\.mobileprovision$)' <<<"$IPA_FILES"; then
    fail "unsigned IPA unexpectedly contains signing data."
  fi
  echo "==> verified unsigned IPA (not signed)"
else
  codesign --verify --deep --strict --verbose=2 "$IPA_APP" \
    || fail "exported IPA failed code signature verification."
  echo "==> verified signed IPA"
fi

echo "ipa: $(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
