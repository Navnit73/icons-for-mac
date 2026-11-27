#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"

if [ ! -d "$SDK_PATH" ]; then
  SDK_PATH="$(xcrun --show-sdk-path)"
fi

mkdir -p "$BUILD_DIR"

# Compile all FolderStudio sources EXCEPT FolderStudioApp.swift (which defines @main) together with FolderStudioTests.swift
SOURCES=()
while IFS= read -r file; do
  if [[ "$file" != *"/FolderStudioApp.swift" ]]; then
    SOURCES+=("$file")
  fi
done < <(find "$ROOT_DIR/FolderStudio" -name '*.swift' | sort)
SOURCES+=("$ROOT_DIR/Tests/FolderStudioTests.swift")

echo "==> Compiling FolderStudioTests (${#SOURCES[@]} files)..."
swiftc \
  -swift-version 6 \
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
  -o "$BUILD_DIR/FolderStudioTests"

echo "==> Executing automated test suite..."
cd "$ROOT_DIR"
"$BUILD_DIR/FolderStudioTests"
