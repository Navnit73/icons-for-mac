# Folder Studio — Native macOS Folder Icon Studio

**Folder Studio** is a native macOS utility built with **Swift 6**, **SwiftUI**, **AppKit**, **Core Graphics**, **Core Image**, **Vision**, and **SwiftData**. It makes customizing macOS folder icons effortless using your own photos, native Apple or open-source Twemoji emojis, a built-in library of 320+ crafted folder icon compositions, bundled open-source SVG emblems, text, badges, and a full multi-layer visual icon creator.

- **100% Native macOS** — Zero Electron, Tauri, or web shells.
- **100% Offline-First** — No account or internet connection required for core features. All 296 open-source SVG assets and license files are bundled locally.
- **Signature Design Language** — Pure Apple White primary canvas with Deep Indigo Purple, Rich Black, and Warm Amber accents (plus optional Obsidian Dark mode and System appearance).

---

## Core Features

1. **Use Your Own Image (`My Images`)**
   - Drag & drop or pick **PNG, JPG/JPEG, HEIC, WEBP, SVG, TIFF** images.
   - Non-destructive storage: original files are copied untouched into Application Support and never modified.
   - Automatic subject background removal via Apple **Vision** (`VNGenerateForegroundInstanceMaskRequest`) with intelligent flat-graphic fallback.
   - Interactive drag repositioning, zoom, rotation, Core Image brightness/contrast/saturation adjustments, circular/rounded/square/folder masks, borders, shadows, custom folder colors, and text/emoji overlays.
2. **Emoji Studio**
   - **260+ searchable emojis** organized across all **15 categories** (Smileys & Emotions, People, Animals & Nature, Food & Drinks, Travel & Places, Activities, Objects, Technology, Symbols, Flags, Work, Education, Finance, Development, Entertainment).
   - Modular rendering supporting **Apple System Emoji** (CoreText `AppleColorEmoji` with explicit glyph checks) and bundled **Twemoji** SVG artwork (CC BY 4.0).
   - Favorites, Recently Used, Multi-Select batch queue, size/shape/border/shadow/text controls, and live macOS folder preview.
3. **Built-in Folder Icon Library (320+ Compositions)**
   - Organized across 10 collections: **Classic, Aesthetic, 3D Folders, Minimal, Developer, Professional, Personal, Education, Creative, Gaming**.
   - Folder-specific multi-layered compositions combining 6 authentic macOS folder chassis styles with bundled Lucide, Tabler, and Phosphor emblems (no copyrighted brand logos).
4. **Custom Folder Icon Creator**
   - **512 × 512 px** transparent interactive canvas with drag-to-position, multi-scale Finder preview (`64pt / 42pt / 24pt`), and **Undo / Redo** (`⌘Z` / `⇧⌘Z`).
   - Full layer stack: Background (Solid, Linear/Radial Gradients, Patterns), Folder Chassis (6 styles), Uploaded Images, Bundled SVG Icons, Emojis, Text/Initials (system font picker), Geometric Illustrations, and Badges.
   - Drop Shadow, Inner Shadow, Border, Glow, Blur, Opacity, Scale, and Rotation controls.
   - Save projects to **My Designs** and reopen them later with full layers intact.
5. **Bulk Folder Customization (`Bulk Editor`)**
   - Select or drag & drop multiple folders at once.
   - Apply one icon to all folders OR assign icons individually.
   - Smart **Auto-Suggest by Folder Name** (`Projects`, `Photos`, `Documents`, `Music`, `Finance`, `Downloads`, etc.) with customizable rules and saved SwiftData presets.
   - Pre-apply Review sheet showing writability status and progress.
6. **My Folders & Backup / Restore**
   - Never scans your filesystem; only tracks explicitly selected folders using macOS security-scoped bookmarks.
   - Automatically captures the folder's original icon state (default or prior custom icon PNG) before modifying via `NSWorkspace.shared.setIcon(_:forFile:options:)`.
   - Restore individual, multi-selected, or all folders; Undo recent changes; Export and Import `.json` configuration bundles.
   - Blocks protected macOS system locations and handles missing folders, read-only volumes, and disconnected external drives gracefully.

---

## Architecture

