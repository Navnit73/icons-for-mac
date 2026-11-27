#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="FolderStudio"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"

if [ ! -d "$SDK_PATH" ]; then
  SDK_PATH="$(xcrun --show-sdk-path)"
fi

echo "==> Building $APP_NAME.app using Swift 6 ($SDK_PATH)"
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

# Collect all Swift sources
SOURCES=()
while IFS= read -r file; do
  SOURCES+=("$file")
done < <(find "$ROOT_DIR/FolderStudio" -name '*.swift' | sort)

echo "==> Compiling ${#SOURCES[@]} Swift 6 source files..."
swiftc \
  -swift-version 6 \
  -O \
  -whole-module-optimization \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK_PATH" \
  -parse-as-library \
  -framework AppKit \
  -framework SwiftUI \
  -framework SwiftData \
  -framework CoreGraphics \
  -framework CoreImage \
  -framework CoreText \
  -framework ImageIO \
  -framework Vision \
  -framework UniformTypeIdentifiers \
  "${SOURCES[@]}" \
  -o "$MACOS_DIR/$APP_NAME"

echo "==> Bundling offline open-source icon, brand icon & license resources..."
ICON_SOURCE="$ROOT_DIR/Branding/AppIcon-1024.png"
if [ -f "$ICON_SOURCE" ]; then
  cp "$ICON_SOURCE" "$ROOT_DIR/FolderStudio/Resources/AppIcon.png"
fi
cp -R "$ROOT_DIR/FolderStudio/Resources/"* "$RESOURCES_DIR/"

echo "==> Generating AppIcon.icns from Branding/AppIcon-1024.png..."
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

for spec in \
  "icon_16x16.png:16" \
  "icon_16x16@2x.png:32" \
  "icon_32x32.png:32" \
  "icon_32x32@2x.png:64" \
  "icon_128x128.png:128" \
  "icon_128x128@2x.png:256" \
  "icon_256x256.png:256" \
  "icon_256x256@2x.png:512" \
  "icon_512x512.png:512" \
  "icon_512x512@2x.png:1024"; do
  name="${spec%%:*}"
  dim="${spec##*:}"
  sips -s format png -z "$dim" "$dim" "$ICON_SOURCE" --out "$ICONSET_DIR/$name" > /dev/null
done

iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "==> Writing Info.plist..."
cat << 'PLIST' > "$CONTENTS_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Folder Studio</string>
    <key>CFBundleExecutable</key>
    <string>FolderStudio</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.folderstudio.macos</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Folder Studio</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Folder Studio. All rights reserved.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>SUFeedURL</key>
    <string>https://updates.folderstudio.app/appcast.xml</string>
    <key>SUEnableAutomaticChecks</key>
    <true/>
</dict>
</plist>
PLIST

echo "==> Ad-hoc code signing $APP_BUNDLE for local execution..."
codesign --force --deep --sign - "$APP_BUNDLE"
echo "==> Build succeeded: $APP_BUNDLE"
