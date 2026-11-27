import AppKit
import Foundation
import Observation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public enum SidebarSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case home = "Home"
    case iconLibrary = "Icon Library"
    case emojiStudio = "Emoji Studio"
    case myDesigns = "My Designs"
    case myImages = "My Images"
    case customCreator = "Custom Creator"
    case myFolders = "My Folders"
    case bulkEditor = "Bulk Editor"
    case favorites = "Favorites"
    case recentlyUsed = "Recently Used"
    case backupRestore = "Backup & Restore"
    case settings = "Settings"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .home: return "square.grid.2x2"
        case .iconLibrary: return "folder.badge.gearshape"
        case .emojiStudio: return "face.smiling"
        case .myDesigns: return "rectangle.stack"
        case .myImages: return "photo.on.rectangle.angled"
        case .customCreator: return "slider.horizontal.below.square.and.square.filled"
        case .myFolders: return "folder"
        case .bulkEditor: return "square.stack.3d.up"
        case .favorites: return "star"
        case .recentlyUsed: return "clock"
        case .backupRestore: return "arrow.uturn.backward.circle"
        case .settings: return "gearshape"
        }
    }

    public var groupTitle: String {
        switch self {
        case .home: return "Overview"
        case .iconLibrary, .emojiStudio, .myImages, .customCreator: return "Create"
        case .myDesigns, .myFolders, .bulkEditor: return "Manage"
        case .favorites, .recentlyUsed: return "Collections"
        case .backupRestore, .settings: return "System"
        }
    }
}

public struct StatusBannerMessage: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable {
        case success
        case error
        case info
    }
    public let id = UUID()
    public let kind: Kind
    public let title: String
    public let detail: String?
    public let canUndo: Bool
}

/// Central @MainActor coordinator injecting all native services, SwiftData persistence, and user preferences.
@Observable
@MainActor
public final class AppState {
    // Services
    public let database: FolderStudioDatabase
    public let modelContext: ModelContext
    public let permissionManager: PermissionManager
    public let folderIconService: FolderIconService
    public let svgService: SVGRenderingService
    public let emojiService: EmojiRenderingService
    public let imageService: ImageProcessingService
    public let iconCatalog: IconCatalogService
    public let emojiCatalog: EmojiCatalogService
    public let updaterService: AppUpdaterService

    // Navigation & Sheets
    public var selectedSection: SidebarSection = .home
    public var selectedStudioEmoji: String = "🚀"
    public var canUndoFolderChange: Bool = false
    public var isCommandPalettePresented: Bool = false
    public var isOpenSourceLicensesPresented: Bool = false
    public var banner: StatusBannerMessage? = nil
    private var bannerDismissTask: Task<Void, Never>? = nil

    // Shared Active Creator Document (allows "Customize in Creator" from any screen or reopening saved design)
    public var activeCreatorDocument: IconDocument = IconDocument(
        name: "Studio Indigo",
        sourceKind: .customCreator,
        layers: [
            .defaultBackground(),
            .defaultFolder(style: .threeD, primary: .deepIndigo),
            IconLayer(
                name: "Sparkles Icon",
                kind: .svgIcon,
                offsetX: 0,
                offsetY: 28,
                scale: 0.85,
                svgCollection: "lucide",
                svgAssetName: "sparkles",
                svgTintColor: .pureWhite
            )
        ]
    )
    public var activeEditingDesignID: UUID? = nil

    // Persisted SwiftData snapshots cached for immediate SwiftUI binding
    public var folders: [FolderItem] = []
    public var designs: [CustomDesign] = []
    public var uploadedImages: [UploadedImageRecord] = []
    public var backups: [BackupRecord] = []
    public var bulkPresets: [BulkPreset] = []
    public var recentActivities: [RecentActivityRecord] = []

    // UserDefaults-backed preferences & quick sets
    private let defaults: UserDefaults

