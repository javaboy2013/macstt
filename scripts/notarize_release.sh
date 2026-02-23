#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="MacSTT"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
DMG_PATH="$DIST_DIR/${APP_NAME}.dmg"
ZIP_PATH="$DIST_DIR/${APP_NAME}.zip"
NOTARY_RESULT_PATH="$DIST_DIR/notary-result.json"

SIGN_IDENTITY="${SIGN_IDENTITY:-}"
CODESIGN_KEYCHAIN="${CODESIGN_KEYCHAIN:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-${1:-}}"

if [[ -z "$SIGN_IDENTITY" || "$SIGN_IDENTITY" == "-" ]]; then
    echo "SIGN_IDENTITY is required and must be a Developer ID Application certificate." >&2
    echo "Example: SIGN_IDENTITY='Developer ID Application: Your Name (TEAMID)'" >&2
    exit 1
fi

if [[ -z "$NOTARY_PROFILE" ]]; then
    echo "NOTARY_PROFILE is required (or pass it as first argument)." >&2
    echo "Example: NOTARY_PROFILE='AC_PASSWORD'" >&2
    exit 1
fi

if ! command -v xcrun >/dev/null 2>&1; then
    echo "xcrun is required for notarization." >&2
    exit 1
fi

if ! security find-identity -v -p codesigning | grep -Fq "$SIGN_IDENTITY"; then
    echo "Developer ID signing identity not found in keychain:" >&2
    echo "  $SIGN_IDENTITY" >&2
    echo "Available code signing identities:" >&2
    security find-identity -v -p codesigning || true
    exit 1
fi

ENABLE_HARDENED_RUNTIME=1 \
SIGN_IDENTITY="$SIGN_IDENTITY" \
CODESIGN_KEYCHAIN="$CODESIGN_KEYCHAIN" \
"$ROOT_DIR/scripts/package_dmg.sh"

echo "Submitting DMG for notarization..."
if ! xcrun notarytool submit \
    "$DMG_PATH" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait \
    --output-format json >"$NOTARY_RESULT_PATH"; then
    echo "Notarization submission failed." >&2
    cat "$NOTARY_RESULT_PATH" >&2 || true
    exit 1
fi

if ! grep -q '"status"[[:space:]]*:[[:space:]]*"Accepted"' "$NOTARY_RESULT_PATH"; then
    echo "Notarization was not accepted." >&2
    cat "$NOTARY_RESULT_PATH" >&2
    exit 1
fi

echo "Stapling notarization ticket..."
xcrun stapler staple "$APP_BUNDLE"
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$APP_BUNDLE" >/dev/null
xcrun stapler validate "$DMG_PATH" >/dev/null

# Regenerate ZIP from stapled app so ZIP delivery also includes a stapled app.
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "Notarization status: Accepted"
echo "Notary result: $NOTARY_RESULT_PATH"
echo "App bundle: $APP_BUNDLE"
echo "Zip package: $ZIP_PATH"
echo "DMG package: $DMG_PATH"
