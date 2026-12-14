#!/usr/bin/env bash
# Builds a release "Excavating Egypt.app" in build/ and ad-hoc signs it.
# Usage: Scripts/build-app.sh   (runnable from any directory)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"

APP_NAME="Excavating Egypt"
EXEC_NAME="ExcavatingEgypt"
BUNDLE_ID="com.excavatingegypt.game"
VERSION="1.0.0"
BUILD_NUMBER="1"

BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP/Contents"
WORK="$BUILD_DIR/work"

echo "==> Building release binary"
swift build -c release --product "$EXEC_NAME"
BIN_DIR="$(swift build -c release --show-bin-path)"
if [[ ! -x "$BIN_DIR/$EXEC_NAME" ]]; then
    echo "error: $BIN_DIR/$EXEC_NAME not found" >&2
    exit 1
fi

echo "==> Assembling $APP_NAME.app"
rm -rf "$APP" "$WORK"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources" "$WORK"
cp "$BIN_DIR/$EXEC_NAME" "$CONTENTS/MacOS/$EXEC_NAME"

# SwiftPM resource bundles, if any target declares resources.
shopt -s nullglob
for bundle in "$BIN_DIR"/*.bundle; do
    cp -R "$bundle" "$CONTENTS/Resources/"
done
shopt -u nullglob

echo "==> Drawing app icon"
ICONSET="$WORK/AppIcon.iconset"
swift "$SCRIPT_DIR/make-icon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/AppIcon.icns"

echo "==> Writing Info.plist"
cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>$EXEC_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUMBER</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.simulation-games</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>GCSupportsControllerUserInteraction</key>
    <true/>
    <key>GCSupportedGameControllers</key>
    <array>
        <dict>
            <key>ProfileName</key>
            <string>ExtendedGamepad</string>
        </dict>
        <dict>
            <key>ProfileName</key>
            <string>MicroGamepad</string>
        </dict>
    </array>
    <key>NSHumanReadableCopyright</key>
    <string>Excavating Egypt. History drawn from published sources; see docs/sources.</string>
</dict>
</plist>
PLIST
plutil -lint "$CONTENTS/Info.plist" >/dev/null
printf 'APPL????' > "$CONTENTS/PkgInfo"

echo "==> Signing (ad hoc)"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

rm -rf "$WORK"
echo "Built: $APP"
