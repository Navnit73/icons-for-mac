import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct FolderIconSnapshot: Sendable {
    public let folderURL: URL
    public let hadCustomIcon: Bool
    public let originalIconPNG: Data?
    public let capturedAt: Date

    public init(folderURL: URL, hadCustomIcon: Bool, originalIconPNG: Data?, capturedAt: Date = Date()) {
        self.folderURL = folderURL
        self.hadCustomIcon = hadCustomIcon
        self.originalIconPNG = originalIconPNG
        self.capturedAt = capturedAt
    }
}

public struct FolderUndoAction: Identifiable, Sendable {
    public let id: UUID
    public let folderURL: URL
    public let folderName: String
    public let bookmarkData: Data?
    public let previousHadCustomIcon: Bool
    public let previousIconPNG: Data?
    public let appliedTitle: String
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        folderURL: URL,
        folderName: String,
        bookmarkData: Data? = nil,
        previousHadCustomIcon: Bool,
        previousIconPNG: Data?,
        appliedTitle: String,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.folderURL = folderURL
        self.folderName = folderName
        self.bookmarkData = bookmarkData
        self.previousHadCustomIcon = previousHadCustomIcon
        self.previousIconPNG = previousIconPNG
        self.appliedTitle = appliedTitle
        self.timestamp = timestamp
    }
}

/// Applies, reads, snapshots, and restores native macOS folder icons via NSWorkspace.
public final class FolderIconService: @unchecked Sendable {
    public let permissionManager: PermissionManager
    private var undoStack: [FolderUndoAction] = []
    private let lock = NSLock()

    public init(permissionManager: PermissionManager = PermissionManager()) {
        self.permissionManager = permissionManager
    }

    /// Detects whether a macOS folder currently has a custom icon attached (via Finder's `Icon\r` file or custom resource).
    public func hasCustomIcon(at folderURL: URL) -> Bool {
        let iconFile = folderURL.appendingPathComponent("Icon\r")
        if FileManager.default.fileExists(atPath: iconFile.path) {
            return true
        }
        if let vals = try? folderURL.resourceValues(forKeys: [.customIconKey]), vals.customIcon != nil {
            return true
        }
        return false
    }

    /// Captures a snapshot of a folder's current icon state BEFORE modifying it.
    public func captureSnapshot(for folderURL: URL) -> FolderIconSnapshot {
        let standardized = folderURL.standardizedFileURL
        let custom = hasCustomIcon(at: standardized)
        var pngData: Data? = nil
        if custom {
            let current = NSWorkspace.shared.icon(forFile: standardized.path)
            pngData = Self.encodeHighResPNG(from: current, dimension: 512)
        }
        return FolderIconSnapshot(
            folderURL: standardized,
            hadCustomIcon: custom,
            originalIconPNG: pngData
        )
    }

