import Foundation
import Observation
import SwiftData

/// Persisted record of a user-selected macOS folder managed in Folder Studio.
public final class FolderItem: PersistentModel, Observable, @unchecked Sendable {
    public typealias Root = FolderItem
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    internal var _$backingData: any SwiftData.BackingData<FolderItem> = FolderItem.createBackingData()

    public var persistentBackingData: any SwiftData.BackingData<FolderItem> {
        get { _$backingData }
        set { _$backingData = newValue }
    }

    public static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        [
            .init(name: "folderID", keypath: \FolderItem.folderID, defaultValue: UUID()),
            .init(name: "folderName", keypath: \FolderItem.folderName, defaultValue: ""),
            .init(name: "folderPath", keypath: \FolderItem.folderPath, defaultValue: ""),
            .init(name: "bookmarkData", keypath: \FolderItem.bookmarkData, defaultValue: nil),
            .init(name: "lastCustomizedAt", keypath: \FolderItem.lastCustomizedAt, defaultValue: Date()),
            .init(name: "appliedSourceKind", keypath: \FolderItem.appliedSourceKind, defaultValue: IconSourceKind.library.rawValue),
            .init(name: "appliedIconTitle", keypath: \FolderItem.appliedIconTitle, defaultValue: ""),
            .init(name: "appliedPreviewPNG", keypath: \FolderItem.appliedPreviewPNG, defaultValue: nil),
            .init(name: "isCustomized", keypath: \FolderItem.isCustomized, defaultValue: false),
            .init(name: "isFavorite", keypath: \FolderItem.isFavorite, defaultValue: false)
        ]
    }

    public var folderID: UUID {
        get {
            _$observationRegistrar.access(self, keyPath: \.folderID)
            return self.getValue(forKey: \.folderID)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.folderID) {
                self.setValue(forKey: \.folderID, to: newValue)
            }
        }
    }

    public var folderName: String {
        get {
            _$observationRegistrar.access(self, keyPath: \.folderName)
            return self.getValue(forKey: \.folderName)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.folderName) {
                self.setValue(forKey: \.folderName, to: newValue)
            }
        }
    }

    public var folderPath: String {
        get {
            _$observationRegistrar.access(self, keyPath: \.folderPath)
            return self.getValue(forKey: \.folderPath)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.folderPath) {
                self.setValue(forKey: \.folderPath, to: newValue)
            }
        }
    }

    public var bookmarkData: Data? {
        get {
            _$observationRegistrar.access(self, keyPath: \.bookmarkData)
            return self.getValue(forKey: \.bookmarkData)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.bookmarkData) {
                self.setValue(forKey: \.bookmarkData, to: newValue)
            }
        }
    }

    public var lastCustomizedAt: Date {
        get {
            _$observationRegistrar.access(self, keyPath: \.lastCustomizedAt)
            return self.getValue(forKey: \.lastCustomizedAt)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.lastCustomizedAt) {
                self.setValue(forKey: \.lastCustomizedAt, to: newValue)
            }
        }
    }

    public var appliedSourceKind: String {
        get {
            _$observationRegistrar.access(self, keyPath: \.appliedSourceKind)
            return self.getValue(forKey: \.appliedSourceKind)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.appliedSourceKind) {
                self.setValue(forKey: \.appliedSourceKind, to: newValue)
            }
        }
    }

    public var appliedIconTitle: String {
        get {
            _$observationRegistrar.access(self, keyPath: \.appliedIconTitle)
            return self.getValue(forKey: \.appliedIconTitle)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.appliedIconTitle) {
                self.setValue(forKey: \.appliedIconTitle, to: newValue)
            }
        }
    }

    public var appliedPreviewPNG: Data? {
        get {
            _$observationRegistrar.access(self, keyPath: \.appliedPreviewPNG)
            return self.getValue(forKey: \.appliedPreviewPNG)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.appliedPreviewPNG) {
                self.setValue(forKey: \.appliedPreviewPNG, to: newValue)
            }
        }
    }

    public var isCustomized: Bool {
        get {
            _$observationRegistrar.access(self, keyPath: \.isCustomized)
            return self.getValue(forKey: \.isCustomized)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.isCustomized) {
                self.setValue(forKey: \.isCustomized, to: newValue)
            }
        }
    }

    public var isFavorite: Bool {
        get {
            _$observationRegistrar.access(self, keyPath: \.isFavorite)
            return self.getValue(forKey: \.isFavorite)
        }
        set {
            _$observationRegistrar.withMutation(of: self, keyPath: \.isFavorite) {
                self.setValue(forKey: \.isFavorite, to: newValue)
            }
        }
    }

    public init(backingData: any SwiftData.BackingData<FolderItem>) {
        self._$backingData = backingData
    }

    public init(
        folderID: UUID = UUID(),
        folderName: String,
        folderPath: String,
        bookmarkData: Data? = nil,
        lastCustomizedAt: Date = Date(),
        appliedSourceKind: IconSourceKind = .library,
        appliedIconTitle: String = "",
        appliedPreviewPNG: Data? = nil,
        isCustomized: Bool = false,
        isFavorite: Bool = false
    ) {
        self.folderID = folderID
        self.folderName = folderName
        self.folderPath = folderPath
        self.bookmarkData = bookmarkData
        self.lastCustomizedAt = lastCustomizedAt
        self.appliedSourceKind = appliedSourceKind.rawValue
        self.appliedIconTitle = appliedIconTitle
        self.appliedPreviewPNG = appliedPreviewPNG
        self.isCustomized = isCustomized
        self.isFavorite = isFavorite
    }

    public var url: URL {
        URL(fileURLWithPath: folderPath, isDirectory: true)
    }

    public var existsOnDisk: Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: folderPath, isDirectory: &isDir) && isDir.boolValue
    }

    public var displayPath: String {
        (folderPath as NSString).abbreviatingWithTildeInPath
    }
}
