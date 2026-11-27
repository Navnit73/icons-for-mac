import Foundation
import Observation
import SwiftData

/// Persisted user-created custom design (from Custom Creator, Image Importer, or Emoji Studio).
public final class CustomDesign: PersistentModel, Observable, @unchecked Sendable {
    public typealias Root = CustomDesign
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    internal var _$backingData: any SwiftData.BackingData<CustomDesign> = CustomDesign.createBackingData()

    public var persistentBackingData: any SwiftData.BackingData<CustomDesign> {
        get { _$backingData }
        set { _$backingData = newValue }
    }

    public static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        [
            .init(name: "designID", keypath: \CustomDesign.designID, defaultValue: UUID()),
            .init(name: "name", keypath: \CustomDesign.name, defaultValue: "Untitled Design"),
            .init(name: "sourceKind", keypath: \CustomDesign.sourceKind, defaultValue: IconSourceKind.customCreator.rawValue),
            .init(name: "documentJSON", keypath: \CustomDesign.documentJSON, defaultValue: Data()),
            .init(name: "thumbnailPNG", keypath: \CustomDesign.thumbnailPNG, defaultValue: nil),
            .init(name: "isFavorite", keypath: \CustomDesign.isFavorite, defaultValue: false),
            .init(name: "createdAt", keypath: \CustomDesign.createdAt, defaultValue: Date()),
            .init(name: "updatedAt", keypath: \CustomDesign.updatedAt, defaultValue: Date()),
            .init(name: "lastUsedAt", keypath: \CustomDesign.lastUsedAt, defaultValue: nil)
        ]
    }

    public var designID: UUID {
        get { _$observationRegistrar.access(self, keyPath: \.designID); return getValue(forKey: \.designID) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.designID) { setValue(forKey: \.designID, to: newValue) } }
    }

    public var name: String {
        get { _$observationRegistrar.access(self, keyPath: \.name); return getValue(forKey: \.name) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.name) { setValue(forKey: \.name, to: newValue) } }
    }

    public var sourceKind: String {
        get { _$observationRegistrar.access(self, keyPath: \.sourceKind); return getValue(forKey: \.sourceKind) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.sourceKind) { setValue(forKey: \.sourceKind, to: newValue) } }
    }

    public var documentJSON: Data {
        get { _$observationRegistrar.access(self, keyPath: \.documentJSON); return getValue(forKey: \.documentJSON) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.documentJSON) { setValue(forKey: \.documentJSON, to: newValue) } }
    }

    public var thumbnailPNG: Data? {
        get { _$observationRegistrar.access(self, keyPath: \.thumbnailPNG); return getValue(forKey: \.thumbnailPNG) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.thumbnailPNG) { setValue(forKey: \.thumbnailPNG, to: newValue) } }
    }

    public var isFavorite: Bool {
        get { _$observationRegistrar.access(self, keyPath: \.isFavorite); return getValue(forKey: \.isFavorite) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.isFavorite) { setValue(forKey: \.isFavorite, to: newValue) } }
    }

    public var createdAt: Date {
        get { _$observationRegistrar.access(self, keyPath: \.createdAt); return getValue(forKey: \.createdAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.createdAt) { setValue(forKey: \.createdAt, to: newValue) } }
    }

    public var updatedAt: Date {
        get { _$observationRegistrar.access(self, keyPath: \.updatedAt); return getValue(forKey: \.updatedAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.updatedAt) { setValue(forKey: \.updatedAt, to: newValue) } }
    }

    public var lastUsedAt: Date? {
        get { _$observationRegistrar.access(self, keyPath: \.lastUsedAt); return getValue(forKey: \.lastUsedAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.lastUsedAt) { setValue(forKey: \.lastUsedAt, to: newValue) } }
    }

    public init(backingData: any SwiftData.BackingData<CustomDesign>) {
        self._$backingData = backingData
    }

    public init(
        designID: UUID = UUID(),
        name: String,
        sourceKind: IconSourceKind,
        document: IconDocument,
        thumbnailPNG: Data? = nil,
        isFavorite: Bool = false
    ) {
        self.designID = designID
        self.name = name
        self.sourceKind = sourceKind.rawValue
        self.documentJSON = (try? JSONEncoder().encode(document)) ?? Data()
        self.thumbnailPNG = thumbnailPNG
        self.isFavorite = isFavorite
        self.createdAt = Date()
        self.updatedAt = Date()
        self.lastUsedAt = Date()
    }

    public func decodedDocument() -> IconDocument? {
        try? JSONDecoder().decode(IconDocument.self, from: documentJSON)
    }

    public func updateDocument(_ document: IconDocument, thumbnailPNG: Data?) {
        self.name = document.name
        self.documentJSON = (try? JSONEncoder().encode(document)) ?? self.documentJSON
        self.thumbnailPNG = thumbnailPNG
        self.updatedAt = Date()
    }
}

