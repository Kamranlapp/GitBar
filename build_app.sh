#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/GitBar.app"
BUILD_DIR="${GITBAR_BUILD_DIR:-/private/tmp/gitbar-build-$UID}"
EXEC="$BUILD_DIR/release/GitBar"
VERSION="${GITBAR_VERSION:-1.0.5}"
APP_SIGN_ID="${GITBAR_APP_SIGN_ID:-Developer ID Application: Kamran Akh (YLAH9S8V4W)}"

cd "$ROOT"
rm -rf "$BUILD_DIR"
swift build -c release --scratch-path "$BUILD_DIR"
xcodebuild -quiet -project control/GitBarControls.xcodeproj -scheme GitBarControls -configuration Release -derivedDataPath "$BUILD_DIR/control" build CODE_SIGNING_ALLOWED=NO

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
mkdir -p "$APP/Contents/PlugIns"
ditto "$BUILD_DIR/control/Build/Products/Release/GitBarControls.appex" "$APP/Contents/PlugIns/GitBarControls.appex"
cp "$EXEC" "$APP/Contents/MacOS/GitBar"
cp "$ROOT/GitBar.png" "$APP/Contents/Resources/GitBar.png"
cp "$ROOT/GitBar.icns" "$APP/Contents/Resources/GitBar.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>GitBar</string>
  <key>CFBundleIconFile</key>
  <string>GitBar</string>
  <key>CFBundleIdentifier</key>
  <string>local.gitbar</string>
  <key>CFBundleName</key>
  <string>GitBar</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>$VERSION</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

codesign --force --sign "$APP_SIGN_ID" --entitlements "$ROOT/control/GitBarControls.entitlements" --options runtime --timestamp "$APP/Contents/PlugIns/GitBarControls.appex"
codesign --force --sign "$APP_SIGN_ID" --options runtime --timestamp --identifier local.gitbar "$APP"

echo "Built $APP"
