import AppKit
import Foundation
import UniformTypeIdentifiers

public enum FolderAccessError: LocalizedError, Equatable, Sendable {
    case folderNotFound(String)
    case notADirectory(String)
    case protectedSystemLocation(String)
    case readOnlyVolume(String)
    case permissionDenied(String)
    case volumeUnavailable(String)
    case invalidImage
    case workspaceApplyFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .folderNotFound(path):
            return "The folder at \"\(path)\" could not be found. It may have been moved, renamed, or deleted."
        case let .notADirectory(path):
            return "\"\(path)\" is a file, not a folder. Please select a macOS folder."
        case let .protectedSystemLocation(path):
            return "\"\(path)\" is a protected macOS system folder and cannot be modified by Folder Studio."
        case let .readOnlyVolume(path):
            return "The volume containing \"\(path)\" is read-only. Custom icons cannot be written to read-only drives or disk images."
        case let .permissionDenied(path):
            return "macOS denied write access to \"\(path)\". Check folder permissions in Finder (Get Info → Sharing & Permissions) or select a writable folder."
        case let .volumeUnavailable(path):
            return "The external drive or volume for \"\(path)\" is currently disconnected or unavailable."
        case .invalidImage:
            return "The generated icon image is empty or invalid."
        case let .workspaceApplyFailed(path):
            return "macOS could not write the custom icon to \"\(path)\". Verify the folder is writable and not locked."
        }
    }
}

public struct FolderValidationReport: Equatable, Sendable {
    public let url: URL
    public let isWritable: Bool
    public let isExternalVolume: Bool
    public let isReadOnlyVolume: Bool
    public let isProtectedSystemPath: Bool
    public let error: FolderAccessError?

    public var statusBadge: String {
        if let error {
            switch error {
            case .protectedSystemLocation: return "Protected"
            case .readOnlyVolume: return "Read-Only"
            case .volumeUnavailable: return "Offline Drive"
            case .folderNotFound: return "Missing"
            case .permissionDenied: return "No Permission"
            default: return "Unavailable"
            }
        }
        return isExternalVolume ? "External (Writable)" : "Writable"
    }
}

/// Validates target folders, enforces safety boundaries, and wraps native NSOpenPanel pickers.
public final class PermissionManager: @unchecked Sendable {
    public let bookmarkStorage: BookmarkStorage

