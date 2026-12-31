#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DATA_DIR="$ROOT_DIR/.speaking-data"
SCRATCH_DIR="/tmp/speaking-mac-build"
DEBUG_ROOT="/tmp/speaking-debug"
DEBUG_APP_BUNDLE="$DEBUG_ROOT/Speaking Debug.app"
INSTALL_DIR="/Applications"
LEGACY_TMP_BUNDLE="/tmp/Speaking.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

MODE=""
SHOULD_OPEN=0
BUILD_CONFIG=""
CLEAN_DEBUG_ONLY=0

usage() {
  cat <<'EOF'
Speaking macOS Build & Install Script

Usage:
  ./scripts/build_mac_app.sh --debug [--open]
  ./scripts/build_mac_app.sh --install [--open]

Modes:
  --debug        Build fast debug app into /tmp/speaking-debug/Speaking Debug.app
                 (unindexed by Spotlight, separate bundle ID). Does NOT overwrite
                 /Applications/Speaking.app.
  --install      Build release app and install to the single canonical location
                 (/Applications/Speaking.app), cleaning up any temp/duplicate bundles
                 so macOS only ever detects ONE Speaking.app.

Options:
  --open         Launch the app after building.
                 (--debug launches the binary directly without registering in LaunchServices;
                  --install opens /Applications/Speaking.app normally.)
  --release      Force Swift release build configuration.
  --no-release   Force Swift debug build configuration (faster install test).
  --clean-debug  Remove temporary debug bundles and exit.
  -h, --help     Show this help message.

Examples:
  ./scripts/build_mac_app.sh --debug --open
  ./scripts/build_mac_app.sh --install --open
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --debug)
      if [ "$MODE" = "install" ]; then
        echo "ERROR: Cannot combine --debug and --install." >&2
        exit 1
      fi
      MODE="debug"
      ;;
    --install)
      if [ "$MODE" = "debug" ]; then
        echo "ERROR: Cannot combine --debug and --install." >&2
        exit 1
      fi
      MODE="install"
      ;;
    --open)
      SHOULD_OPEN=1
      ;;
    --release)
      BUILD_CONFIG="release"
      ;;
    --no-release)
      BUILD_CONFIG="debug"
      ;;
    --clean-debug)
      CLEAN_DEBUG_ONLY=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: Unknown option: $1" >&2
      echo "Run '$0 --help' for usage." >&2
      exit 1
      ;;
  esac
  shift
done

unregister_bundle() {
  local target="$1"
  if [ -x "$LSREGISTER" ] && [ -e "$target" ]; then
    "$LSREGISTER" -u "$target" >/dev/null 2>&1 || true
  fi
}

cleanup_duplicate_bundles() {
  local keep_path="${1:-}"
  local candidates=(
    "$LEGACY_TMP_BUNDLE"
    "$DEBUG_APP_BUNDLE"
    "$HOME/Applications/Speaking.app"
  )

  for candidate in "${candidates[@]}"; do
    if [ -n "$keep_path" ] && [ "$candidate" = "$keep_path" ]; then
      continue
    fi
    if [ -e "$candidate" ]; then
      echo "Removing duplicate bundle: $candidate"
      unregister_bundle "$candidate"
      rm -rf "$candidate"
    fi
  done

  if [ -z "$keep_path" ] || [ "$keep_path" != "$DEBUG_APP_BUNDLE" ]; then
    rm -rf "$DEBUG_ROOT"
  fi
}

if [ "$CLEAN_DEBUG_ONLY" -eq 1 ]; then
  cleanup_duplicate_bundles "$INSTALL_DIR/Speaking.app"
  echo "Cleaned temporary debug bundles."
  exit 0
fi

# Default mode: --debug (safe: never overwrites /Applications/Speaking.app accidentally)
if [ -z "$MODE" ]; then
  MODE="debug"
fi

