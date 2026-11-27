import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftData
import UniformTypeIdentifiers

// MARK: - Lightweight Self-Contained Swift 6 Test Runner (Zero external XCTest/Xcode dependency)

private struct TestFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

private func expect(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #fileID, line: Int = #line) throws {
    if !condition() {
        throw TestFailure(message: "Assertion failed at \(file):\(line) — \(message)")
    }
}

private func imageHasVisiblePixels(_ image: NSImage) -> Bool {
    guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return false }
    let w = min(cg.width, 64)
    let h = min(cg.height, 64)
    guard w > 0, h > 0 else { return false }
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: &buf,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: w * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return false }
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    var nonZeroAlpha = 0
    for i in stride(from: 3, to: buf.count, by: 4) {
        if buf[i] > 10 { nonZeroAlpha += 1 }
    }
    return nonZeroAlpha > 12
}

private func makeSyntheticCGImage(width: Int, height: Int, transparentCorners: Bool = false) -> CGImage {
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    if !transparentCorners {
        ctx.setFillColor(CGColor(srgbRed: 0.96, green: 0.96, blue: 0.98, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    // Deep indigo circle + warm amber center
    ctx.setFillColor(CGColor(srgbRed: 0.231, green: 0.157, blue: 0.800, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: width / 6, y: height / 6, width: width * 2 / 3, height: height * 2 / 3))
    ctx.setFillColor(CGColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: width / 3, y: height / 3, width: width / 3, height: height / 3))
    return ctx.makeImage()!
}

private func writeImage(_ cg: CGImage, to url: URL, utType: CFString) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, utType, 1, nil) else {
        throw TestFailure(message: "Could not create image destination for \(url.lastPathComponent)")
    }
    CGImageDestinationAddImage(dest, cg, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw TestFailure(message: "Could not finalize image \(url.lastPathComponent)")
    }
}