```text
FolderStudio/
├── App/
│   ├── FolderStudioApp.swift       # @main SwiftUI macOS scene & menu commands
│   ├── AppDelegate.swift           # Native NSApplicationDelegate lifecycle
│   ├── AppState.swift              # @Observable @MainActor service coordinator
│   └── ContentView.swift           # NavigationSplitView sidebar, toasts, ⌘K palette
├── Core/
│   ├── FolderIconService.swift     # NSWorkspace.setIcon apply, restore, snapshot, undo
│   ├── ImageProcessingService.swift# Non-destructive importer, Vision BG removal, 512px compositor
│   ├── EmojiRenderingService.swift # Modular Apple Native + Twemoji artwork providers
│   ├── SVGRenderingService.swift   # Pure Core Graphics SVG parser, renderer, and LRU cache
│   ├── PermissionManager.swift     # Folder validation, SIP guards, NSOpenPanel wrappers
│   ├── IconCatalogService.swift    # 320+ built-in folder compositions & auto-mapping rules
│   ├── EmojiCatalogService.swift   # 260+ emojis across 15 categories
│   ├── LicenseManager.swift        # Offline-first modular Free / Pro licensing
│   └── AppUpdaterService.swift     # Sparkle 2 automatic updates wrapper
├── DesignSystem/
│   └── Theme.swift                 # Pure Apple White, Deep Indigo, Black & Amber tokens + UI components
├── Features/
│   ├── Dashboard/                  # HomeView (KPI cards, ring metrics, amber activity chart)
│   ├── IconLibrary/                # IconLibraryView (320+ icons, 10 collections, inspector)
│   ├── EmojiStudio/                # EmojiStudioView (15 categories, multi-select, customizer)
│   ├── ImageImporter/              # ImageImporterView (drag/drop, Vision BG removal, grading)
│   ├── IconCreator/                # CustomCreatorView (512x512 layered editor, Undo/Redo)
│   ├── MyDesigns/                  # MyDesignsView, FavoritesView, RecentlyUsedView
│   ├── FolderManager/              # FolderManagerView (My Folders)
│   ├── BulkEditor/                 # BulkEditorView (bulk queue, auto-suggest, presets, review)
│   ├── BackupRestore/              # BackupRestoreView (snapshots, restore all, export/import)
│   └── Settings/                   # SettingsView, OpenSourceLicensesSheet, ProUpgradeSheet
├── Models/                         # CodableColor, IconLayer/IconDocument, IconItem, EmojiItem, SwiftData models
├── Persistence/
│   ├── Database.swift              # SwiftData ModelContainer & App Support paths
│   └── BookmarkStorage.swift       # Security-scoped bookmark creation & resolution
└── Resources/
    ├── Icons/                      # Bundled pinned Lucide, Tabler, Phosphor SVGs
    ├── Emojis/twemoji/             # Bundled pinned Twemoji SVGs
    ├── Licenses/                   # Original LICENSE files + asset_manifest.json + THIRD_PARTY_NOTICES.md
    └── FolderStudio.entitlements   # Hardened runtime & user-selected read/write entitlements
```

---

## Requirements

- macOS 14.0 (Sonoma) or later (Apple Silicon)
- Swift 6 toolchain (Xcode 16+ or macOS Command Line Tools with Swift 6)

---

## Building & Running Locally

### 1. Build `FolderStudio.app`

```bash
chmod +x scripts/build_app.sh scripts/run_tests.sh scripts/package_dmg.sh
./scripts/build_app.sh
```

Launch the built native macOS app:

```bash
open build/FolderStudio.app
```

### 2. Run Automated Unit & Integration Tests

```bash
./scripts/run_tests.sh
```

The test suite verifies:
- 320+ built-in icons across all 10 collections and 100% bundled SVG integrity
- 260+ emojis across 15 categories, native Apple Color Emoji rendering, and Twemoji SVG rendering
- Non-destructive image import across PNG, JPEG, HEIC, TIFF, SVG, 3000px downsampling, corrupt & unsupported error handling
- Real macOS folder icon application (`NSWorkspace.shared.setIcon`), user-file integrity, backup, undo, and full restoration
- Protected system folder blocking, read-only permission errors, missing folders, and offline external drives
- Bulk auto-suggestion rules and multi-folder apply/restore
- SwiftData persistence across simulated app restart and configuration export/import

### 3. Opening in Xcode / SwiftPM (Optional with Sparkle 2)

A Swift 6 `Package.swift` is included at the repository root. To link **Sparkle 2** directly in an Xcode release build, uncomment the Sparkle package entry in `Package.swift` — `AppUpdaterService.swift` automatically activates `SPUStandardUpdaterController` via `#if canImport(Sparkle)`.

---

## Release Packaging: DMG, Developer ID Signing & Apple Notarization

### Create a Local Distributable DMG

```bash
./scripts/package_dmg.sh
```

This outputs `build/FolderStudio-1.0.0.dmg` with `FolderStudio.app`, an `Applications` symlink, and `Third-Party Licenses.md`.

### Signed & Notarized Commercial Release

1. Store your Apple notarytool credentials once in Keychain:
   ```bash
   xcrun notarytool store-credentials "folderstudio-notary" \
     --apple-id "you@example.com" \
     --team-id "YOUR_TEAM_ID" \
     --password "app-specific-password"
   ```
2. Build, sign with Developer ID + Hardened Runtime, create DMG, notarize, and staple in one command:
   ```bash
   DEVELOPER_ID_APP="Developer ID Application: Your Name (YOUR_TEAM_ID)" \
   NOTARY_PROFILE="folderstudio-notary" \
   VERSION="1.0.0" \
   ./scripts/package_dmg.sh
   ```
3. Verify Gatekeeper acceptance:
   ```bash
   spctl --assess --type open --context context:primary-signature -vv build/FolderStudio-1.0.0.dmg
   ```

---

## Third-Party Licenses

All bundled open-source icon sets are pinned to explicit versions with original license files retained in `FolderStudio/Resources/Licenses/` and surfaced in-app under **Folder Studio → Open Source Licenses…** and **Settings → View Open Source Licenses**. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for full details.
