import Foundation
import Observation
import SwiftData

/// Persisted snapshot of a folder's original icon state captured before Folder Studio modifies it.
public final class BackupRecord: PersistentModel, Observable, @unchecked Sendable {
    public typealias Root = BackupRecord
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    internal var _$backingData: any SwiftData.BackingData<BackupRecord> = BackupRecord.createBackingData()

    public var persistentBackingData: any SwiftData.BackingData<BackupRecord> {
        get { _$backingData }
        set { _$backingData = newValue }
    }

    public static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        [
            .init(name: "backupID", keypath: \BackupRecord.backupID, defaultValue: UUID()),
            .init(name: "folderName", keypath: \BackupRecord.folderName, defaultValue: ""),
            .init(name: "folderPath", keypath: \BackupRecord.folderPath, defaultValue: ""),
            .init(name: "bookmarkData", keypath: \BackupRecord.bookmarkData, defaultValue: nil),
            .init(name: "hadCustomIcon", keypath: \BackupRecord.hadCustomIcon, defaultValue: false),
            .init(name: "originalIconPNG", keypath: \BackupRecord.originalIconPNG, defaultValue: nil),
            .init(name: "appliedIconTitle", keypath: \BackupRecord.appliedIconTitle, defaultValue: ""),
            .init(name: "appliedIconSource", keypath: \BackupRecord.appliedIconSource, defaultValue: ""),
            .init(name: "appliedIconPNG", keypath: \BackupRecord.appliedIconPNG, defaultValue: nil),
            .init(name: "createdAt", keypath: \BackupRecord.createdAt, defaultValue: Date()),
            .init(name: "restoredAt", keypath: \BackupRecord.restoredAt, defaultValue: nil)
        ]
    }

    public var backupID: UUID {
        get { _$observationRegistrar.access(self, keyPath: \.backupID); return getValue(forKey: \.backupID) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.backupID) { setValue(forKey: \.backupID, to: newValue) } }
    }
    public var folderName: String {
        get { _$observationRegistrar.access(self, keyPath: \.folderName); return getValue(forKey: \.folderName) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.folderName) { setValue(forKey: \.folderName, to: newValue) } }
    }
    public var folderPath: String {
        get { _$observationRegistrar.access(self, keyPath: \.folderPath); return getValue(forKey: \.folderPath) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.folderPath) { setValue(forKey: \.folderPath, to: newValue) } }
    }
    public var bookmarkData: Data? {
        get { _$observationRegistrar.access(self, keyPath: \.bookmarkData); return getValue(forKey: \.bookmarkData) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.bookmarkData) { setValue(forKey: \.bookmarkData, to: newValue) } }
    }
    public var hadCustomIcon: Bool {
        get { _$observationRegistrar.access(self, keyPath: \.hadCustomIcon); return getValue(forKey: \.hadCustomIcon) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.hadCustomIcon) { setValue(forKey: \.hadCustomIcon, to: newValue) } }
    }
    public var originalIconPNG: Data? {
        get { _$observationRegistrar.access(self, keyPath: \.originalIconPNG); return getValue(forKey: \.originalIconPNG) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.originalIconPNG) { setValue(forKey: \.originalIconPNG, to: newValue) } }
    }
    public var appliedIconTitle: String {
        get { _$observationRegistrar.access(self, keyPath: \.appliedIconTitle); return getValue(forKey: \.appliedIconTitle) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.appliedIconTitle) { setValue(forKey: \.appliedIconTitle, to: newValue) } }
    }
    public var appliedIconSource: String {
        get { _$observationRegistrar.access(self, keyPath: \.appliedIconSource); return getValue(forKey: \.appliedIconSource) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.appliedIconSource) { setValue(forKey: \.appliedIconSource, to: newValue) } }
    }
    public var appliedIconPNG: Data? {
        get { _$observationRegistrar.access(self, keyPath: \.appliedIconPNG); return getValue(forKey: \.appliedIconPNG) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.appliedIconPNG) { setValue(forKey: \.appliedIconPNG, to: newValue) } }
    }
    public var createdAt: Date {
        get { _$observationRegistrar.access(self, keyPath: \.createdAt); return getValue(forKey: \.createdAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.createdAt) { setValue(forKey: \.createdAt, to: newValue) } }
    }
    public var restoredAt: Date? {
        get { _$observationRegistrar.access(self, keyPath: \.restoredAt); return getValue(forKey: \.restoredAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.restoredAt) { setValue(forKey: \.restoredAt, to: newValue) } }
    }

    public init(backingData: any SwiftData.BackingData<BackupRecord>) {
        self._$backingData = backingData
    }

    public init(
        backupID: UUID = UUID(),
        folderName: String,
        folderPath: String,
        bookmarkData: Data? = nil,
        hadCustomIcon: Bool,
        originalIconPNG: Data? = nil,
        appliedIconTitle: String,
        appliedIconSource: IconSourceKind,
        appliedIconPNG: Data? = nil
    ) {
        self.backupID = backupID
        self.folderName = folderName
        self.folderPath = folderPath
        self.bookmarkData = bookmarkData
        self.hadCustomIcon = hadCustomIcon
        self.originalIconPNG = originalIconPNG
        self.appliedIconTitle = appliedIconTitle
        self.appliedIconSource = appliedIconSource.rawValue
        self.appliedIconPNG = appliedIconPNG
        self.createdAt = Date()
        self.restoredAt = nil
    }

    public var isRestored: Bool { restoredAt != nil }

    public var folderExists: Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: folderPath, isDirectory: &isDir) && isDir.boolValue
    }

    public var displayPath: String {
        (folderPath as NSString).abbreviatingWithTildeInPath
    }
}

