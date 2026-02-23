#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="MacSTT"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
DMG_PATH="$DIST_DIR/${APP_NAME}.dmg"
STAGING_DIR="$ROOT_DIR/.build/dmg-staging"
VOLUME_NAME="MacSTT Installer"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
CODESIGN_KEYCHAIN="${CODESIGN_KEYCHAIN:-}"

if ! command -v hdiutil >/dev/null 2>&1; then
    echo "hdiutil is required to build a DMG." >&2
    exit 1
fi

"$ROOT_DIR/scripts/package_app.sh" >/dev/null

rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"

cp -R "$APP_BUNDLE" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
    -volname "$VOLUME_NAME" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null

if [[ -n "$SIGN_IDENTITY" && "$SIGN_IDENTITY" != "-" ]]; then
    dmg_sign_args=(--force --sign "$SIGN_IDENTITY" --timestamp)
    if [[ -n "$CODESIGN_KEYCHAIN" ]]; then
        dmg_sign_args+=(--keychain "$CODESIGN_KEYCHAIN")
    fi

    codesign "${dmg_sign_args[@]}" "$DMG_PATH" >/dev/null
    codesign --verify --verbose=2 "$DMG_PATH" >/dev/null
    echo "DMG signing mode: Developer ID"
    echo "DMG signing identity: $SIGN_IDENTITY"
else
    echo "DMG signing mode: unsigned"
fi

echo "DMG package: $DMG_PATH"
