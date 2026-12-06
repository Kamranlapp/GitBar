#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/GitBar.app"
BUILD_DIR="${GITBAR_BUILD_DIR:-/private/tmp/gitbar-build-$UID}"
EXEC="$BUILD_DIR/release/GitBar"
VERSION="${GITBAR_VERSION:-1.3}"
APP_SIGN_ID="${GITBAR_APP_SIGN_ID:-Developer ID Application: Kamran Akh (YLAH9S8V4W)}"

cd "$ROOT"
rm -rf "$BUILD_DIR"
swift build -c release --scratch-path "$BUILD_DIR"
xcodebuild -quiet -project control/GitBarControls.xcodeproj -scheme GitBarControls -configuration Release -derivedDataPath "$BUILD_DIR/control" build CODE_SIGNING_ALLOWED=NO MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$VERSION"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
mkdir -p "$APP/Contents/PlugIns"
mkdir -p "$APP/Contents/Frameworks"
ditto "$BUILD_DIR/control/Build/Products/Release/GitBarControls.appex" "$APP/Contents/PlugIns/GitBarControls.appex"
ditto "$BUILD_DIR/out/Products/Release/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
cp "$EXEC" "$APP/Contents/MacOS/GitBar"
install_name_tool -add_rpath '@loader_path/../Frameworks' "$APP/Contents/MacOS/GitBar" 2>/dev/null || true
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
  <key>SUFeedURL</key>
  <string>https://raw.githubusercontent.com/Kamranlapp/GitBar/main/appcast.xml</string>
  <key>SUPublicEDKey</key>
  <string>MDVS7BxbfOeQcjZlMox2LTWDxcbKgzDNJ+q9v2huJvw=</string>
  <key>SUEnableAutomaticChecks</key>
  <true/>
  <key>SUAutomaticallyUpdate</key>
  <true/>
</dict>
</plist>
PLIST

codesign --force --sign "$APP_SIGN_ID" --entitlements "$ROOT/control/GitBarControls.entitlements" --options runtime --timestamp "$APP/Contents/PlugIns/GitBarControls.appex"
codesign --force --deep --sign "$APP_SIGN_ID" --options runtime --timestamp "$APP/Contents/Frameworks/Sparkle.framework"
codesign --force --sign "$APP_SIGN_ID" --options runtime --timestamp --identifier local.gitbar "$APP"

echo "Built $APP"
