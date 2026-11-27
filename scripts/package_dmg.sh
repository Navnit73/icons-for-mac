#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/FolderStudio.app"
VERSION="${VERSION:-1.0.0}"
DMG_NAME="FolderStudio-${VERSION}.dmg"
DMG_PATH="$BUILD_DIR/$DMG_NAME"
STAGING_DIR="$BUILD_DIR/dmg-staging"

# Optional Developer ID signing & notarization environment variables:
#   DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)"
#   NOTARY_PROFILE="folderstudio-notary" (configured via `xcrun notarytool store-credentials`)

if [ ! -d "$APP_BUNDLE" ]; then
  echo "==> FolderStudio.app not found; building first..."
  bash "$ROOT_DIR/scripts/build_app.sh"
fi

if [ -n "${DEVELOPER_ID_APP:-}" ]; then
  echo "==> Signing FolderStudio.app with Developer ID & hardened runtime..."
  codesign --force --deep --options runtime --timestamp \
    --entitlements "$ROOT_DIR/FolderStudio/Resources/FolderStudio.entitlements" \
    --sign "$DEVELOPER_ID_APP" \
    "$APP_BUNDLE"
  codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
fi

echo "==> Preparing DMG staging directory..."
RW_DMG_PATH="$BUILD_DIR/FolderStudio-${VERSION}-rw.dmg"
rm -rf "$STAGING_DIR" "$DMG_PATH" "$RW_DMG_PATH"
mkdir -p "$STAGING_DIR"
cp -R "$APP_BUNDLE" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"
cp "$ROOT_DIR/THIRD_PARTY_NOTICES.md" "$STAGING_DIR/Third-Party Licenses.md"
if [ -f "$APP_BUNDLE/Contents/Resources/AppIcon.icns" ]; then
  cp "$APP_BUNDLE/Contents/Resources/AppIcon.icns" "$STAGING_DIR/.VolumeIcon.icns"
fi

echo "==> Creating DMG with custom Folder Studio volume icon..."
hdiutil create \
  -volname "Folder Studio ${VERSION}" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDRW \
  "$RW_DMG_PATH" > /dev/null

MOUNT_DIR="$(mktemp -d /tmp/folderstudio-dmg-mount.XXXXXX)"
hdiutil attach -readwrite -noverify -noautoopen -mountpoint "$MOUNT_DIR" "$RW_DMG_PATH" > /dev/null
if [ -x /usr/bin/SetFile ] && [ -f "$MOUNT_DIR/.VolumeIcon.icns" ]; then
  /usr/bin/SetFile -a C "$MOUNT_DIR"
  /usr/bin/SetFile -a V "$MOUNT_DIR/.VolumeIcon.icns"
fi
sync
hdiutil detach "$MOUNT_DIR" > /dev/null
rmdir "$MOUNT_DIR" 2>/dev/null || true

echo "==> Compressing UDZO DMG at $DMG_PATH..."
hdiutil convert "$RW_DMG_PATH" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" > /dev/null
rm -rf "$STAGING_DIR" "$RW_DMG_PATH"

if [ -n "${DEVELOPER_ID_APP:-}" ]; then
  echo "==> Signing DMG with Developer ID..."
  codesign --force --timestamp --sign "$DEVELOPER_ID_APP" "$DMG_PATH"
fi

if [ -n "${NOTARY_PROFILE:-}" ]; then
  echo "==> Submitting DMG for Apple Notarization..."
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
  echo "==> Stapling notarization ticket..."
  xcrun stapler staple "$DMG_PATH"
  spctl --assess --type open --context context:primary-signature -vv "$DMG_PATH"
fi

echo "==> DMG ready: $DMG_PATH ($(du -h "$DMG_PATH" | awk '{print $1}'))"
