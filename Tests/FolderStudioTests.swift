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

            ("8. SwiftData Persistence Across Simulated App Restart + Config Export/Import + Licensing", {
                let persistDir = sandbox.appendingPathComponent("db_restart", isDirectory: true)
                let suite = "com.folderstudio.restart.\(UUID().uuidString)"
                let defaults = UserDefaults(suiteName: suite)!

                // Session 1: Create design, preset, and customize folder
                let exportedData: Data
                do {
                    let db1 = try FolderStudioDatabase(baseDirectory: persistDir)
                    let app1 = AppState(database: db1, defaults: defaults)
                    try expect(!app1.licenseManager.isPro, "Fresh install should start on Free tier")
                    try expect(!app1.licenseManager.activateOfflineLicenseKey("INVALID-KEY"), "Invalid key should fail")
                    try expect(app1.licenseManager.activateOfflineLicenseKey("FSPRO-2026-TEST-ABCD"), "Valid offline Pro key should activate")
                    try expect(app1.licenseManager.isPro, "Pro tier should now be active")

                    let customDoc = IconDocument(name: "Persisted Studio Icon", sourceKind: .customCreator, layers: [
                        .defaultBackground(),
                        .defaultFolder(style: .glossy, primary: .warmAmber),
                        IconLayer(name: "Badge", kind: .badge, badgeText: "V1")
                    ])
                    let saved = app1.saveDesign(customDoc)
                    try expect(saved != nil, "Failed to save custom design")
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
                    try expect(app2.licenseManager.isPro, "Pro license did not persist across restart")
                    try expect(app2.designs.contains(where: { $0.name == "Persisted Studio Icon" }), "Saved CustomDesign did not persist across restart")
                    try expect(app2.bulkPresets.contains(where: { $0.name == "Dev Setup" }), "BulkPreset did not persist across restart")
                }

                // Session 3: Clean isolated store importing the exported configuration bundle
                do {
                    let db3 = try FolderStudioDatabase(baseDirectory: sandbox.appendingPathComponent("db_import"))
                    let defaults3 = UserDefaults(suiteName: "com.folderstudio.import.\(UUID().uuidString)")!
                    let app3 = AppState(database: db3, defaults: defaults3)
                    let counts = try app3.importConfigurationBundle(from: exportedData)
                    try expect(counts.designs == 1 && counts.presets == 1, "Imported config counts mismatch: \(counts)")
                    try expect(app3.designs.first?.name == "Persisted Studio Icon", "Imported design missing")
                }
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
