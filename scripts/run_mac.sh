#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SCRATCH_DIR="/tmp/speaking-mac-build"
APP_BUNDLE="/tmp/Speaking.app"
DATA_DIR="$ROOT_DIR/.speaking-data"

# Prefer MacOSX26.5 SDK when building via CommandLineTools without Xcode (avoids missing SwiftUIMacros plugin in CLT 27.x)
if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ] && [ ! -d "/Applications/Xcode.app" ]; then
  export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi

export CLANG_MODULE_CACHE_PATH="/tmp/clang-module-cache-mac"
export SWIFT_MODULE_CACHE_PATH="/tmp/swift-module-cache-mac"

echo "Building SpeakingApp for macOS..."
cd "$ROOT_DIR/ios"
swift build --disable-sandbox --scratch-path "$SCRATCH_DIR" --product SpeakingApp

BIN_PATH="$(find "$SCRATCH_DIR" -type f -name SpeakingApp -perm +111 | head -n 1)"
BUNDLE_PATH="$(find "$SCRATCH_DIR" -type d -name Speaking_SpeakingCore.bundle | head -n 1)"

if [ -z "$BIN_PATH" ] || [ -z "$BUNDLE_PATH" ]; then
  echo "ERROR: Could not locate built SpeakingApp binary or Speaking_SpeakingCore.bundle" >&2
  exit 1
fi

echo "Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/SpeakingApp"
cp -R "$BUNDLE_PATH" "$APP_BUNDLE/Contents/Resources/"

# Build macOS AppIcon.icns from Assets.xcassets PNGs if available
ICONSET_SRC="$ROOT_DIR/ios/Speaking/Resources/Assets.xcassets/AppIcon.appiconset"
if [ -f "$ICONSET_SRC/AppIcon-1024.png" ] && command -v iconutil >/dev/null 2>&1; then
  TMP_ICONSET="/tmp/SpeakingIcon.iconset"
  rm -rf "$TMP_ICONSET"
  mkdir -p "$TMP_ICONSET"
  cp "$ICONSET_SRC/AppIcon-16.png"   "$TMP_ICONSET/icon_16x16.png"
  cp "$ICONSET_SRC/AppIcon-32.png"   "$TMP_ICONSET/icon_16x16@2x.png"
  cp "$ICONSET_SRC/AppIcon-32.png"   "$TMP_ICONSET/icon_32x32.png"
  cp "$ICONSET_SRC/AppIcon-64.png"   "$TMP_ICONSET/icon_32x32@2x.png"
  cp "$ICONSET_SRC/AppIcon-128.png"  "$TMP_ICONSET/icon_128x128.png"
  cp "$ICONSET_SRC/AppIcon-256.png"  "$TMP_ICONSET/icon_128x128@2x.png"
  cp "$ICONSET_SRC/AppIcon-256.png"  "$TMP_ICONSET/icon_256x256.png"
  cp "$ICONSET_SRC/AppIcon-512.png"  "$TMP_ICONSET/icon_256x256@2x.png"
  cp "$ICONSET_SRC/AppIcon-512.png"  "$TMP_ICONSET/icon_512x512.png"
  cp "$ICONSET_SRC/AppIcon-1024.png" "$TMP_ICONSET/icon_512x512@2x.png"
  iconutil -c icns "$TMP_ICONSET" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns" || true
  rm -rf "$TMP_ICONSET"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>Speaking</string>
  <key>CFBundleExecutable</key>
  <string>SpeakingApp</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.speaking.app.mac</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Speaking</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

mkdir -p "$DATA_DIR"
plutil -insert SpeakingDataDirectory -string "$DATA_DIR" "$APP_BUNDLE/Contents/Info.plist"

echo "Data directory: $DATA_DIR"
echo "Signing $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Launching $APP_BUNDLE..."
open "$APP_BUNDLE"