/// Persisted record of recently used icons, emojis, or designs.
public final class RecentActivityRecord: PersistentModel, Observable, @unchecked Sendable {
    public typealias Root = RecentActivityRecord
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    internal var _$backingData: any SwiftData.BackingData<RecentActivityRecord> = RecentActivityRecord.createBackingData()

    public var persistentBackingData: any SwiftData.BackingData<RecentActivityRecord> {
        get { _$backingData }
        set { _$backingData = newValue }
    }

    public static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        [
            .init(name: "activityID", keypath: \RecentActivityRecord.activityID, defaultValue: UUID()),
            .init(name: "kind", keypath: \RecentActivityRecord.kind, defaultValue: "library"),
            .init(name: "referenceID", keypath: \RecentActivityRecord.referenceID, defaultValue: ""),
            .init(name: "title", keypath: \RecentActivityRecord.title, defaultValue: ""),
            .init(name: "subtitle", keypath: \RecentActivityRecord.subtitle, defaultValue: ""),
            .init(name: "previewPNG", keypath: \RecentActivityRecord.previewPNG, defaultValue: nil),
            .init(name: "timestamp", keypath: \RecentActivityRecord.timestamp, defaultValue: Date())
        ]
    }

    public var activityID: UUID {
        get { _$observationRegistrar.access(self, keyPath: \.activityID); return getValue(forKey: \.activityID) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.activityID) { setValue(forKey: \.activityID, to: newValue) } }
    }
    public var kind: String {
        get { _$observationRegistrar.access(self, keyPath: \.kind); return getValue(forKey: \.kind) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.kind) { setValue(forKey: \.kind, to: newValue) } }
    }
    public var referenceID: String {
        get { _$observationRegistrar.access(self, keyPath: \.referenceID); return getValue(forKey: \.referenceID) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.referenceID) { setValue(forKey: \.referenceID, to: newValue) } }
    }
    public var title: String {
        get { _$observationRegistrar.access(self, keyPath: \.title); return getValue(forKey: \.title) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.title) { setValue(forKey: \.title, to: newValue) } }
    }
    public var subtitle: String {
        get { _$observationRegistrar.access(self, keyPath: \.subtitle); return getValue(forKey: \.subtitle) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.subtitle) { setValue(forKey: \.subtitle, to: newValue) } }
    }
    public var previewPNG: Data? {
        get { _$observationRegistrar.access(self, keyPath: \.previewPNG); return getValue(forKey: \.previewPNG) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.previewPNG) { setValue(forKey: \.previewPNG, to: newValue) } }
    }
    public var timestamp: Date {
        get { _$observationRegistrar.access(self, keyPath: \.timestamp); return getValue(forKey: \.timestamp) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.timestamp) { setValue(forKey: \.timestamp, to: newValue) } }
    }

    public init(backingData: any SwiftData.BackingData<RecentActivityRecord>) {
        self._$backingData = backingData
    }

    public init(
        kind: String,
        referenceID: String,
        title: String,
        subtitle: String = "",
        previewPNG: Data? = nil,
        timestamp: Date = Date()
    ) {
        self.activityID = UUID()
        self.kind = kind
        self.referenceID = referenceID
        self.title = title
        self.subtitle = subtitle
        self.previewPNG = previewPNG
        self.timestamp = timestamp
    }
}

/// Exportable configuration bundle for Backup & Restore export/import.
public struct ExportedConfigurationBundle: Codable, Sendable {
    public struct BackupSnapshotDTO: Codable, Sendable {
        public var folderName: String
        public var folderPath: String
        public var hadCustomIcon: Bool
        public var originalIconBase64: String?
        public var appliedIconTitle: String
        public var appliedIconSource: String
        public var appliedIconBase64: String?
        public var createdAt: Date
    }

    public struct PresetDTO: Codable, Sendable {
        public var name: String
        public var rules: [BulkMappingRule]
    }

    public var schemaVersion: Int
    public var exportedAt: Date
    public var appVersion: String
    public var favoriteLibraryIconIDs: [String]
    public var favoriteEmojis: [String]
    public var customDesigns: [IconDocument]
    public var bulkPresets: [PresetDTO]
    public var backups: [BackupSnapshotDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        appVersion: String = "1.0.0",
        favoriteLibraryIconIDs: [String],
        favoriteEmojis: [String],
        customDesigns: [IconDocument],
        bulkPresets: [PresetDTO],
        backups: [BackupSnapshotDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.favoriteLibraryIconIDs = favoriteLibraryIconIDs
        self.favoriteEmojis = favoriteEmojis
        self.customDesigns = customDesigns
        self.bulkPresets = bulkPresets
        self.backups = backups
    }
}
