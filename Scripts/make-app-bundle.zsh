#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="copyNinja"
PRODUCT_NAME="CopyNinja"
CONFIGURATION="${CONFIGURATION:-debug}"
BUNDLE_DIR="$ROOT_DIR/.build/universal/$CONFIGURATION/$APP_NAME.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICON_SOURCE="$ROOT_DIR/Assets/copyNinja-AppIcon.png"
ICONSET_DIR="$ROOT_DIR/.build/app-icon/copyNinja.iconset"
ICON_PATH="$RESOURCES_DIR/copyNinja.icns"
DIST_DIR="$ROOT_DIR/.build/dist"
ZIP_PATH="$DIST_DIR/$APP_NAME.zip"
UNIVERSAL_ZIP_PATH="$DIST_DIR/$APP_NAME-universal.zip"
INTEL_ZIP_PATH="$DIST_DIR/$APP_NAME-intel.zip"
ARM_TRIPLE="arm64-apple-macosx13.0"
INTEL_TRIPLE="x86_64-apple-macosx13.0"
ARM_BINARY="$ROOT_DIR/.build/arm64-apple-macosx/$CONFIGURATION/$PRODUCT_NAME"
INTEL_BINARY="$ROOT_DIR/.build/x86_64-apple-macosx/$CONFIGURATION/$PRODUCT_NAME"

cd "$ROOT_DIR"
swift build --configuration "$CONFIGURATION" --triple "$ARM_TRIPLE" --product "$PRODUCT_NAME"
swift build --configuration "$CONFIGURATION" --triple "$INTEL_TRIPLE" --product "$PRODUCT_NAME"

rm -rf "$BUNDLE_DIR"
rm -rf "$ICONSET_DIR"
rm -f "$ZIP_PATH" "$UNIVERSAL_ZIP_PATH" "$INTEL_ZIP_PATH"
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"
mkdir -p "$ICONSET_DIR"
mkdir -p "$DIST_DIR"
/usr/bin/lipo -create "$ARM_BINARY" "$INTEL_BINARY" -output "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
/bin/cp "$ROOT_DIR/THIRD_PARTY_NOTICES.md" "$RESOURCES_DIR/THIRD_PARTY_NOTICES.md"

if [[ ! -f "$ICON_SOURCE" ]]; then
  echo "Missing app icon source: $ICON_SOURCE" >&2
  exit 1
fi

for specification in \
  "16 icon_16x16.png" \
  "32 icon_16x16@2x.png" \
  "32 icon_32x32.png" \
  "64 icon_32x32@2x.png" \
  "128 icon_128x128.png" \
  "256 icon_128x128@2x.png" \
  "256 icon_256x256.png" \
  "512 icon_256x256@2x.png" \
  "512 icon_512x512.png" \
  "1024 icon_512x512@2x.png"
do
  size="${specification%% *}"
  filename="${specification#* }"
  /usr/bin/sips -z "$size" "$size" "$ICON_SOURCE" \
    --out "$ICONSET_DIR/$filename" >/dev/null
done

/usr/bin/iconutil -c icns "$ICONSET_DIR" -o "$ICON_PATH"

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
  <key>CFBundleIconFile</key>
  <string>copyNinja.icns</string>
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
/usr/bin/xattr -cr "$BUNDLE_DIR" 2>/dev/null || true
/usr/bin/codesign --verify --deep --strict "$BUNDLE_DIR"
/usr/bin/ditto --norsrc --noqtn -c -k --keepParent "$BUNDLE_DIR" "$UNIVERSAL_ZIP_PATH"
/usr/bin/ditto --norsrc --noqtn -c -k --keepParent --arch x86_64 "$BUNDLE_DIR" "$INTEL_ZIP_PATH"
/bin/cp "$UNIVERSAL_ZIP_PATH" "$ZIP_PATH"
/usr/bin/xattr -c "$ZIP_PATH" "$UNIVERSAL_ZIP_PATH" "$INTEL_ZIP_PATH" 2>/dev/null || true

echo "App: $BUNDLE_DIR"
echo "Universal zip: $UNIVERSAL_ZIP_PATH"
echo "Intel zip: $INTEL_ZIP_PATH"
echo "Legacy zip: $ZIP_PATH"
