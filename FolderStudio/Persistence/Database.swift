import Foundation
import SwiftData

/// Manages local Application Support paths and SwiftData ModelContainer lifecycle.
public final class FolderStudioDatabase: @unchecked Sendable {
    public let container: ModelContainer
    public let baseDirectory: URL
    public let uploadedImagesDirectory: URL
    public let previewCacheDirectory: URL
    public let backupExportDirectory: URL

    public static let schema = Schema([
        FolderItem.self,
        CustomDesign.self,
        UploadedImageRecord.self,
        BulkPreset.self,
        BackupRecord.self,
        RecentActivityRecord.self
    ])

    public init(baseDirectory: URL? = nil, inMemory: Bool = false) throws {
        let fm = FileManager.default
        let resolvedBase: URL
        if let baseDirectory {
            resolvedBase = baseDirectory
        } else {
            let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fm.temporaryDirectory
            resolvedBase = appSupport.appendingPathComponent("FolderStudio", isDirectory: true)
        }

        self.baseDirectory = resolvedBase
        self.uploadedImagesDirectory = resolvedBase.appendingPathComponent("UploadedImages", isDirectory: true)
        self.previewCacheDirectory = resolvedBase.appendingPathComponent("PreviewCache", isDirectory: true)
        self.backupExportDirectory = resolvedBase.appendingPathComponent("Backups", isDirectory: true)

        for dir in [resolvedBase, uploadedImagesDirectory, previewCacheDirectory, backupExportDirectory] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let config: ModelConfiguration
        if inMemory {
            config = ModelConfiguration(schema: Self.schema, isStoredInMemoryOnly: true)
        } else {
            let storeURL = resolvedBase.appendingPathComponent("FolderStudio.store")
            config = ModelConfiguration(schema: Self.schema, url: storeURL)
        }
        self.container = try ModelContainer(for: Self.schema, configurations: [config])
    }

    public func resolveUploadedImageURL(relativePath: String) -> URL {
        uploadedImagesDirectory.appendingPathComponent(relativePath)
    }

    public func cacheDirectorySizeBytes() -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: previewCacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    public func clearPreviewDiskCache() {
        let fm = FileManager.default
        if let contents = try? fm.contentsOfDirectory(at: previewCacheDirectory, includingPropertiesForKeys: nil) {
            for url in contents {
                try? fm.removeItem(at: url)
            }
        }
    }
}
