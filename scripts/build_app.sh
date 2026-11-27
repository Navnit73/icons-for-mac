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

echo "==> Bundling offline open-source icon & license resources..."
cp -R "$ROOT_DIR/FolderStudio/Resources/"* "$RESOURCES_DIR/"

echo "==> Generating native Folder Studio AppIcon.icns..."
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift -sdk "$SDK_PATH" - << 'SWIFT_ICON' "$ICONSET_DIR"
import AppKit
import CoreGraphics

let outDir = CommandLine.arguments[1]

func renderAppIcon(pixels: Int) -> Data {
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    let scale = CGFloat(pixels) / 512.0
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: scale, y: -scale)

    // Apple White squircle tile with subtle hairline
    let tile = CGRect(x: 34, y: 34, width: 444, height: 444)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 102, cornerHeight: 102, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.16))
    ctx.addPath(tilePath)
    ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Deep Indigo 3D Folder inside the Apple White squircle
    let back = CGMutablePath()
    back.move(to: CGPoint(x: 96, y: 158))
    back.addQuadCurve(to: CGPoint(x: 122, y: 132), control: CGPoint(x: 96, y: 132))
    back.addLine(to: CGPoint(x: 212, y: 132))
    back.addCurve(to: CGPoint(x: 246, y: 164), control1: CGPoint(x: 230, y: 132), control2: CGPoint(x: 232, y: 164))
    back.addLine(to: CGPoint(x: 390, y: 164))
    back.addQuadCurve(to: CGPoint(x: 416, y: 190), control: CGPoint(x: 416, y: 164))
    back.addLine(to: CGPoint(x: 416, y: 368))
    back.addQuadCurve(to: CGPoint(x: 390, y: 394), control: CGPoint(x: 416, y: 394))
    back.addLine(to: CGPoint(x: 122, y: 394))
    back.addQuadCurve(to: CGPoint(x: 96, y: 368), control: CGPoint(x: 96, y: 394))
    back.closeSubpath()

    ctx.saveGState()
    ctx.addPath(back)
    ctx.setFillColor(CGColor(srgbRed: 0.169, green: 0.110, blue: 0.620, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Front indigo pocket
    let frontRect = CGRect(x: 96, y: 184, width: 320, height: 210)
    let frontPath = CGPath(roundedRect: frontRect, cornerWidth: 28, cornerHeight: 28, transform: nil)
    ctx.saveGState()
    ctx.addPath(frontPath)
    ctx.clip()
    let grad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(srgbRed: 0.34, green: 0.27, blue: 0.92, alpha: 1),
            CGColor(srgbRed: 0.231, green: 0.157, blue: 0.800, alpha: 1),
            CGColor(srgbRed: 0.15, green: 0.10, blue: 0.56, alpha: 1)
        ] as CFArray,
        locations: [0, 0.55, 1]
    )!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: 184), end: CGPoint(x: 256, y: 394), options: [])
    ctx.restoreGState()

    // Warm Amber studio spark badge
    let badgeRect = CGRect(x: 298, y: 274, width: 92, height: 92)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 12, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.24))
    ctx.setFillColor(CGColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 1))
    ctx.fillEllipse(in: badgeRect)
    ctx.restoreGState()

    // Crisp black 4-point star inside amber badge
    let star = CGMutablePath()
    let cx: CGFloat = 344, cy: CGFloat = 320, outer: CGFloat = 24, inner: CGFloat = 8
    for i in 0..<8 {
        let r = (i % 2 == 0) ? outer : inner
        let ang = CGFloat(i) * (.pi / 4.0) - .pi / 2.0
        let pt = CGPoint(x: cx + cos(ang) * r, y: cy + sin(ang) * r)
        if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
    }
    star.closeSubpath()
    ctx.addPath(star)
    ctx.setFillColor(CGColor(srgbRed: 0.039, green: 0.039, blue: 0.059, alpha: 1))
    ctx.fillPath()

    let cg = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: cg)
    return rep.representation(using: .png, properties: [:])!
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (fname, dim) in sizes {
    let data = renderAppIcon(pixels: dim)
    try data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(fname))
}
SWIFT_ICON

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