@main
struct FolderStudioTestRunner {
    @MainActor
    static func main() async {
        // Initialize NSApplication for AppKit/NSWorkspace icon operations in headless test run
        _ = NSApplication.shared

        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("FolderStudioTests-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: sandbox, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: sandbox) }

        let tests: [(String, @MainActor () async throws -> Void)] = [
            ("1. Icon Library Catalog (>= 300 icons, all 10 collections & bundled SVG integrity)", {
                let catalog = IconCatalogService.shared
                try expect(catalog.allIcons.count >= 300, "Expected at least 300 built-in icons, got \(catalog.allIcons.count)")
                for coll in IconCollection.allCases {
                    let count = catalog.icons(in: coll).count
                    try expect(count >= 25, "Collection \(coll.rawValue) has too few icons: \(count)")
                }
                let svgService = SVGRenderingService.shared
                var missingAssets: [String] = []
                for item in catalog.allIcons {
                    if case let .svg(coll, asset) = item.emblem {
                        if svgService.resourceURL(subpath: "Icons/\(coll)/\(asset).svg") == nil {
                            missingAssets.append("\(item.id) -> \(coll)/\(asset)")
                        }
                    }
                }
                try expect(missingAssets.isEmpty, "Missing bundled SVG assets: \(missingAssets.prefix(5))")

                // Verify rendering across all 6 folder chassis styles
                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_catalog"))
                let imgSvc = ImageProcessingService(database: db)
                for style in FolderChassisStyle.allCases where style != .none {
                    let doc = IconDocument(name: style.rawValue, layers: [.defaultBackground(), .defaultFolder(style: style, primary: .deepIndigo)])
                    let rendered = imgSvc.renderDocument(doc, pixelDimension: 256, useCache: false)
                    try expect(imageHasVisiblePixels(rendered), "Folder style \(style.rawValue) rendered blank")
                }
            }),

            ("2. Emoji Catalog (All 15 categories) + Native Apple & Twemoji Rendering", {
                let catalog = EmojiCatalogService.shared
                try expect(catalog.allEmojis.count >= 240, "Expected >= 240 curated emojis, got \(catalog.allEmojis.count)")
                for cat in EmojiCategory.allCases {
                    try expect(catalog.emojis(in: cat).count >= 12, "Emoji category \(cat.rawValue) under-populated")
                }
                try expect(!catalog.search(query: "rocket").isEmpty, "Emoji search for 'rocket' failed")
                try expect(!catalog.search(query: "finance").isEmpty, "Emoji search for 'finance' failed")

                let emojiSvc = EmojiRenderingService.shared
                let appleImg = emojiSvc.render(emoji: "🚀", provider: .appleNative, size: CGSize(width: 128, height: 128))
                try expect(appleImg != nil && imageHasVisiblePixels(appleImg!), "Apple Native emoji failed to render 🚀")

                try expect(emojiSvc.hasBundledTwemoji(for: "🚀"), "Bundled Twemoji SVG for 🚀 not found")
                let twemojiImg = emojiSvc.render(emoji: "🚀", provider: .twemoji, size: CGSize(width: 128, height: 128))
                try expect(twemojiImg != nil && imageHasVisiblePixels(twemojiImg!), "Twemoji SVG failed to render 🚀")

                // Unbundled emoji should fall back cleanly to Apple Native without returning nil
                let fallbackImg = emojiSvc.render(emoji: "🫡", provider: .twemoji, size: CGSize(width: 128, height: 128))
                try expect(fallbackImg != nil && imageHasVisiblePixels(fallbackImg!), "Unbundled Twemoji fallback failed")
            }),

            ("3. Bundled Open-Source SVG Rendering (Lucide, Tabler, Phosphor) & License Files", {
                let svgSvc = SVGRenderingService.shared
                for (coll, asset) in [("lucide", "code-xml"), ("tabler", "api"), ("phosphor", "rocket-launch-duotone")] {
                    let img = svgSvc.renderBundledIcon(collection: coll, name: asset, size: CGSize(width: 128, height: 128), tintColor: .deepIndigo)
                    try expect(img != nil && imageHasVisiblePixels(img!), "Failed to render \(coll)/\(asset).svg")
                }
                for license in ["LUCIDE-LICENSE.txt", "TABLER-LICENSE.txt", "PHOSPHOR-LICENSE.txt", "TWEMOJI-LICENSE.txt", "TWEMOJI-LICENSE-GRAPHICS.txt", "THIRD_PARTY_NOTICES.md"] {
                    let txt = svgSvc.loadLicenseText(filename: license)
                    try expect(txt != nil && !(txt!.isEmpty), "Missing bundled license file \(license)")
                }
                let brandIcon = AppBrandIcon.nsImage
                try expect(brandIcon != nil && imageHasVisiblePixels(brandIcon!), "Bundled AppIcon.png failed to load")
            }),

            ("4. Image Import (Transparent PNG, JPEG, HEIC, TIFF, SVG, Large 3000px, Corrupt & Unsupported)", {
                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_images"))
                let imgSvc = ImageProcessingService(database: db)
                let srcDir = sandbox.appendingPathComponent("sample_images", isDirectory: true)
                try fm.createDirectory(at: srcDir, withIntermediateDirectories: true)

                let pngURL = srcDir.appendingPathComponent("transparent.png")
                try writeImage(makeSyntheticCGImage(width: 512, height: 512, transparentCorners: true), to: pngURL, utType: UTType.png.identifier as CFString)
                let pngRes = try imgSvc.importImage(from: pngURL)
                try expect(pngRes.pixelWidth == 512 && pngRes.fileExtension == "png", "PNG import metadata mismatch")

                let jpgURL = srcDir.appendingPathComponent("photo.jpg")
                try writeImage(makeSyntheticCGImage(width: 600, height: 400, transparentCorners: false), to: jpgURL, utType: UTType.jpeg.identifier as CFString)
                let jpgRes = try imgSvc.importImage(from: jpgURL)
                try expect(jpgRes.pixelWidth == 600 && jpgRes.pixelHeight == 400, "JPEG import metadata mismatch")

                let heicURL = srcDir.appendingPathComponent("iphone.heic")
                try writeImage(makeSyntheticCGImage(width: 480, height: 480, transparentCorners: false), to: heicURL, utType: UTType.heic.identifier as CFString)
                let heicRes = try imgSvc.importImage(from: heicURL)
                try expect(heicRes.fileExtension == "heic" && heicRes.pixelWidth == 480, "HEIC import failed")

                let tiffURL = srcDir.appendingPathComponent("scan.tiff")
                try writeImage(makeSyntheticCGImage(width: 320, height: 320, transparentCorners: false), to: tiffURL, utType: UTType.tiff.identifier as CFString)
                let tiffRes = try imgSvc.importImage(from: tiffURL)
                try expect(tiffRes.fileExtension == "tiff", "TIFF import failed")

                let svgURL = srcDir.appendingPathComponent("vector.svg")
                let sampleSVG = """
                <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
                  <circle cx="50" cy="50" r="40" fill="#3B28CC"/>
                  <rect x="35" y="35" width="30" height="30" rx="6" fill="#F59E0B"/>
                </svg>
                """
                try sampleSVG.write(to: svgURL, atomically: true, encoding: .utf8)
                let svgRes = try imgSvc.importImage(from: svgURL)
                try expect(svgRes.fileExtension == "svg", "SVG import failed")

                // Large 3000x3000 image downsampling & memory safety
                let bigURL = srcDir.appendingPathComponent("large.png")
                try writeImage(makeSyntheticCGImage(width: 3000, height: 3000, transparentCorners: false), to: bigURL, utType: UTType.png.identifier as CFString)
                let bigRes = try imgSvc.importImage(from: bigURL)
                try expect(bigRes.pixelWidth == 3000, "Large PNG original width not preserved")
                let loadedBig = imgSvc.loadCGImage(relativePath: bigRes.relativePath, maxDimension: 1024)
                try expect(loadedBig != nil && loadedBig!.width <= 1024, "Large PNG was not downsampled efficiently")

                // Original file untouched check
                let origBytesBefore = try Data(contentsOf: jpgURL)
                // Render composite with background removal, rotation, Core Image color adjustments, and circular mask
                let doc = IconDocument(name: "Photo Test", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    .defaultFolder(style: .threeD, primary: .deepIndigo),
                    IconLayer(
                        name: "Uploaded Photo",
                        kind: .image,
                        rotation: 15,
                        imageRelativePath: jpgRes.relativePath,
                        removeBackground: true,
                        brightness: 0.1,
                        contrast: 1.15,
                        saturation: 1.2,
                        maskShape: .circle
                    )
                ])
                let rendered = imgSvc.renderDocument(doc, pixelDimension: 512, useCache: false)
                try expect(imageHasVisiblePixels(rendered), "Composite with uploaded image + BG removal rendered blank")
                let origBytesAfter = try Data(contentsOf: jpgURL)
                try expect(origBytesBefore == origBytesAfter, "Original user image file was modified!")

                // Corrupted image error handling
                let corruptURL = srcDir.appendingPathComponent("corrupt.png")
                try Data("not-a-valid-png".utf8).write(to: corruptURL)
                var threwCorrupt = false
                do { _ = try imgSvc.importImage(from: corruptURL) } catch { threwCorrupt = true }
                try expect(threwCorrupt, "Corrupted PNG did not throw an error")

                // Unsupported extension error handling
                let txtURL = srcDir.appendingPathComponent("notes.txt")
                try Data("hello".utf8).write(to: txtURL)
                var threwUnsupported = false
                do { _ = try imgSvc.importImage(from: txtURL) } catch { threwUnsupported = true }
                try expect(threwUnsupported, "Unsupported .txt file did not throw an error")
            }),

            ("5. Real macOS Folder Icon Apply, User File Integrity, Backup, Restore & Undo", {
                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_apply"))
                let defaults = UserDefaults(suiteName: "com.folderstudio.test.\(UUID().uuidString)")!
                let state = AppState(database: db, defaults: defaults)

                // Create a real macOS folder containing an important user file
                let testFolder = sandbox.appendingPathComponent("MyRealMacFolder", isDirectory: true)
                try fm.createDirectory(at: testFolder, withIntermediateDirectories: true)
                let userFile = testFolder.appendingPathComponent("important_notes.txt")
                let sentinel = "Do not touch or corrupt user data! \(UUID().uuidString)"
                try sentinel.write(to: userFile, atomically: true, encoding: .utf8)

                try expect(!state.folderIconService.hasCustomIcon(at: testFolder), "Fresh folder should not have custom icon yet")

                // Render & Apply built-in icon
                let icon = state.iconCatalog.icon(withID: "3d-indigo-studio")!
                let img = state.imageService.renderLibraryIcon(icon, pixelDimension: 512)
                let applied = state.applyIcon(image: img, to: testFolder, title: icon.title, source: .library, referenceID: icon.id)
                try expect(applied, "NSWorkspace.setIcon failed on real writable macOS folder")
                try expect(state.folderIconService.hasCustomIcon(at: testFolder), "Custom icon marker not present after apply")
                try expect(state.backups.count == 1 && !state.backups[0].hadCustomIcon, "Backup snapshot should capture original default state")

                // Verify user file inside folder is 100% intact
                let afterApply = try String(contentsOf: userFile, encoding: .utf8)
                try expect(afterApply == sentinel, "User file inside folder was modified!")

                // Apply a SECOND custom icon and verify backup captures the FIRST custom icon PNG
                let icon2 = state.iconCatalog.icon(withID: "dev-code")!
                let img2 = state.imageService.renderLibraryIcon(icon2, pixelDimension: 512)
                let applied2 = state.applyIcon(image: img2, to: testFolder, title: icon2.title, source: .library, referenceID: icon2.id)
                try expect(applied2, "Second apply failed")
                try expect(state.backups.count == 2, "Expected 2 backup snapshots")
                let newestBackup = state.backups.first!
                try expect(newestBackup.hadCustomIcon && newestBackup.originalIconPNG != nil, "Second backup should capture previous custom icon PNG")

                // Undo second change -> restores first custom icon
                state.undoLastFolderChange()
                try expect(state.folderIconService.hasCustomIcon(at: testFolder), "Undo should restore prior custom icon")

                // Restore all -> clears back to default macOS folder icon
                state.restoreAllCustomizedFolders()
                try expect(!state.folderIconService.hasCustomIcon(at: testFolder), "Restore all did not revert folder to default macOS icon")
                let afterRestore = try String(contentsOf: userFile, encoding: .utf8)
                try expect(afterRestore == sentinel, "User file altered after restore!")
            }),

            ("6. Permission Denied, Protected System Paths, Missing Folders & Offline External Drives", {
                let pm = PermissionManager()

                // Protected macOS system folders
                for sysPath in ["/System", "/Library", "/usr/bin", "/Applications", "/Volumes/MacintoshHD"] {
                    let rep = pm.validateFolder(at: URL(fileURLWithPath: sysPath, isDirectory: true))
                    try expect(!rep.isWritable && rep.isProtectedSystemPath, "Protected path \(sysPath) was not blocked")
                }

                // Missing folder
                let missing = sandbox.appendingPathComponent("DoesNotExistFolder", isDirectory: true)
                let missingRep = pm.validateFolder(at: missing)
                try expect(!missingRep.isWritable && missingRep.error == .folderNotFound(missing.path), "Missing folder check failed")

                // Disconnected external drive path
                let offlineDrive = URL(fileURLWithPath: "/Volumes/UnmountedExternalSSD_9999/Photos", isDirectory: true)
                let driveRep = pm.validateFolder(at: offlineDrive)
                try expect(!driveRep.isWritable && driveRep.error == .volumeUnavailable(offlineDrive.path), "Offline external drive check failed")

                // Read-only (chmod 0555) folder
                let roFolder = sandbox.appendingPathComponent("ReadOnlyFolder", isDirectory: true)
                try fm.createDirectory(at: roFolder, withIntermediateDirectories: true)
                try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: roFolder.path)
                defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: roFolder.path) }

                let roRep = pm.validateFolder(at: roFolder)
                try expect(!roRep.isWritable && roRep.error == .permissionDenied(roFolder.path), "Read-only folder did not report permissionDenied")

                let iconSvc = FolderIconService(permissionManager: pm)
                let dummy = NSImage(cgImage: makeSyntheticCGImage(width: 128, height: 128), size: NSSize(width: 128, height: 128))
                var caught = false
                do {
                    _ = try iconSvc.applyIcon(dummy, to: roFolder)
                } catch FolderAccessError.permissionDenied {
                    caught = true
                }
                try expect(caught, "Applying to read-only folder did not throw FolderAccessError.permissionDenied")
            }),

            ("7. Bulk Auto-Suggestion Rules + Multi-Folder Bulk Apply & Restore", {
                let catalog = IconCatalogService.shared
                try expect(catalog.suggestIcon(forFolderName: "Projects").collection == .developer, "Projects should suggest Developer")
                try expect(catalog.suggestIcon(forFolderName: "Photos").id == "per-photos", "Photos should suggest Photos icon")
                try expect(catalog.suggestIcon(forFolderName: "Documents").id == "pro-documents", "Documents should suggest Document icon")
                try expect(catalog.suggestIcon(forFolderName: "Music").id == "per-music", "Music should suggest Music icon")
                try expect(catalog.suggestIcon(forFolderName: "Finance").id == "pro-finance", "Finance should suggest Finance icon")
                try expect(catalog.suggestIcon(forFolderName: "Downloads").id == "per-downloads", "Downloads should suggest Downloads icon")

                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_bulk"))
                let defaults = UserDefaults(suiteName: "com.folderstudio.test.\(UUID().uuidString)")!
                let state = AppState(database: db, defaults: defaults)

                let bulkNames = ["Projects", "Photos", "Finance"]
                var createdFolders: [URL] = []
                for name in bulkNames {
                    let f = sandbox.appendingPathComponent("Bulk_\(name)", isDirectory: true)
                    try fm.createDirectory(at: f, withIntermediateDirectories: true)
                    createdFolders.append(f)
                    let suggestion = catalog.suggestIcon(forFolderName: name)
                    let img = state.imageService.renderLibraryIcon(suggestion, pixelDimension: 256)
                    let ok = state.applyIcon(image: img, to: f, title: suggestion.title, source: .bulk, referenceID: suggestion.id, silent: true)
                    try expect(ok, "Bulk apply failed for \(name)")
                }
                try expect(state.backups.count == 3, "Expected 3 backups after bulk apply")
                state.restoreAllCustomizedFolders()
                for f in createdFolders {
                    try expect(!state.folderIconService.hasCustomIcon(at: f), "Bulk restore failed for \(f.lastPathComponent)")
                }
            }),

            ("8. SwiftData Persistence Across Simulated App Restart + Unlimited Full Access + Config Export/Import", {
                let persistDir = sandbox.appendingPathComponent("db_restart", isDirectory: true)
                let suite = "com.folderstudio.restart.\(UUID().uuidString)"
                let defaults = UserDefaults(suiteName: suite)!

                // Session 1: Create 8 designs (verifying unlimited full access without any license key), preset, and export
                let exportedData: Data
                do {
                    let db1 = try FolderStudioDatabase(baseDirectory: persistDir)
                    let app1 = AppState(database: db1, defaults: defaults)

                    for i in 1...8 {
                        let doc = IconDocument(name: i == 1 ? "Persisted Studio Icon" : "Design \(i)", sourceKind: .customCreator, layers: [
                            .defaultBackground(),
                            .defaultFolder(style: .glossy, primary: .warmAmber),
                            IconLayer(name: "Badge", kind: .badge, badgeText: "V\(i)")
                        ])
                        let saved = app1.saveDesign(doc)
                        try expect(saved != nil, "Failed to save custom design #\(i) — designs must be unlimited")
                    }
                    try expect(app1.designs.count == 8, "Expected 8 saved designs with full access, got \(app1.designs.count)")
                    app1.saveBulkPreset(name: "Dev Setup", rules: [BulkMappingRule(keyword: "ios", iconID: "dev-swift")])
                    guard let bundle = app1.exportConfigurationBundle() else {
                        throw TestFailure(message: "Failed to export configuration bundle")
                    }
                    exportedData = bundle
                }

                // Session 2: Brand-new Database + AppState pointing to same disk store (App Restart)
                do {
                    let db2 = try FolderStudioDatabase(baseDirectory: persistDir)
                    let app2 = AppState(database: db2, defaults: defaults)
                    try expect(app2.designs.count == 8, "Saved designs count mismatch after restart: \(app2.designs.count)")
                    try expect(app2.designs.contains(where: { $0.name == "Persisted Studio Icon" }), "Saved CustomDesign did not persist across restart")
                    try expect(app2.bulkPresets.contains(where: { $0.name == "Dev Setup" }), "BulkPreset did not persist across restart")
                }

                // Session 3: Clean isolated store importing the exported configuration bundle
                do {
                    let db3 = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_import"))
                    let defaults3 = UserDefaults(suiteName: "com.folderstudio.import.\(UUID().uuidString)")!
                    let app3 = AppState(database: db3, defaults: defaults3)
                    let counts = try app3.importConfigurationBundle(from: exportedData)
                    try expect(counts.designs == 8 && counts.presets == 1, "Imported config counts mismatch: \(counts)")
                    try expect(app3.designs.contains(where: { $0.name == "Persisted Studio Icon" }), "Imported design missing")
                }
            }),

            ("9. Audit Regression: SVG Nested <defs>/<clipPath> Isolation & Nested Group Opacity", {
                let svgSvc = SVGRenderingService.shared
                // Rect inside <defs> after </clipPath> MUST NOT render; only the small center dot should appear
                let defsSVG = """
                <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
                  <defs>
                    <clipPath id="c"><circle cx="50" cy="50" r="20"/></clipPath>
                    <rect x="0" y="0" width="100" height="100" fill="#FF0000"/>
                  </defs>
                  <g opacity="0.5">
                    <rect x="40" y="40" width="20" height="20" fill="#3B28CC" opacity="0.5"/>
                  </g>
                </svg>
                """
                guard let cg = svgSvc.renderSVGToCGImage(data: Data(defsSVG.utf8), size: CGSize(width: 100, height: 100)) else {
                    throw TestFailure(message: "Failed to render defs regression SVG")
                }
                var buf = [UInt8](repeating: 0, count: 100 * 100 * 4)
                let cs = CGColorSpaceCreateDeviceRGB()
                let ctx = CGContext(data: &buf, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 100, height: 100))
                // Corner (5, 5) MUST be fully transparent (proving <defs> rect was NOT rendered)
                let cornerAlpha = buf[(5 * 100 + 5) * 4 + 3]
                try expect(cornerAlpha == 0, "Leaked <defs> element rendered at corner with alpha=\(cornerAlpha)")
                // Center (50, 50) should have combined opacity ~0.25 (alpha ~64, definitely < 110 and > 25)
                let centerAlpha = buf[(50 * 100 + 50) * 4 + 3]
                try expect(centerAlpha > 25 && centerAlpha < 110, "Nested group opacity wrong: expected ~64, got \(centerAlpha)")
            }),

            ("10. Audit Regression: BFS Background Removal Preserves White Interiors & Unclipped Folder Glow", {
                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_bg_audit"))
                let imgSvc = ImageProcessingService(database: db)

                // Create white-background 128x128 logo with dark indigo ring and PURE WHITE center
                let cs = CGColorSpaceCreateDeviceRGB()
                let c = CGContext(data: nil, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
                c.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
                c.setFillColor(CGColor(srgbRed: 0.1, green: 0.1, blue: 0.5, alpha: 1))
                c.fillEllipse(in: CGRect(x: 20, y: 20, width: 88, height: 88))
                c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
                c.fillEllipse(in: CGRect(x: 44, y: 44, width: 40, height: 40))
                let logoCG = c.makeImage()!

                let cleaned = imgSvc.removeBackground(from: logoCG)
                var buf = [UInt8](repeating: 0, count: 128 * 128 * 4)
                let rCtx = CGContext(data: &buf, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 128 * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                rCtx.draw(cleaned, in: CGRect(x: 0, y: 0, width: 128, height: 128))

                let cornerAlpha = buf[(2 * 128 + 2) * 4 + 3]
                let centerAlpha = buf[(64 * 128 + 64) * 4 + 3]
                try expect(cornerAlpha < 20, "Outer white corner was not removed (alpha=\(cornerAlpha))")
                try expect(centerAlpha > 200, "White interior inside ring was wrongly punched out! (alpha=\(centerAlpha))")

                // Verify outer glow on folder actually casts visible pixels OUTSIDE the folder silhouette (e.g. y=460 below bottom=444)
                let glowDoc = IconDocument(name: "GlowCheck", layers: [
                    .defaultBackground(),
                    IconLayer(
                        name: "Glowing Folder",
                        kind: .folder,
                        glow: GlowEffect(enabled: true, color: .warmAmber, radius: 24, opacity: 0.85),
                        folderStyle: .classic,
                        folderPrimaryColor: .deepIndigo
                    )
                ])
                let glowImg = imgSvc.renderDocument(glowDoc, pixelDimension: 512, useCache: false)
                guard let gCG = glowImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                    throw TestFailure(message: "Glow image failed to render")
                }
                var gBuf = [UInt8](repeating: 0, count: 512 * 512 * 4)
                let gCtx = CGContext(data: &gBuf, width: 512, height: 512, bitsPerComponent: 8, bytesPerRow: 512 * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                gCtx.draw(gCG, in: CGRect(x: 0, y: 0, width: 512, height: 512))
                // Sample pixel just below folder bottom edge (y=456 in top-down -> row 456 in CG top-down / row 56 bottom-up)
                let belowRowAlpha = gBuf[(456 * 512 + 256) * 4 + 3]
                let aboveRowAlpha = gBuf[(56 * 512 + 256) * 4 + 3]
                try expect(max(belowRowAlpha, aboveRowAlpha) > 15, "Outer glow was clipped away by folder silhouette!")
            }),

            ("11. Audit Regression: Thread-Safe Concurrent PNG Encoding, Saved-Design Image Protection & Undo State", {
                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_concurrency"))
                let defaults = UserDefaults(suiteName: "com.folderstudio.conc.\(UUID().uuidString)")!
                let state = AppState(database: db, defaults: defaults)
                let imgSvc = state.imageService
                let catalog = state.iconCatalog

                // 20 concurrent background PNG renders + encodings (tests zero AppKit main-thread races)
                let pngSizes = await withTaskGroup(of: Int.self) { group in
                    for idx in 0..<20 {
                        let item = catalog.allIcons[idx * 10]
                        group.addTask {
                            let img = imgSvc.renderLibraryIcon(item, pixelDimension: 256)
                            return FolderIconService.encodeHighResPNG(from: img, dimension: 256)?.count ?? 0
                        }
                    }
                    var results: [Int] = []
                    for await size in group { results.append(size) }
                    return results
                }
                try expect(pngSizes.count == 20 && pngSizes.allSatisfy { $0 > 500 }, "Concurrent thread-safe PNG encoding failed")

                // Deleting uploaded image referenced by saved CustomDesign must preserve underlying image file on disk
                let srcImgURL = sandbox.appendingPathComponent("keep_for_design.png")
                try writeImage(makeSyntheticCGImage(width: 256, height: 256), to: srcImgURL, utType: UTType.png.identifier as CFString)
                let imported = state.importUserImages(from: [srcImgURL])
                guard let rec = imported.first else { throw TestFailure(message: "Failed to import image") }
                let doc = IconDocument(name: "Uses Image", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    IconLayer(name: "Img", kind: .image, imageRelativePath: rec.relativePath)
                ])
                _ = state.saveDesign(doc)
                let storedURL = db.resolveUploadedImageURL(relativePath: rec.relativePath)
                state.deleteUploadedImage(rec)
                try expect(fm.fileExists(atPath: storedURL.path), "Image file still referenced by saved CustomDesign was wrongly deleted!")

                // Verify canUndoFolderChange updates reactively and restoreFolder preserves prior custom flag
                let folder = sandbox.appendingPathComponent("UndoFlagFolder", isDirectory: true)
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
                try expect(!state.canUndoFolderChange, "canUndoFolderChange should start false")
                let ic1 = state.imageService.renderLibraryIcon(catalog.allIcons[0], pixelDimension: 256)
                let ic2 = state.imageService.renderLibraryIcon(catalog.allIcons[1], pixelDimension: 256)
                state.applyIcon(image: ic1, to: folder, title: "First", source: .library)
                try expect(state.canUndoFolderChange, "canUndoFolderChange should be true after apply")
                state.applyIcon(image: ic2, to: folder, title: "Second", source: .library)
                // Restore latest backup (which captured First custom icon) -> folder.isCustomized MUST remain true!
                if let folderModel = state.folders.first(where: { $0.folderPath == folder.path }) {
                    state.restoreFolder(folderModel)
                    try expect(folderModel.isCustomized, "restoreFolder wrongly set isCustomized=false when restoring a prior custom icon!")
                }
                state.restoreAllCustomizedFolders()
            }),

            ("12. Full-Folder & Front-Pocket Image Coverage, Depth/Tint/Rotation & Legacy Codable Migration", {
                let db = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_fullfolder"))
                let imgSvc = ImageProcessingService(database: db)
                let cs = CGColorSpaceCreateDeviceRGB()

                // Create a two-tone 512x512 test photo: top half crimson (#E53935), bottom half emerald (#10B981)
                let srcCtx = CGContext(
                    data: nil,
                    width: 512,
                    height: 512,
                    bitsPerComponent: 8,
                    bytesPerRow: 0,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )!
                // Core Graphics default coords are bottom-up: y=256..512 is TOP half, y=0..256 is BOTTOM half
                srcCtx.setFillColor(CGColor(srgbRed: 0.063, green: 0.725, blue: 0.506, alpha: 1))
                srcCtx.fill(CGRect(x: 0, y: 0, width: 512, height: 256))
                srcCtx.setFillColor(CGColor(srgbRed: 0.898, green: 0.224, blue: 0.208, alpha: 1))
                srcCtx.fill(CGRect(x: 0, y: 256, width: 512, height: 256))
                let photoURL = sandbox.appendingPathComponent("two_tone_folder_photo.png")
                try writeImage(srcCtx.makeImage()!, to: photoURL, utType: UTType.png.identifier as CFString)
                let imported = try imgSvc.importImage(from: photoURL)

                func samplePixel(_ image: NSImage, topDownX x: Int, topDownY y: Int) throws -> (r: Int, g: Int, b: Int, a: Int) {
                    guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                        throw TestFailure(message: "Could not extract CGImage for sampling")
                    }
                    var buf = [UInt8](repeating: 0, count: 512 * 512 * 4)
                    let ctx = CGContext(
                        data: &buf,
                        width: 512,
                        height: 512,
                        bitsPerComponent: 8,
                        bytesPerRow: 512 * 4,
                        space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                    )!
                    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 512, height: 512))
                    // Bitmap memory row 0 corresponds to top of drawn image
                    let idx = (y * 512 + x) * 4
                    return (Int(buf[idx]), Int(buf[idx + 1]), Int(buf[idx + 2]), Int(buf[idx + 3]))
                }

                // A. Raw Full-Folder coverage (depth=0, crease=false, no shadow)
                let rawDoc = IconDocument(name: "FullRaw", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    IconLayer(
                        name: "Photo",
                        kind: .image,
                        dropShadow: ShadowEffect(enabled: false),
                        imageRelativePath: imported.relativePath,
                        maskShape: .fullFolder,
                        imageFolderDepthIntensity: 0.0,
                        imageColorTintOpacity: 0.0,
                        imageShowTabCrease: false,
                        imageFinishStyle: .threeD
                    )
                ])
                let rawImg = imgSvc.renderDocument(rawDoc, pixelDimension: 512, useCache: false)
                let tabPx = try samplePixel(rawImg, topDownX: 115, topDownY: 112)
                let cutoutPx = try samplePixel(rawImg, topDownX: 360, topDownY: 100)
                let bodyPx = try samplePixel(rawImg, topDownX: 256, topDownY: 340)
                try expect(tabPx.a > 240 && tabPx.r > 180 && tabPx.g < 95, "Full-folder photo did not cover top tab: \(tabPx)")
                try expect(cutoutPx.a == 0, "Area outside folder tab cutout should stay transparent, got \(cutoutPx)")
                try expect(bodyPx.a > 240 && bodyPx.g > 140 && bodyPx.r < 70, "Full-folder photo did not cover lower body: \(bodyPx)")

                // B. Folder Depth + Tab Crease darkening on upper tab
                let depthDoc = IconDocument(name: "FullDepth", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    IconLayer(
                        name: "Photo",
                        kind: .image,
                        dropShadow: ShadowEffect(enabled: false),
                        imageRelativePath: imported.relativePath,
                        maskShape: .fullFolder,
                        imageFolderDepthIntensity: 0.85,
                        imageColorTintOpacity: 0.0,
                        imageShowTabCrease: true,
                        imageFinishStyle: .threeD
                    )
                ])
                let depthImg = imgSvc.renderDocument(depthDoc, pixelDimension: 512, useCache: false)
                let recessedTabPx = try samplePixel(depthImg, topDownX: 115, topDownY: 112)
                try expect(recessedTabPx.r < tabPx.r - 15, "Tab crease recess did not shade upper tab plane (raw=\(tabPx.r), recessed=\(recessedTabPx.r))")

                // C. Color Tint Wash customization
                let tintDoc = IconDocument(name: "FullTint", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    IconLayer(
                        name: "Photo",
                        kind: .image,
                        dropShadow: ShadowEffect(enabled: false),
                        imageRelativePath: imported.relativePath,
                        maskShape: .fullFolder,
                        imageFolderDepthIntensity: 0.0,
                        imageColorTintOpacity: 0.65,
                        imageColorTint: .deepIndigo,
                        imageShowTabCrease: false
                    )
                ])
                let tintImg = imgSvc.renderDocument(tintDoc, pixelDimension: 512, useCache: false)
                let tintedBodyPx = try samplePixel(tintImg, topDownX: 256, topDownY: 340)
                try expect(tintedBodyPx.b > bodyPx.b + 40, "Color tint wash did not tint folder photo (rawB=\(bodyPx.b), tintedB=\(tintedBodyPx.b))")

                // D. Photo rotates INSIDE upright folder silhouette (folder cutout remains intact!)
                let rotatedDoc = IconDocument(name: "FullRotated", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    IconLayer(
                        name: "Photo",
                        kind: .image,
                        rotation: 90,
                        dropShadow: ShadowEffect(enabled: false),
                        imageRelativePath: imported.relativePath,
                        maskShape: .fullFolder,
                        imageFolderDepthIntensity: 0.0,
                        imageShowTabCrease: false
                    )
                ])
                let rotatedImg = imgSvc.renderDocument(rotatedDoc, pixelDimension: 512, useCache: false)
                let rotCutoutPx = try samplePixel(rotatedImg, topDownX: 360, topDownY: 100)
                let rotTabPx = try samplePixel(rotatedImg, topDownX: 115, topDownY: 112)
                try expect(rotCutoutPx.a == 0, "Rotating photo tilted the folder silhouette instead of rotating inside the mask! \(rotCutoutPx)")
                try expect(rotTabPx.a > 240, "Rotated photo left folder tab uncovered: \(rotTabPx)")

                // E. Front Pocket mode preserves colored Folder Base tab while covering pocket edge-to-edge
                let pocketDoc = IconDocument(name: "Pocket", sourceKind: .uploadedImage, layers: [
                    .defaultBackground(),
                    .defaultFolder(style: .threeD, primary: .warmAmber),
                    IconLayer(
                        name: "Photo",
                        kind: .image,
                        dropShadow: ShadowEffect(enabled: false),
                        imageRelativePath: imported.relativePath,
                        maskShape: .folderFitted,
                        imageFolderDepthIntensity: 0.35,
                        imageFinishStyle: .threeD
                    )
                ])
                let pocketImg = imgSvc.renderDocument(pocketDoc, pixelDimension: 512, useCache: false)
                let pocketTabPx = try samplePixel(pocketImg, topDownX: 115, topDownY: 112)
                let pocketBodyPx = try samplePixel(pocketImg, topDownX: 256, topDownY: 340)
                try expect(pocketTabPx.r > 170 && pocketTabPx.g > 95 && pocketTabPx.b < 60, "Front Pocket did not preserve Warm Amber folder tab: \(pocketTabPx)")
                try expect(pocketBodyPx.g > 120 && pocketBodyPx.r < 90, "Front Pocket did not render user photo across front pocket: \(pocketBodyPx)")

                // F. Backwards-compatible Codable migration for legacy saved IconLayer JSON
                let legacyJSON = """
                {
                  "id": "11111111-1111-1111-1111-111111111111",
                  "name": "Legacy Photo",
                  "kind": "Image",
                  "maskShape": "Folder Fit"
                }
                """
                let decodedLegacy = try JSONDecoder().decode(IconLayer.self, from: Data(legacyJSON.utf8))
                try expect(decodedLegacy.maskShape == .folderFitted, "Legacy 'Folder Fit' mask did not migrate to .folderFitted")
                try expect(abs(decodedLegacy.imageFolderDepthIntensity - 0.55) < 0.01, "Default depth intensity missing on legacy decode")
                try expect(decodedLegacy.imageShowTabCrease == true, "Default showTabCrease missing on legacy decode")
                try expect(decodedLegacy.imageFinishStyle == .threeD, "Default finishStyle missing on legacy decode")
            })
        ]

        var passed = 0
        var failed = 0
        print("============================================================")
        print("  Folder Studio — Automated Unit & Integration Test Suite")
        print("============================================================")
        for (name, body) in tests {
            do {
                try await body()
                print("  [PASS] \(name)")
                passed += 1
            } catch {
                print("  [FAIL] \(name)\n         \(error)")
                failed += 1
            }
        }
        print("------------------------------------------------------------")
        print("  Summary: \(passed) passed, \(failed) failed out of \(tests.count) suites")
        print("============================================================")
        exit(failed == 0 ? 0 : 1)
    }
}
