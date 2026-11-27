# Folder Studio — Architectural Decisions & Engineering Notes

## 1. Native macOS Architecture (Swift 6 + SwiftUI + AppKit + SwiftData)

Folder Studio is engineered strictly with Apple-native frameworks — **Swift 6** strict concurrency (`-swift-version 6`), **SwiftUI**, **AppKit**, **Core Graphics**, **Core Image**, **Core Text**, **Vision**, and **SwiftData**. No Electron, Tauri, React Native, or web views are used.

- **Separation of Concerns:** All rendering, filesystem safety, persistence, SVG parsing, emoji composition, and update logic live in `FolderStudio/Core/` and `FolderStudio/Persistence/`. SwiftUI views in `FolderStudio/Features/` are pure state-driven presentations bound to the `@Observable @MainActor` `AppState` coordinator.
- **Explicit SwiftData `PersistentModel` Conformance:** All 6 persisted models (`FolderItem`, `CustomDesign`, `UploadedImageRecord`, `BulkPreset`, `BackupRecord`, `RecentActivityRecord`) explicitly conform to `SwiftData.PersistentModel` and `Observation.Observable` using `ObservationRegistrar` and `BackingData`. This guarantees genuine SQLite-backed SwiftData persistence across both Xcode builds and standalone Swift 6 Command Line Tools builds without relying on Xcode-only macro compiler plugins.

## 2. Folder Icon Application & Safety (`NSWorkspace` + Security-Scoped Bookmarks)

- **Public macOS APIs Only:** Folder icons are applied via `NSWorkspace.shared.setIcon(_:forFile:options:)` and restored via `NSWorkspace.shared.setIcon(nil, forFile:options:)` (or restored from the previously backed-up custom PNG). Finder is refreshed via `NSWorkspace.shared.noteFileSystemChanged(_:)`.
- **Multi-Resolution Packaging:** Before calling `setIcon`, every 512×512 rendered icon is packaged into a multi-representation `NSImage` containing crisp `512`, `256`, `128`, `64`, and `32` pixel `NSBitmapImageRep` representations so Finder renders sharply in Icon, List, Column, Desktop, and Dock views.
- **Zero Filesystem Scanning & Protected Path Guards:** `PermissionManager` blocks protected macOS system paths (`/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/Applications` root, volume roots), checks volume writability (`volumeIsReadOnlyKey`), detects disconnected external volumes under `/Volumes/`, and validates write permission before attempting any change.
- **Pre-Change Snapshotting:** `FolderIconService` inspects `Icon\r` / `.customIconKey` before modifying a folder so backups accurately preserve whether the folder originally used the macOS default folder icon or a prior user custom icon.

## 3. Pure Core Graphics Offline Rendering Pipeline

- **Native SVG Engine (`SVGRenderingService`):** Built on Foundation `XMLParser` + Core Graphics (`CGContext`, `CGPath`), supporting the full SVG path grammar (`M/L/H/V/C/S/Q/T/A/Z` including W3C F.6.5 elliptical arc Bezier conversion), primitive shapes, nested `<g>` style inheritance, affine transforms, inline CSS `style`, `<defs>` linear/radial gradients, and `currentColor` tinting. Because it never uses WebKit, it is 100% thread-safe, runs in background `Task.detached` pools, and renders in sub-millisecond time.
- **Non-Destructive Image Pipeline (`ImageProcessingService`):**
  - User-uploaded files (`PNG`, `JPG/JPEG`, `HEIC`, `WEBP`, `SVG`, `TIFF`) are copied untouched into `~/Library/Application Support/FolderStudio/UploadedImages/` with UUID filenames. Source files are never modified.
  - Large images are decoded using `CGImageSourceCreateThumbnailAtIndex` with `kCGImageSourceThumbnailMaxPixelSize` to prevent memory spikes.
  - Automatic background removal uses Apple's **Vision** `VNGenerateForegroundInstanceMaskRequest` (macOS 14+) with a deterministic corner-chroma fallback for flat graphic emblems.
  - Adjustments (brightness, contrast, saturation, blur) execute via GPU-accelerated `CIContext` (`CIColorControls`, `CIGaussianBlur`).
- **Modular Emoji Rendering (`EmojiRenderingService`):**
  - `EmojiArtworkProvider` defines a pluggable rendering interface.
  - `AppleNativeEmojiProvider` explicitly targets `AppleColorEmoji` via CoreText and checks glyph runs (`CTRunGetGlyphs`) rather than assuming emoji glyphs exist in arbitrary fonts.
  - `TwemojiArtworkProvider` renders locally bundled pinned Twemoji SVGs (`v14.0.2`, CC BY 4.0) via `SVGRenderingService`, falling back transparently to `AppleNativeEmojiProvider` for glyphs outside the bundled set.

## 4. Visual Design System

Inspired by refined minimalist macOS utility dashboards, Folder Studio uses a **Pure Apple White** primary canvas (`#FFFFFF`) paired with **Deep Indigo Purple** (`#3B28CC`) primary interaction accents, **Rich Black** (`#0A0A0F`) crisp ink/contrast pills, and **Warm Amber** (`#F59E0B`) activity peak highlights and favorite stars — with full Obsidian Dark and System appearance support in Settings.

## 5. Direct Full-Access Distribution, Open-Source Attribution & Sparkle Updates

- **Full Access Out of the Box:** Users who purchase and download Folder Studio from the website get complete, unrestricted access to all 320+ built-in icons, full-folder photo customization, unlimited saved designs, bulk customization, and backup/export tools immediately upon installation — no license keys, accounts, or paywalls.
- **Bundled Open-Source Assets:** Pinned versions of **Lucide** (`0.469.0`, ISC), **Tabler** (`v3.25.0`, MIT), **Phosphor** (`v2.0.8`, MIT), and **Twemoji** (`v14.0.2`, MIT / CC BY 4.0) are stored offline in `FolderStudio/Resources/` alongside their original license texts and `asset_manifest.json`, surfaced in-app via **Open Source Licenses**.
- **Sparkle 2 Updates (`AppUpdaterService`):** Wired with `#if canImport(Sparkle)` to drive `SPUStandardUpdaterController` automatically when linked in Xcode/SwiftPM Developer ID release builds while keeping standalone builds clean and error-free.