/// Persisted record of a user-uploaded original image stored non-destructively.
public final class UploadedImageRecord: PersistentModel, Observable, @unchecked Sendable {
    public typealias Root = UploadedImageRecord
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    internal var _$backingData: any SwiftData.BackingData<UploadedImageRecord> = UploadedImageRecord.createBackingData()

    public var persistentBackingData: any SwiftData.BackingData<UploadedImageRecord> {
        get { _$backingData }
        set { _$backingData = newValue }
    }

    public static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        [
            .init(name: "imageID", keypath: \UploadedImageRecord.imageID, defaultValue: UUID()),
            .init(name: "originalFilename", keypath: \UploadedImageRecord.originalFilename, defaultValue: ""),
            .init(name: "relativePath", keypath: \UploadedImageRecord.relativePath, defaultValue: ""),
            .init(name: "fileExtension", keypath: \UploadedImageRecord.fileExtension, defaultValue: "png"),
            .init(name: "pixelWidth", keypath: \UploadedImageRecord.pixelWidth, defaultValue: 0),
            .init(name: "pixelHeight", keypath: \UploadedImageRecord.pixelHeight, defaultValue: 0),
            .init(name: "fileSizeBytes", keypath: \UploadedImageRecord.fileSizeBytes, defaultValue: 0),
            .init(name: "addedAt", keypath: \UploadedImageRecord.addedAt, defaultValue: Date()),
            .init(name: "isFavorite", keypath: \UploadedImageRecord.isFavorite, defaultValue: false)
        ]
    }

    public var imageID: UUID {
        get { _$observationRegistrar.access(self, keyPath: \.imageID); return getValue(forKey: \.imageID) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.imageID) { setValue(forKey: \.imageID, to: newValue) } }
    }
    public var originalFilename: String {
        get { _$observationRegistrar.access(self, keyPath: \.originalFilename); return getValue(forKey: \.originalFilename) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.originalFilename) { setValue(forKey: \.originalFilename, to: newValue) } }
    }
    public var relativePath: String {
        get { _$observationRegistrar.access(self, keyPath: \.relativePath); return getValue(forKey: \.relativePath) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.relativePath) { setValue(forKey: \.relativePath, to: newValue) } }
    }
    public var fileExtension: String {
        get { _$observationRegistrar.access(self, keyPath: \.fileExtension); return getValue(forKey: \.fileExtension) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.fileExtension) { setValue(forKey: \.fileExtension, to: newValue) } }
    }
    public var pixelWidth: Int {
        get { _$observationRegistrar.access(self, keyPath: \.pixelWidth); return getValue(forKey: \.pixelWidth) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.pixelWidth) { setValue(forKey: \.pixelWidth, to: newValue) } }
    }
    public var pixelHeight: Int {
        get { _$observationRegistrar.access(self, keyPath: \.pixelHeight); return getValue(forKey: \.pixelHeight) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.pixelHeight) { setValue(forKey: \.pixelHeight, to: newValue) } }
    }
    public var fileSizeBytes: Int {
        get { _$observationRegistrar.access(self, keyPath: \.fileSizeBytes); return getValue(forKey: \.fileSizeBytes) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.fileSizeBytes) { setValue(forKey: \.fileSizeBytes, to: newValue) } }
    }
    public var addedAt: Date {
        get { _$observationRegistrar.access(self, keyPath: \.addedAt); return getValue(forKey: \.addedAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.addedAt) { setValue(forKey: \.addedAt, to: newValue) } }
    }
    public var isFavorite: Bool {
        get { _$observationRegistrar.access(self, keyPath: \.isFavorite); return getValue(forKey: \.isFavorite) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.isFavorite) { setValue(forKey: \.isFavorite, to: newValue) } }
    }

    public init(backingData: any SwiftData.BackingData<UploadedImageRecord>) {
        self._$backingData = backingData
    }

    public init(
        imageID: UUID = UUID(),
        originalFilename: String,
        relativePath: String,
        fileExtension: String,
        pixelWidth: Int,
        pixelHeight: Int,
        fileSizeBytes: Int
    ) {
        self.imageID = imageID
        self.originalFilename = originalFilename
        self.relativePath = relativePath
        self.fileExtension = fileExtension
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.fileSizeBytes = fileSizeBytes
        self.addedAt = Date()
        self.isFavorite = false
    }
}