# Default build config: debug for --debug, release for --install
if [ -z "$BUILD_CONFIG" ]; then
  if [ "$MODE" = "install" ]; then
    BUILD_CONFIG="release"
  else
    BUILD_CONFIG="debug"
  fi
fi

# Prefer MacOSX26.5 SDK when building via CommandLineTools without Xcode (avoids missing SwiftUIMacros plugin in CLT 27.x)
if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ] && [ ! -d "/Applications/Xcode.app" ]; then
  export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi

export CLANG_MODULE_CACHE_PATH="/tmp/clang-module-cache-mac"
export SWIFT_MODULE_CACHE_PATH="/tmp/swift-module-cache-mac"

echo "Building SpeakingApp ($MODE · $BUILD_CONFIG)..."
cd "$ROOT_DIR/ios"
swift build --disable-sandbox -c "$BUILD_CONFIG" --scratch-path "$SCRATCH_DIR" --product SpeakingApp

BUILD_BIN_DIR="$(swift build --disable-sandbox -c "$BUILD_CONFIG" --scratch-path "$SCRATCH_DIR" --product SpeakingApp --show-bin-path)"
BIN_PATH="$BUILD_BIN_DIR/SpeakingApp"
BUNDLE_PATH="$BUILD_BIN_DIR/Speaking_SpeakingCore.bundle"

if [ ! -x "$BIN_PATH" ] || [ ! -d "$BUNDLE_PATH" ]; then
  echo "ERROR: Could not locate SpeakingApp binary or Speaking_SpeakingCore.bundle in $BUILD_BIN_DIR" >&2
  exit 1
fi

package_bundle() {
  local target_bundle="$1"
  local display_name="$2"
  local bundle_id="$3"

  rm -rf "$target_bundle"
  mkdir -p "$target_bundle/Contents/MacOS" "$target_bundle/Contents/Resources"
  cp "$BIN_PATH" "$target_bundle/Contents/MacOS/SpeakingApp"
  cp -R "$BUNDLE_PATH" "$target_bundle/Contents/Resources/"

  # Build macOS AppIcon.icns from Assets.xcassets PNGs if available
  local iconset_src="$ROOT_DIR/ios/Speaking/Resources/Assets.xcassets/AppIcon.appiconset"
  if [ -f "$iconset_src/AppIcon-1024.png" ]; then
    local icns_out="$target_bundle/Contents/Resources/AppIcon.icns"
    if command -v iconutil >/dev/null 2>&1; then
      local tmp_iconset="/tmp/SpeakingIcon-$$.iconset"
      rm -rf "$tmp_iconset"
      mkdir -p "$tmp_iconset"
      cp "$iconset_src/AppIcon-16.png"   "$tmp_iconset/icon_16x16.png"
      cp "$iconset_src/AppIcon-32.png"   "$tmp_iconset/icon_16x16@2x.png"
      cp "$iconset_src/AppIcon-32.png"   "$tmp_iconset/icon_32x32.png"
      cp "$iconset_src/AppIcon-64.png"   "$tmp_iconset/icon_32x32@2x.png"
      cp "$iconset_src/AppIcon-128.png"  "$tmp_iconset/icon_128x128.png"
      cp "$iconset_src/AppIcon-256.png"  "$tmp_iconset/icon_128x128@2x.png"
      cp "$iconset_src/AppIcon-256.png"  "$tmp_iconset/icon_256x256.png"
      cp "$iconset_src/AppIcon-512.png"  "$tmp_iconset/icon_256x256@2x.png"
      cp "$iconset_src/AppIcon-512.png"  "$tmp_iconset/icon_512x512.png"
      cp "$iconset_src/AppIcon-1024.png" "$tmp_iconset/icon_512x512@2x.png"
      iconutil -c icns "$tmp_iconset" -o "$icns_out" >/dev/null 2>&1 || true
      rm -rf "$tmp_iconset"
    fi
    if [ ! -f "$icns_out" ] && command -v sips >/dev/null 2>&1; then
      sips -s format icns "$iconset_src/AppIcon-1024.png" --out "$icns_out" >/dev/null 2>&1 || true
    fi
  fi

  cat > "$target_bundle/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>${display_name}</string>
  <key>CFBundleExecutable</key>
  <string>SpeakingApp</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>${bundle_id}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${display_name}</string>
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
  plutil -insert SpeakingDataDirectory -string "$DATA_DIR" "$target_bundle/Contents/Info.plist"

  codesign --force --deep --sign - "$target_bundle" >/dev/null 2>&1 || codesign --force --deep --sign - "$target_bundle"
}

