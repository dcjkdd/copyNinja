#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="copyNinja"
PRODUCT_NAME="CopyNinja"
CONFIGURATION="${CONFIGURATION:-debug}"
BUNDLE_DIR="$ROOT_DIR/.build/universal/$CONFIGURATION/$APP_NAME.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
DIST_DIR="$ROOT_DIR/.build/dist"
ZIP_PATH="$DIST_DIR/$APP_NAME.zip"
ARM_TRIPLE="arm64-apple-macosx13.0"
INTEL_TRIPLE="x86_64-apple-macosx13.0"
ARM_BINARY="$ROOT_DIR/.build/arm64-apple-macosx/$CONFIGURATION/$PRODUCT_NAME"
INTEL_BINARY="$ROOT_DIR/.build/x86_64-apple-macosx/$CONFIGURATION/$PRODUCT_NAME"

cd "$ROOT_DIR"
swift build --configuration "$CONFIGURATION" --triple "$ARM_TRIPLE" --product "$PRODUCT_NAME"
swift build --configuration "$CONFIGURATION" --triple "$INTEL_TRIPLE" --product "$PRODUCT_NAME"

rm -rf "$BUNDLE_DIR"
rm -f "$ZIP_PATH"
mkdir -p "$MACOS_DIR"
mkdir -p "$DIST_DIR"
/usr/bin/lipo -create "$ARM_BINARY" "$INTEL_BINARY" -output "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

cat > "$CONTENTS_DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>dev.local.copyNinja</string>
  <key>CFBundleName</key>
  <string>copyNinja</string>
  <key>CFBundleDisplayName</key>
  <string>copyNinja</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

/usr/bin/lipo -info "$MACOS_DIR/$APP_NAME"
/usr/bin/codesign --force --deep --sign - "$BUNDLE_DIR"
/usr/bin/codesign --verify --deep --strict "$BUNDLE_DIR"
/usr/bin/ditto -c -k --keepParent "$BUNDLE_DIR" "$ZIP_PATH"

echo "App: $BUNDLE_DIR"
echo "Zip: $ZIP_PATH"