    public var appearance: AppAppearancePreference {
        didSet { defaults.set(appearance.rawValue, forKey: "com.folderstudio.pref.appearance") }
    }
    public var preferredEmojiProvider: EmojiProviderID {
        didSet { defaults.set(preferredEmojiProvider.rawValue, forKey: "com.folderstudio.pref.emojiProvider") }
    }
    public var autoBackupEnabled: Bool {
        didSet { defaults.set(autoBackupEnabled, forKey: "com.folderstudio.pref.autoBackup") }
    }
    public var favoriteLibraryIconIDs: Set<String> {
        didSet { defaults.set(Array(favoriteLibraryIconIDs), forKey: "com.folderstudio.fav.libraryIcons") }
    }
    public var favoriteEmojis: Set<String> {
        didSet { defaults.set(Array(favoriteEmojis), forKey: "com.folderstudio.fav.emojis") }
    }
    public var recentEmojis: [String] {
        didSet { defaults.set(recentEmojis, forKey: "com.folderstudio.recent.emojis") }
    }

    public init(database: FolderStudioDatabase? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let db: FolderStudioDatabase
        if let database {
            db = database
        } else {
            do {
                db = try FolderStudioDatabase()
            } catch {
                // Guaranteed fallback to in-memory store if disk permissions fail unexpectedly
                db = try! FolderStudioDatabase(inMemory: true)
            }
        }
        self.database = db
        self.modelContext = ModelContext(db.container)
        let bookmarkStorage = BookmarkStorage(defaults: defaults)
        self.permissionManager = PermissionManager(bookmarkStorage: bookmarkStorage)
        self.folderIconService = FolderIconService(permissionManager: self.permissionManager)
        self.svgService = SVGRenderingService.shared
        self.emojiService = EmojiRenderingService(svgService: self.svgService)
        self.imageService = ImageProcessingService(database: db, svgService: self.svgService, emojiService: self.emojiService)
        self.iconCatalog = IconCatalogService.shared
        self.emojiCatalog = EmojiCatalogService.shared
        self.updaterService = AppUpdaterService()

        // Default to Pure Apple White light theme per user preference
        let savedAppearance = defaults.string(forKey: "com.folderstudio.pref.appearance")
        self.appearance = AppAppearancePreference(rawValue: savedAppearance ?? "") ?? .light

        let savedEmojiProvider = defaults.string(forKey: "com.folderstudio.pref.emojiProvider")
        self.preferredEmojiProvider = EmojiProviderID(rawValue: savedEmojiProvider ?? "") ?? .appleNative

        self.autoBackupEnabled = defaults.object(forKey: "com.folderstudio.pref.autoBackup") as? Bool ?? true
        self.favoriteLibraryIconIDs = Set(defaults.stringArray(forKey: "com.folderstudio.fav.libraryIcons") ?? ["cls-indigo", "3d-indigo-studio", "dev-code"])
        self.favoriteEmojis = Set(defaults.stringArray(forKey: "com.folderstudio.fav.emojis") ?? ["🚀", "💻", "⭐", "🎨", "📁"])
        self.recentEmojis = defaults.stringArray(forKey: "com.folderstudio.recent.emojis") ?? ["🚀", "💻", "📁", "🎨", "📷", "🎵", "💰", "🎓"]

        reloadAllPersistedData()
    }

    // MARK: - Data Reload