    private static let protectedPrefixes: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/private/var/db",
        "/private/etc",
        "/Library/Apple",
        "/Library/SystemExtensions",
        "/dev",
        "/cores"
    ]

    private static let protectedExactPaths: Set<String> = [
        "/",
        "/System",
        "/Library",
        "/Applications",
        "/Users",
        "/Volumes",
        "/private",
        "/private/var",
        "/private/tmp"
    ]

    public init(bookmarkStorage: BookmarkStorage = BookmarkStorage()) {
        self.bookmarkStorage = bookmarkStorage
    }

    public func isProtectedSystemPath(_ url: URL) -> Bool {
        let standardized = url.standardizedFileURL.path
        if Self.protectedExactPaths.contains(standardized) {
            return true
        }
        for prefix in Self.protectedPrefixes {
            if standardized == prefix || standardized.hasPrefix(prefix + "/") {
                return true
            }
        }
        // Protect root of mounted volumes like /Volumes/MyDrive
        if standardized.hasPrefix("/Volumes/") {
            let components = standardized.split(separator: "/")
            if components.count <= 2 {
                return true
            }
        }
        return false
    }

    public func validateFolder(at url: URL) -> FolderValidationReport {
        let standardized = url.standardizedFileURL
        let path = standardized.path
        let fm = FileManager.default

        if isProtectedSystemPath(standardized) {
            return FolderValidationReport(
                url: standardized,
                isWritable: false,
                isExternalVolume: path.hasPrefix("/Volumes/"),
                isReadOnlyVolume: false,
                isProtectedSystemPath: true,
                error: .protectedSystemLocation(path)
            )
        }

        // Detect disconnected external volumes cleanly
        if path.hasPrefix("/Volumes/") {
            let parts = path.split(separator: "/")
            if parts.count >= 2 {
                let mountRoot = "/Volumes/\(parts[1])"
                if !fm.fileExists(atPath: mountRoot) {
                    return FolderValidationReport(
                        url: standardized,
                        isWritable: false,
                        isExternalVolume: true,
                        isReadOnlyVolume: false,
                        isProtectedSystemPath: false,
                        error: .volumeUnavailable(path)
                    )
                }
            }
        }

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else {
            return FolderValidationReport(
                url: standardized,
                isWritable: false,
                isExternalVolume: path.hasPrefix("/Volumes/"),
                isReadOnlyVolume: false,
                isProtectedSystemPath: false,
                error: .folderNotFound(path)
            )
        }

        guard isDir.boolValue else {
            return FolderValidationReport(
                url: standardized,
                isWritable: false,
                isExternalVolume: false,
                isReadOnlyVolume: false,
                isProtectedSystemPath: false,
                error: .notADirectory(path)
            )
        }

        let values = try? standardized.resourceValues(forKeys: [
            .volumeIsReadOnlyKey,
            .volumeIsInternalKey,
            .volumeIsRemovableKey,
            .isUserImmutableKey
        ])
        let isReadOnlyVolume = values?.volumeIsReadOnly ?? false
        let isExternal = (values?.volumeIsInternal == false) || (values?.volumeIsRemovable == true) || path.hasPrefix("/Volumes/")
        let isLocked = values?.isUserImmutable ?? false

        if isReadOnlyVolume {
            return FolderValidationReport(
                url: standardized,
                isWritable: false,
                isExternalVolume: isExternal,
                isReadOnlyVolume: true,
                isProtectedSystemPath: false,
                error: .readOnlyVolume(path)
            )
        }

        if isLocked || !fm.isWritableFile(atPath: path) {
            return FolderValidationReport(
                url: standardized,
                isWritable: false,
                isExternalVolume: isExternal,
                isReadOnlyVolume: false,
                isProtectedSystemPath: false,
                error: .permissionDenied(path)
            )
        }

        return FolderValidationReport(
            url: standardized,
            isWritable: true,
            isExternalVolume: isExternal,
            isReadOnlyVolume: false,
            isProtectedSystemPath: false,
            error: nil
        )
    }

    @MainActor
    public func pickFolders(
        allowsMultiple: Bool = false,
        title: String = "Select Folder",
        prompt: String = "Select"
    ) -> [URL] {
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = prompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = allowsMultiple
        panel.canCreateDirectories = true
        panel.resolvesAliases = true

        guard panel.runModal() == .OK else { return [] }
        for url in panel.urls {
            _ = bookmarkStorage.createBookmark(for: url)
        }
        return panel.urls
    }

    @MainActor
    public func pickImageFiles(allowsMultiple: Bool = false) -> [URL] {
        let panel = NSOpenPanel()
        panel.title = "Import Image"
        panel.prompt = "Import"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = allowsMultiple
        var types: [UTType] = [.png, .jpeg, .heic, .tiff, .svg]
        if let webp = UTType(filenameExtension: "webp") {
            types.append(webp)
        }
        panel.allowedContentTypes = types
        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }

    @MainActor
    public func pickConfigurationImportFile() -> URL? {
        let panel = NSOpenPanel()
        panel.title = "Import Folder Studio Configuration"
        panel.prompt = "Import"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        return panel.runModal() == .OK ? panel.url : nil
    }

    @MainActor
    public func pickExportDestination(defaultName: String, contentType: UTType) -> URL? {
        let panel = NSSavePanel()
        panel.title = "Export"
        panel.nameFieldStringValue = defaultName
        panel.allowedContentTypes = [contentType]
        panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
    }
}