if [ "$MODE" = "debug" ]; then
  # Clean legacy /tmp/Speaking.app if present so it never duplicates /Applications/Speaking.app
  if [ -e "$LEGACY_TMP_BUNDLE" ]; then
    unregister_bundle "$LEGACY_TMP_BUNDLE"
    rm -rf "$LEGACY_TMP_BUNDLE"
  fi

  # Stop any previously running debug instance (leaves installed /Applications/Speaking.app untouched)
  pkill -f "$DEBUG_APP_BUNDLE/Contents/MacOS/SpeakingApp" >/dev/null 2>&1 || true

  mkdir -p "$DEBUG_ROOT"
  touch "$DEBUG_ROOT/.metadata_never_index"

  echo "Packaging debug bundle (isolated from /Applications/Speaking.app)..."
  package_bundle "$DEBUG_APP_BUNDLE" "Speaking (Debug)" "com.speaking.app.mac.debug"
  echo "Debug bundle ready: $DEBUG_APP_BUNDLE"
  echo "Data directory:     $DATA_DIR"

  if [ "$SHOULD_OPEN" -eq 1 ]; then
    echo "Launching debug binary directly (skips LaunchServices registration)..."
    nohup "$DEBUG_APP_BUNDLE/Contents/MacOS/SpeakingApp" >/dev/null 2>&1 &
    disown || true
  fi
else
  FINAL_BUNDLE="$INSTALL_DIR/Speaking.app"
  STAGE_DIR="/tmp/speaking-install-stage-$$"
  STAGED_BUNDLE="$STAGE_DIR/Speaking.app"
  trap 'rm -rf "$STAGE_DIR"' EXIT

  if [ ! -w "$INSTALL_DIR" ]; then
    echo "ERROR: $INSTALL_DIR is not writable by current user." >&2
    exit 1
  fi

  mkdir -p "$STAGE_DIR"
  echo "Packaging release app bundle..."
  package_bundle "$STAGED_BUNDLE" "Speaking" "com.speaking.app.mac"

  # Close any running Speaking instance before atomic replacement
  pkill -f "$FINAL_BUNDLE/Contents/MacOS/SpeakingApp" >/dev/null 2>&1 || true
  pkill -f "$DEBUG_APP_BUNDLE/Contents/MacOS/SpeakingApp" >/dev/null 2>&1 || true
  sleep 0.2

  echo "Installing to single canonical path: $FINAL_BUNDLE"
  rm -rf "$FINAL_BUNDLE"
  mv "$STAGED_BUNDLE" "$FINAL_BUNDLE"

  # Remove any leftover temp / ~/Applications bundles so Spotlight only ever sees ONE Speaking.app
  cleanup_duplicate_bundles "$FINAL_BUNDLE"

  if [ -x "$LSREGISTER" ]; then
    "$LSREGISTER" -f "$FINAL_BUNDLE" >/dev/null 2>&1 || true
  fi

  echo "Installed successfully: $FINAL_BUNDLE"
  echo "Data directory:         $DATA_DIR"

  if [ "$SHOULD_OPEN" -eq 1 ]; then
    echo "Opening $FINAL_BUNDLE..."
    open "$FINAL_BUNDLE"
  fi
fi