/// Persisted bulk customization preset (mapping folder-name keywords -> icon IDs).
public final class BulkPreset: PersistentModel, Observable, @unchecked Sendable {
    public typealias Root = BulkPreset
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    internal var _$backingData: any SwiftData.BackingData<BulkPreset> = BulkPreset.createBackingData()

    public var persistentBackingData: any SwiftData.BackingData<BulkPreset> {
        get { _$backingData }
        set { _$backingData = newValue }
    }

    public static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        [
            .init(name: "presetID", keypath: \BulkPreset.presetID, defaultValue: UUID()),
            .init(name: "name", keypath: \BulkPreset.name, defaultValue: "Preset"),
            .init(name: "rulesJSON", keypath: \BulkPreset.rulesJSON, defaultValue: Data()),
            .init(name: "createdAt", keypath: \BulkPreset.createdAt, defaultValue: Date())
        ]
    }

    public var presetID: UUID {
        get { _$observationRegistrar.access(self, keyPath: \.presetID); return getValue(forKey: \.presetID) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.presetID) { setValue(forKey: \.presetID, to: newValue) } }
    }
    public var name: String {
        get { _$observationRegistrar.access(self, keyPath: \.name); return getValue(forKey: \.name) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.name) { setValue(forKey: \.name, to: newValue) } }
    }
    public var rulesJSON: Data {
        get { _$observationRegistrar.access(self, keyPath: \.rulesJSON); return getValue(forKey: \.rulesJSON) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.rulesJSON) { setValue(forKey: \.rulesJSON, to: newValue) } }
    }
    public var createdAt: Date {
        get { _$observationRegistrar.access(self, keyPath: \.createdAt); return getValue(forKey: \.createdAt) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \.createdAt) { setValue(forKey: \.createdAt, to: newValue) } }
    }

    public init(backingData: any SwiftData.BackingData<BulkPreset>) {
        self._$backingData = backingData
    }

    public init(name: String, rules: [BulkMappingRule]) {
        self.presetID = UUID()
        self.name = name
        self.rulesJSON = (try? JSONEncoder().encode(rules)) ?? Data()
        self.createdAt = Date()
    }

    public func decodedRules() -> [BulkMappingRule] {
        (try? JSONDecoder().decode([BulkMappingRule].self, from: rulesJSON)) ?? []
    }
}

public struct BulkMappingRule: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var keyword: String
    public var iconID: String

    public init(id: UUID = UUID(), keyword: String, iconID: String) {
        self.id = id
        self.keyword = keyword
        self.iconID = iconID
    }
}
