#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="MacSTT"
PRODUCT_NAME="MacSTTApp"
DIST_DIR="$ROOT_DIR/dist"
WORK_DIR="$ROOT_DIR/.build/package"
ICONSET_DIR="$WORK_DIR/AppIcon.iconset"
BASE_ICON="$WORK_DIR/icon_1024.png"
ICNS_PATH="$WORK_DIR/AppIcon.icns"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"

mkdir -p "$DIST_DIR" "$WORK_DIR"

swift "$ROOT_DIR/scripts/generate_app_icon.swift" "$BASE_ICON"

rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

make_icon() {
    local size="$1"
    local name="$2"
    sips -z "$size" "$size" "$BASE_ICON" --out "$ICONSET_DIR/$name" >/dev/null
}

make_icon 16   "icon_16x16.png"
make_icon 32   "icon_16x16@2x.png"
make_icon 32   "icon_32x32.png"
make_icon 64   "icon_32x32@2x.png"
make_icon 128  "icon_128x128.png"
make_icon 256  "icon_128x128@2x.png"
make_icon 256  "icon_256x256.png"
make_icon 512  "icon_256x256@2x.png"
make_icon 512  "icon_512x512.png"
make_icon 1024 "icon_512x512@2x.png"

iconutil -c icns "$ICONSET_DIR" -o "$ICNS_PATH"

swift build -c release --product "$PRODUCT_NAME" >/dev/null
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_SOURCE="$BIN_DIR/$PRODUCT_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_SOURCE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ICNS_PATH" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

cat >"$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDisplayName</key>
    <string>MacSTT</string>
    <key>CFBundleExecutable</key>
    <string>MacSTT</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.macstt.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>MacSTT</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSSpeechRecognitionUsageDescription</key>
    <string>MacSTT needs speech recognition to transcribe your voice.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>MacSTT needs microphone access to capture your speech.</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP_BUNDLE" >/dev/null
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$DIST_DIR/${APP_NAME}.zip"

echo "App bundle: $APP_BUNDLE"
echo "Zip package: $DIST_DIR/${APP_NAME}.zip"