    /// Returns the live current Finder icon for a folder.
    public func currentIcon(for folderURL: URL, size: CGSize = CGSize(width: 128, height: 128)) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: folderURL.standardizedFileURL.path)
        icon.size = size
        return icon
    }

    /// Applies a custom icon to a macOS folder using `NSWorkspace.shared.setIcon(_:forFile:options:)`.
    /// Validates permissions, captures a pre-change snapshot for Backup & Undo, and packages a multi-resolution NSImage.
    @discardableResult
    public func applyIcon(
        _ image: NSImage,
        to folderURL: URL,
        title: String = "Custom Icon",
        bookmarkData: Data? = nil
    ) throws -> FolderIconSnapshot {
        guard image.size.width > 0, image.size.height > 0, image.cgImage(forProposedRect: nil, context: nil, hints: nil) != nil else {
            throw FolderAccessError.invalidImage
        }

        return try permissionManager.bookmarkStorage.withAccess(to: folderURL, bookmarkData: bookmarkData) { accessibleURL in
            let report = permissionManager.validateFolder(at: accessibleURL)
            if let error = report.error {
                throw error
            }

            let snapshot = captureSnapshot(for: accessibleURL)
            let multiResIcon = Self.makeMultiResolutionIcon(from: image)

            let ok = NSWorkspace.shared.setIcon(multiResIcon, forFile: accessibleURL.path, options: [])
            guard ok else {
                throw FolderAccessError.workspaceApplyFailed(accessibleURL.path)
            }

            // Notify Finder cleanly via NSWorkspace file-change notification (public AppKit API)
            NSWorkspace.shared.noteFileSystemChanged(accessibleURL.path)

            let undo = FolderUndoAction(
                folderURL: accessibleURL,
                folderName: accessibleURL.lastPathComponent,
                bookmarkData: bookmarkData,
                previousHadCustomIcon: snapshot.hadCustomIcon,
                previousIconPNG: snapshot.originalIconPNG,
                appliedTitle: title
            )
            lock.lock()
            undoStack.append(undo)
            if undoStack.count > 50 { undoStack.removeFirst() }
            lock.unlock()

            return snapshot
        }
    }

    /// Restores a folder back to the default macOS system folder icon.
    public func restoreDefaultIcon(for folderURL: URL, bookmarkData: Data? = nil) throws {
        try permissionManager.bookmarkStorage.withAccess(to: folderURL, bookmarkData: bookmarkData) { accessibleURL in
            let report = permissionManager.validateFolder(at: accessibleURL)
            if let error = report.error {
                throw error
            }
            let ok = NSWorkspace.shared.setIcon(nil, forFile: accessibleURL.path, options: [])
            guard ok else {
                throw FolderAccessError.workspaceApplyFailed(accessibleURL.path)
            }
            NSWorkspace.shared.noteFileSystemChanged(accessibleURL.path)
        }
    }

    /// Restores a folder to its exact pre-modification state (either restoring a previously saved custom icon
    /// or clearing to the default macOS folder icon).
    public func restoreFromBackup(
        folderURL: URL,
        hadCustomIcon: Bool,
        originalIconPNG: Data?,
        bookmarkData: Data? = nil
    ) throws {
        if hadCustomIcon, let data = originalIconPNG, let originalImage = NSImage(data: data) {
            try permissionManager.bookmarkStorage.withAccess(to: folderURL, bookmarkData: bookmarkData) { accessibleURL in
                let report = permissionManager.validateFolder(at: accessibleURL)
                if let error = report.error { throw error }
                let multi = Self.makeMultiResolutionIcon(from: originalImage)
                let ok = NSWorkspace.shared.setIcon(multi, forFile: accessibleURL.path, options: [])
                guard ok else { throw FolderAccessError.workspaceApplyFailed(accessibleURL.path) }
                NSWorkspace.shared.noteFileSystemChanged(accessibleURL.path)
            }
        } else {
            try restoreDefaultIcon(for: folderURL, bookmarkData: bookmarkData)
        }
    }

    public var recentUndoActions: [FolderUndoAction] {
        lock.lock()
        defer { lock.unlock() }
        return undoStack.reversed()
    }

    @discardableResult
    public func undoLastChange() throws -> FolderUndoAction? {
        lock.lock()
        guard let last = undoStack.popLast() else {
            lock.unlock()
            return nil
        }
        lock.unlock()

        try restoreFromBackup(
            folderURL: last.folderURL,
            hadCustomIcon: last.previousHadCustomIcon,
            originalIconPNG: last.previousIconPNG,
            bookmarkData: last.bookmarkData
        )
        return last
    }

    /// Creates a crisp multi-resolution NSImage (1024 Retina, 512, 256, 128, 64, 32) so Finder renders sharply at every scale.
    public static func makeMultiResolutionIcon(from source: NSImage) -> NSImage {
        let output = NSImage(size: NSSize(width: 512, height: 512))
        let specs: [(pixels: Int, points: CGFloat)] = [
            (1024, 512),
            (512, 512),
            (256, 256),
            (128, 128),
            (64, 64),
            (32, 32)
        ]
        for spec in specs {
            if let cg = renderThreadSafeCGImage(from: source, pixels: spec.pixels) {
                let rep = NSBitmapImageRep(cgImage: cg)
                rep.size = NSSize(width: spec.points, height: spec.points)
                output.addRepresentation(rep)
            }
        }
        return output.representations.isEmpty ? source : output
    }

    /// Thread-safe pure Core Graphics PNG encoder (safe to call from background rendering tasks).
    public static func encodeHighResPNG(from image: NSImage, dimension: Int = 512) -> Data? {
        guard let cg = renderThreadSafeCGImage(from: image, pixels: dimension) else { return nil }
        let outData = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(outData as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return outData as Data
    }

    private static func renderThreadSafeCGImage(from source: NSImage, pixels: Int) -> CGImage? {
        guard pixels > 0 else { return nil }
        var proposedRect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
        guard let srcCG = source.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) else {
            return nil
        }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixels,
            height: pixels,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.draw(srcCG, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
        return ctx.makeImage()
    }
}
