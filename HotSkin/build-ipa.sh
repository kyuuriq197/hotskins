#!/bin/bash
#
# Build Skins.ipa from this checkout.
#
# The archive is unsigned on purpose: it is signed later by Sideloadly / AltStore /
# or Xcode with a provisioning profile owned by the user. The Hotd0g and HDWallet
# sources remain compiled; the script does not add or remove their interfaces.
#
#   ./build-ipa.sh              # Release, unsigned
#   SIGN=1 ./build-ipa.sh       # pass Xcode's automatic signing through instead
#
set -euo pipefail

cd "$(dirname "$0")"

PROJECT="Skins.xcodeproj"
SCHEME="Skins"
CONFIG="${CONFIG:-Release}"
DD="build/DD"
OUT="build/Skins.ipa"
BUNDLE_ID="${BUNDLE_ID:-com.kyuuriq197.hotskins}"

echo "==> validating source set"
for source in \
  Sources/HDWallet.h Sources/HDWallet.m \
  Sources/Hotd0gShim.h Sources/Hotd0gShim.m \
  Sources/BridgingHeader.h Sources/ContentView.swift \
  Sources/SkinRenderer.swift
do
  [[ -f "$source" ]] || { echo "missing required source: $source" >&2; exit 1; }
done

SIGN_FLAGS=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="")
if [[ "${SIGN:-0}" == "1" ]]; then
  SIGN_FLAGS=(CODE_SIGN_STYLE=Automatic -allowProvisioningUpdates)
  if [[ -n "${TEAM_ID:-}" ]]; then
    SIGN_FLAGS+=(DEVELOPMENT_TEAM="$TEAM_ID")
  fi
fi

echo "==> building ${SCHEME} (${CONFIG}) for device"
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DD" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  "${SIGN_FLAGS[@]}" \
  build

APP="${DD}/Build/Products/${CONFIG}-iphoneos/Skins.app"
if [[ ! -d "$APP" ]]; then
  echo "no app at ${APP}" >&2
  exit 1
fi

echo "==> packaging"
STAGE="build/ipa"
rm -rf "$STAGE" "$OUT"
mkdir -p "${STAGE}/Payload"
cp -R "$APP" "${STAGE}/Payload/"

# Debug-only leftovers Xcode 26 puts next to the binary; they are not part of the app
# and confuse every signer.
rm -f "${STAGE}/Payload/Skins.app/__preview.dylib" \
      "${STAGE}/Payload/Skins.app/Skins.debug.dylib"

# Without a signature the IPA is still a valid archive; signers expect this exact shape.
rm -rf "${STAGE}/Payload/Skins.app/_CodeSignature"
rm -f  "${STAGE}/Payload/Skins.app/embedded.mobileprovision"

( cd "$STAGE" && zip -qry "../Skins.ipa" Payload )

echo "==> done"
echo "ipa: $(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
unzip -l "$OUT" | tail -n +4 | head -n 20