    public func reloadAllPersistedData() {
        folders = (try? modelContext.fetch(FetchDescriptor<FolderItem>(sortBy: [SortDescriptor(\.lastCustomizedAt, order: .reverse)]))) ?? []
        designs = (try? modelContext.fetch(FetchDescriptor<CustomDesign>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))) ?? []
        uploadedImages = (try? modelContext.fetch(FetchDescriptor<UploadedImageRecord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)]))) ?? []
        backups = (try? modelContext.fetch(FetchDescriptor<BackupRecord>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        bulkPresets = (try? modelContext.fetch(FetchDescriptor<BulkPreset>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        recentActivities = (try? modelContext.fetch(FetchDescriptor<RecentActivityRecord>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)]))) ?? []
    }

    private func saveContext() {
        try? modelContext.save()
        reloadAllPersistedData()
    }

    // MARK: - Notifications

    public func showBanner(_ kind: StatusBannerMessage.Kind, title: String, detail: String? = nil, canUndo: Bool = false) {
        bannerDismissTask?.cancel()
        let msg = StatusBannerMessage(kind: kind, title: title, detail: detail, canUndo: canUndo)
        banner = msg
        // Auto-dismiss non-error banners cleanly after a comfortable reading window
        if kind != .error {
            let dismissDelay: UInt64 = canUndo ? 7_500_000_000 : 4_500_000_000
            let expectedID = msg.id
            bannerDismissTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: dismissDelay)
                guard !Task.isCancelled, self?.banner?.id == expectedID else { return }
                self?.banner = nil
            }
        }
    }

    public func dismissBanner() {
        bannerDismissTask?.cancel()
        banner = nil
    }

    // MARK: - Favorites & Recents

    public func toggleFavoriteLibraryIcon(_ id: String) {
        if favoriteLibraryIconIDs.contains(id) {
            favoriteLibraryIconIDs.remove(id)
        } else {
            favoriteLibraryIconIDs.insert(id)
        }
    }

    public func toggleFavoriteEmoji(_ emoji: String) {
        if favoriteEmojis.contains(emoji) {
            favoriteEmojis.remove(emoji)
        } else {
            favoriteEmojis.insert(emoji)
        }
    }

    public func recordEmojiUsed(_ emoji: String) {
        var list = recentEmojis.filter { $0 != emoji }
        list.insert(emoji, at: 0)
        if list.count > 32 { list = Array(list.prefix(32)) }
        recentEmojis = list
    }

    public func recordActivity(kind: String, referenceID: String, title: String, subtitle: String, previewPNG: Data?) {
        let entry = RecentActivityRecord(
            kind: kind,
            referenceID: referenceID,
            title: title,
            subtitle: subtitle,
            previewPNG: previewPNG
        )
        modelContext.insert(entry)
        // Trim to last 80 records
        let existing = (try? modelContext.fetch(FetchDescriptor<RecentActivityRecord>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)]))) ?? []
        if existing.count > 80 {
            for old in existing.dropFirst(80) {
                modelContext.delete(old)
            }
        }
        saveContext()
    }

    // MARK: - Apply & Restore Folder Icons (Real NSWorkspace Operations)

    /// Opens native NSOpenPanel to select a Mac folder and applies the rendered icon in 1 click.
    public func pickAndApplyIcon(
        image: NSImage,
        title: String,
        source: IconSourceKind,
        referenceID: String = ""
    ) {
        let picked = permissionManager.pickFolders(
            allowsMultiple: false,
            title: "Choose Folder for \"\(title)\"",
            prompt: "Apply Icon"
        )
        guard let targetURL = picked.first else { return }
        applyIcon(image: image, to: targetURL, title: title, source: source, referenceID: referenceID)
    }

    /// Applies an NSImage directly to a known folder URL, creating a backup snapshot & persisting folder history.
    @discardableResult
    public func applyIcon(
        image: NSImage,
        to folderURL: URL,
        title: String,
        source: IconSourceKind,
        referenceID: String = "",
        silent: Bool = false
    ) -> Bool {
        let standardized = folderURL.standardizedFileURL
        let bookmark = permissionManager.bookmarkStorage.createBookmark(for: standardized)
        let previewPNG = FolderIconService.encodeHighResPNG(from: image, dimension: 256)

        do {
            let snapshot = try folderIconService.applyIcon(image, to: standardized, title: title, bookmarkData: bookmark)

            if autoBackupEnabled {
                let backup = BackupRecord(
                    folderName: standardized.lastPathComponent,
                    folderPath: standardized.path,
                    bookmarkData: bookmark,
                    hadCustomIcon: snapshot.hadCustomIcon,
                    originalIconPNG: snapshot.originalIconPNG,
                    appliedIconTitle: title,
                    appliedIconSource: source,
                    appliedIconPNG: previewPNG
                )
                modelContext.insert(backup)
            }

            if let existing = folders.first(where: { $0.folderPath == standardized.path }) {
                existing.folderName = standardized.lastPathComponent
                existing.bookmarkData = bookmark ?? existing.bookmarkData
                existing.lastCustomizedAt = Date()
                existing.appliedSourceKind = source.rawValue
                existing.appliedIconTitle = title
                existing.appliedPreviewPNG = previewPNG
                existing.isCustomized = true
            } else {
                let record = FolderItem(
                    folderName: standardized.lastPathComponent,
                    folderPath: standardized.path,
                    bookmarkData: bookmark,
                    lastCustomizedAt: Date(),
                    appliedSourceKind: source,
                    appliedIconTitle: title,
                    appliedPreviewPNG: previewPNG,
                    isCustomized: true
                )
                modelContext.insert(record)
            }

            let activity = RecentActivityRecord(
                kind: source.rawValue,
                referenceID: referenceID.isEmpty ? title : referenceID,
                title: title,
                subtitle: "Applied to \(standardized.lastPathComponent)",
                previewPNG: previewPNG
            )
            modelContext.insert(activity)
            canUndoFolderChange = !folderIconService.recentUndoActions.isEmpty
            saveContext()

            if !silent {
                showBanner(
                    .success,
                    title: "Applied \"\(title)\" to \(standardized.lastPathComponent)",
                    detail: autoBackupEnabled ? "Original folder icon safely backed up." : nil,
                    canUndo: true
                )
            }
            return true
        } catch {
            if !silent {
                showBanner(.error, title: "Could Not Customize \(standardized.lastPathComponent)", detail: error.localizedDescription)
            }
            return false
        }
    }

    public func addFoldersToWorkspace(_ urls: [URL]) {
        var added = 0
        var skippedProtected = 0
        for raw in urls {
            let url = raw.standardizedFileURL
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else { continue }
            if permissionManager.isProtectedSystemPath(url) {
                skippedProtected += 1
                continue
            }
            guard !folders.contains(where: { $0.folderPath == url.path }) else { continue }
            let bookmark = permissionManager.bookmarkStorage.createBookmark(for: url)
            let isCustom = folderIconService.hasCustomIcon(at: url)
            let liveIcon = folderIconService.currentIcon(for: url, size: CGSize(width: 256, height: 256))
            let png = FolderIconService.encodeHighResPNG(from: liveIcon, dimension: 256)
            let item = FolderItem(
                folderName: url.lastPathComponent,
                folderPath: url.path,
                bookmarkData: bookmark,
                lastCustomizedAt: Date(),
                appliedSourceKind: .library,
                appliedIconTitle: isCustom ? "Existing Custom Icon" : "Default macOS Folder",
                appliedPreviewPNG: png,
                isCustomized: isCustom
            )
            modelContext.insert(item)
            added += 1
        }
        if added > 0 {
            saveContext()
            let suffix = skippedProtected > 0 ? " (\(skippedProtected) protected system folder skipped)" : ""
            showBanner(.info, title: "Added \(added) folder\(added == 1 ? "" : "s") to My Folders\(suffix)")
        } else if skippedProtected > 0 {
            showBanner(.error, title: "Protected System Folder", detail: "Protected macOS system locations cannot be modified by Folder Studio.")
        }
    }

    public func restoreFolder(_ folder: FolderItem) {
        let latestBackup = backups.first { $0.folderPath == folder.folderPath && !$0.isRestored }
        do {
            if let backup = latestBackup {
                try folderIconService.restoreFromBackup(
                    folderURL: folder.url,
                    hadCustomIcon: backup.hadCustomIcon,
                    originalIconPNG: backup.originalIconPNG,
                    bookmarkData: backup.bookmarkData ?? folder.bookmarkData
                )
                backup.restoredAt = Date()
            } else {
                try folderIconService.restoreDefaultIcon(for: folder.url, bookmarkData: folder.bookmarkData)
            }
            let restoredCustom = latestBackup?.hadCustomIcon ?? false
            folder.isCustomized = restoredCustom
            folder.appliedIconTitle = restoredCustom ? "Restored Prior Icon" : "Default macOS Folder"
            folder.appliedPreviewPNG = (restoredCustom ? latestBackup?.originalIconPNG : nil) ?? FolderIconService.encodeHighResPNG(
                from: folderIconService.currentIcon(for: folder.url),
                dimension: 256
            )
            folder.lastCustomizedAt = Date()
            saveContext()
            showBanner(.success, title: "Restored original icon for \(folder.folderName)")
        } catch {
            showBanner(.error, title: "Restore Failed for \(folder.folderName)", detail: error.localizedDescription)
        }
    }

    public func restoreBackupRecord(_ backup: BackupRecord, silent: Bool = false) -> Bool {
        let url = URL(fileURLWithPath: backup.folderPath, isDirectory: true)
        do {
            try folderIconService.restoreFromBackup(
                folderURL: url,
                hadCustomIcon: backup.hadCustomIcon,
                originalIconPNG: backup.originalIconPNG,
                bookmarkData: backup.bookmarkData
            )
            backup.restoredAt = Date()
            if let folder = folders.first(where: { $0.folderPath == backup.folderPath }) {
                folder.isCustomized = backup.hadCustomIcon
                folder.appliedIconTitle = backup.hadCustomIcon ? "Restored Prior Icon" : "Default macOS Folder"
                folder.appliedPreviewPNG = backup.originalIconPNG ?? FolderIconService.encodeHighResPNG(
                    from: folderIconService.currentIcon(for: url),
                    dimension: 256
                )
            }
            saveContext()
            if !silent {
                showBanner(.success, title: "Restored \(backup.folderName)")
            }
            return true
        } catch {
            if !silent {
                showBanner(.error, title: "Could Not Restore \(backup.folderName)", detail: error.localizedDescription)
            }
            return false
        }
    }

    public func restoreAllCustomizedFolders() {
        let activeBackups = backups.filter { !$0.isRestored }
        // Deduplicate by folder path taking the oldest unrestored snapshot so we return to true original state
        var earliestByPath: [String: BackupRecord] = [:]
        for record in activeBackups.reversed() {
            if earliestByPath[record.folderPath] == nil {
                earliestByPath[record.folderPath] = record
            }
        }
        var succeeded = 0
        var failed = 0
        for (_, backup) in earliestByPath {
            if restoreBackupRecord(backup, silent: true) {
                succeeded += 1
            } else {
                failed += 1
            }
        }
        // Mark any intermediate backups for succeeded paths as restored
        for record in activeBackups where earliestByPath[record.folderPath]?.isRestored == true {
            record.restoredAt = Date()
        }
        saveContext()
        if failed == 0 {
            showBanner(.success, title: "Restored \(succeeded) folder\(succeeded == 1 ? "" : "s") to original state")
        } else {
            showBanner(.info, title: "Restored \(succeeded) folder\(succeeded == 1 ? "" : "s") (\(failed) unavailable or moved)")
        }
    }

    public func undoLastFolderChange() {
        do {
            if let undone = try folderIconService.undoLastChange() {
                if let folder = folders.first(where: { $0.folderPath == undone.folderURL.path }) {
                    folder.isCustomized = undone.previousHadCustomIcon
                    folder.appliedIconTitle = undone.previousHadCustomIcon ? "Previous Custom Icon" : "Default macOS Folder"
                    folder.appliedPreviewPNG = undone.previousIconPNG
                }
                if let latestBackup = backups.first(where: { $0.folderPath == undone.folderURL.path && !$0.isRestored }) {
                    latestBackup.restoredAt = Date()
                }
                canUndoFolderChange = !folderIconService.recentUndoActions.isEmpty
                saveContext()
                showBanner(.success, title: "Undid change on \(undone.folderName)")
            } else {
                canUndoFolderChange = false
                showBanner(.info, title: "No recent folder changes to undo")
            }
        } catch {
            showBanner(.error, title: "Undo Failed", detail: error.localizedDescription)
        }
    }

    public func removeFolderFromHistory(_ folder: FolderItem) {
        permissionManager.bookmarkStorage.removeBookmark(forPath: folder.folderPath)
        modelContext.delete(folder)
        saveContext()
    }

    // MARK: - Custom Designs & Uploaded Images

    @discardableResult
    public func saveDesign(_ document: IconDocument, existingDesignID: UUID? = nil) -> CustomDesign? {
        let rendered = imageService.renderDocument(document, pixelDimension: 256, useCache: false)
        let png = FolderIconService.encodeHighResPNG(from: rendered, dimension: 256)

        if let id = existingDesignID, let existing = designs.first(where: { $0.designID == id }) {
            existing.updateDocument(document, thumbnailPNG: png)
            existing.lastUsedAt = Date()
            saveContext()
            showBanner(.success, title: "Updated \"\(document.name)\" in My Designs")
            return existing
        } else {
            let created = CustomDesign(
                name: document.name,
                sourceKind: document.sourceKind,
                document: document,
                thumbnailPNG: png
            )
            modelContext.insert(created)
            saveContext()
            showBanner(.success, title: "Saved \"\(document.name)\" to My Designs")
            return created
        }
    }

    public func openDesignInCreator(_ design: CustomDesign) {
        guard let doc = design.decodedDocument() else { return }
        activeCreatorDocument = doc
        activeEditingDesignID = design.designID
        design.lastUsedAt = Date()
        saveContext()
        selectedSection = .customCreator
    }

    public func openDocumentInCreator(_ document: IconDocument) {
        activeCreatorDocument = document
        activeEditingDesignID = nil
        selectedSection = .customCreator
    }

    public func toggleFavoriteDesign(_ design: CustomDesign) {
        design.isFavorite.toggle()
        saveContext()
    }

    public func deleteDesign(_ design: CustomDesign) {
        if activeEditingDesignID == design.designID {
            activeEditingDesignID = nil
        }
        modelContext.delete(design)
        saveContext()
    }

    @discardableResult
    public func importUserImages(from urls: [URL]) -> [UploadedImageRecord] {
        var imported: [UploadedImageRecord] = []
        var firstError: String? = nil

        for url in urls {
            do {
                let res = try imageService.importImage(from: url)
                let rec = UploadedImageRecord(
                    originalFilename: res.originalFilename,
                    relativePath: res.relativePath,
                    fileExtension: res.fileExtension,
                    pixelWidth: res.pixelWidth,
                    pixelHeight: res.pixelHeight,
                    fileSizeBytes: res.fileSizeBytes
                )
                modelContext.insert(rec)
                imported.append(rec)
            } catch {
                if firstError == nil { firstError = error.localizedDescription }
            }
        }
        if !imported.isEmpty {
            saveContext()
            showBanner(
                .success,
                title: "Imported \(imported.count) image\(imported.count == 1 ? "" : "s")",
                detail: "Original files preserved non-destructively."
            )
        } else if let firstError {
            showBanner(.error, title: "Image Import Failed", detail: firstError)
        }
        return imported
    }

    public func deleteUploadedImage(_ record: UploadedImageRecord) {
        // Only remove underlying image file from disk if no saved CustomDesign still references it.
        let isReferencedBySavedDesign = designs.contains { design in
            guard let doc = design.decodedDocument() else { return false }
            return doc.layers.contains { $0.imageRelativePath == record.relativePath || $0.svgCustomRelativePath == record.relativePath }
        }
        if !isReferencedBySavedDesign {
            let url = database.resolveUploadedImageURL(relativePath: record.relativePath)
            try? FileManager.default.removeItem(at: url)
        }
        modelContext.delete(record)
        saveContext()
    }

    /// Re-renders a crisp 512px icon when reusing a recent activity item, falling back to stored thumbnail PNG.
    public func resolveHighResImage(for activity: RecentActivityRecord) -> NSImage? {
        if let libIcon = iconCatalog.icon(withID: activity.referenceID) {
            return imageService.renderLibraryIcon(libIcon, pixelDimension: 512)
        }
        if let uuid = UUID(uuidString: activity.referenceID),
           let design = designs.first(where: { $0.designID == uuid }),
           let doc = design.decodedDocument() {
            return imageService.renderDocument(doc, pixelDimension: 512, useCache: false)
        }
        if let png = activity.previewPNG {
            return NSImage(data: png)
        }
        return nil
    }

    // MARK: - Bulk Presets

    public func saveBulkPreset(name: String, rules: [BulkMappingRule]) {
        let preset = BulkPreset(name: name, rules: rules)
        modelContext.insert(preset)
        saveContext()
        showBanner(.success, title: "Saved bulk preset \"\(name)\"")
    }

    public func deleteBulkPreset(_ preset: BulkPreset) {
        modelContext.delete(preset)
        saveContext()
    }

    // MARK: - Export & Import Configuration Bundle

    public func exportConfigurationBundle() -> Data? {
        let designDocs = designs.compactMap { $0.decodedDocument() }
        let presetDTOs = bulkPresets.map { ExportedConfigurationBundle.PresetDTO(name: $0.name, rules: $0.decodedRules()) }
        let backupDTOs = backups.map {
            ExportedConfigurationBundle.BackupSnapshotDTO(
                folderName: $0.folderName,
                folderPath: $0.folderPath,
                hadCustomIcon: $0.hadCustomIcon,
                originalIconBase64: $0.originalIconPNG?.base64EncodedString(),
                appliedIconTitle: $0.appliedIconTitle,
                appliedIconSource: $0.appliedIconSource,
                appliedIconBase64: $0.appliedIconPNG?.base64EncodedString(),
                createdAt: $0.createdAt
            )
        }
        let bundle = ExportedConfigurationBundle(
            favoriteLibraryIconIDs: Array(favoriteLibraryIconIDs).sorted(),
            favoriteEmojis: Array(favoriteEmojis).sorted(),
            customDesigns: designDocs,
            bulkPresets: presetDTOs,
            backups: backupDTOs
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(bundle)
    }

    public func importConfigurationBundle(from data: Data) throws -> (designs: Int, presets: Int, backups: Int) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let bundle = try decoder.decode(ExportedConfigurationBundle.self, from: data)

        favoriteLibraryIconIDs.formUnion(bundle.favoriteLibraryIconIDs)
        favoriteEmojis.formUnion(bundle.favoriteEmojis)

        var addedDesigns = 0
        for doc in bundle.customDesigns {
            if !designs.contains(where: { $0.designID == doc.id }) {
                let img = imageService.renderDocument(doc, pixelDimension: 256, useCache: false)
                let png = FolderIconService.encodeHighResPNG(from: img, dimension: 256)
                modelContext.insert(CustomDesign(designID: doc.id, name: doc.name, sourceKind: doc.sourceKind, document: doc, thumbnailPNG: png))
                addedDesigns += 1
            }
        }

        var addedPresets = 0
        for p in bundle.bulkPresets {
            if !bulkPresets.contains(where: { $0.name == p.name }) {
                modelContext.insert(BulkPreset(name: p.name, rules: p.rules))
                addedPresets += 1
            }
        }

        var addedBackups = 0
        for b in bundle.backups {
            let exists = backups.contains { $0.folderPath == b.folderPath && abs($0.createdAt.timeIntervalSince(b.createdAt)) < 2 }
            if !exists {
                let rec = BackupRecord(
                    folderName: b.folderName,
                    folderPath: b.folderPath,
                    hadCustomIcon: b.hadCustomIcon,
                    originalIconPNG: b.originalIconBase64.flatMap { Data(base64Encoded: $0) },
                    appliedIconTitle: b.appliedIconTitle,
                    appliedIconSource: IconSourceKind(rawValue: b.appliedIconSource) ?? .library,
                    appliedIconPNG: b.appliedIconBase64.flatMap { Data(base64Encoded: $0) }
                )
                rec.createdAt = b.createdAt
                modelContext.insert(rec)
                addedBackups += 1
            }
        }

        saveContext()
        return (addedDesigns, addedPresets, addedBackups)
    }

    /// Computes 24-slot activity distribution for the Home dashboard chart.
    public func hourlyActivityHistogram() -> [Double] {
        var buckets = Array(repeating: 1.0, count: 24)
        let now = Date()
        for act in recentActivities {
            let hoursAgo = Int(now.timeIntervalSince(act.timestamp) / 3600.0)
            if hoursAgo >= 0 && hoursAgo < 24 {
                buckets[23 - hoursAgo] += 3.0
            }
        }
        // Subtle baseline shape if brand new so chart looks crisp and communicates live activity scale
        if recentActivities.isEmpty {
            return [1, 2, 2, 3, 2, 2, 3, 2, 2, 3, 2, 2, 2, 3, 2, 2, 2, 2, 3, 2, 2, 4, 7, 3]
        }
        return buckets
    }
}
