import Foundation

public enum IconCollection: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic = "Classic"
    case aesthetic = "Aesthetic"
    case threeD = "3D Folders"
    case minimal = "Minimal"
    case developer = "Developer"
    case professional = "Professional"
    case personal = "Personal"
    case education = "Education"
    case creative = "Creative"
    case gaming = "Gaming"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .classic: return "folder.fill"
        case .aesthetic: return "paintpalette.fill"
        case .threeD: return "cube.fill"
        case .minimal: return "square.on.square"
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .professional: return "briefcase.fill"
        case .personal: return "heart.fill"
        case .education: return "graduationcap.fill"
        case .creative: return "paintbrush.pointed.fill"
        case .gaming: return "gamecontroller.fill"
        }
    }

    public var tagline: String {
        switch self {
        case .classic: return "Timeless macOS colors and tonal variants"
        case .aesthetic: return "Soft pastels, lavender, mint, and serene tones"
        case .threeD: return "Dimensional studio depth, gloss, and soft shadows"
        case .minimal: return "Clean architectural flat, outline, and monochrome styles"
        case .developer: return "Code, Git, terminals, APIs, databases, and stacks"
        case .professional: return "Business, finance, reports, clients, and operations"
        case .personal: return "Photos, music, videos, travel, home, and daily life"
        case .education: return "Books, courses, university, research, and study"
        case .creative: return "Design systems, illustration, photo, video, and art"
        case .gaming: return "Games, saves, achievements, controllers, and worlds"
        }
    }

    public var accentHex: String {
        switch self {
        case .classic: return "#3B82F6"
        case .aesthetic: return "#A78BFA"
        case .threeD: return "#3B28CC"
        case .minimal: return "#111118"
        case .developer: return "#4338CA"
        case .professional: return "#0F172A"
        case .personal: return "#EC4899"
        case .education: return "#D97706"
        case .creative: return "#7C3AED"
        case .gaming: return "#F59E0B"
        }
    }
}

public enum EmblemSpec: Codable, Hashable, Sendable {
    case none
    case svg(collection: String, asset: String)
    case monogram(String)
    case shape(VectorShapeKind)
}

public struct IconItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let collection: IconCollection
    public let folderStyle: FolderChassisStyle
    public let primaryColor: CodableColor
    public let secondaryColor: CodableColor
    public let tabColor: CodableColor
    public let emblem: EmblemSpec
    public let emblemColor: CodableColor
    public let accentBadge: String?
    public let badgeColor: CodableColor?
    public let tags: [String]
    public let isPro: Bool

    public init(
        id: String,
        title: String,
        collection: IconCollection,
        folderStyle: FolderChassisStyle,
        primaryColor: CodableColor,
        secondaryColor: CodableColor? = nil,
        tabColor: CodableColor? = nil,
        emblem: EmblemSpec = .none,
        emblemColor: CodableColor = .pureWhite,
        accentBadge: String? = nil,
        badgeColor: CodableColor? = nil,
        tags: [String] = [],
        isPro: Bool = false
    ) {
        self.id = id
        self.title = title
        self.collection = collection
        self.folderStyle = folderStyle
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor ?? primaryColor.darkened(by: 0.18)
        self.tabColor = tabColor ?? primaryColor.lightened(by: 0.08)
        self.emblem = emblem
        self.emblemColor = emblemColor
        self.accentBadge = accentBadge
        self.badgeColor = badgeColor
        self.tags = tags
        self.isPro = isPro
    }

    public func toIconDocument() -> IconDocument {
        var layers: [IconLayer] = [
            .defaultBackground(),
            IconLayer(
                name: "Folder Base",
                kind: .folder,
                dropShadow: ShadowEffect(
                    enabled: folderStyle != .flat,
                    color: .richBlack,
                    radius: folderStyle == .threeD ? 22 : 16,
                    offsetX: 0,
                    offsetY: folderStyle == .threeD ? 12 : 8,
                    opacity: folderStyle == .minimal ? 0.12 : 0.24
                ),
                folderStyle: folderStyle,
                folderPrimaryColor: primaryColor,
                folderSecondaryColor: secondaryColor,
                folderTabColor: tabColor
            )
        ]

        switch emblem {
        case .none:
            break
        case let .svg(collection, asset):
            layers.append(
                IconLayer(
                    name: title,
                    kind: .svgIcon,
                    offsetX: 0,
                    offsetY: 28,
                    scale: 0.86,
                    opacity: 0.94,
                    dropShadow: ShadowEffect(
                        enabled: folderStyle == .threeD || folderStyle == .glossy,
                        color: .richBlack,
                        radius: 8,
                        offsetX: 0,
                        offsetY: 4,
                        opacity: 0.22
                    ),
                    svgCollection: collection,
                    svgAssetName: asset,
                    svgTintColor: emblemColor
                )
            )
        case let .monogram(label):
            layers.append(
                IconLayer(
                    name: label,
                    kind: .text,
                    offsetX: 0,
                    offsetY: 32,
                    scale: 1.0,
                    opacity: 0.96,
                    dropShadow: ShadowEffect(
                        enabled: true,
                        color: .richBlack,
                        radius: 6,
                        offsetX: 0,
                        offsetY: 3,
                        opacity: 0.20
                    ),
                    text: label,
                    fontFamily: "SF Pro Rounded",
                    fontSize: label.count <= 2 ? 112 : (label.count == 3 ? 88 : 66),
                    fontWeight: .heavy,
                    textColor: emblemColor,
                    textAlignment: .center
                )
            )
        case let .shape(kind):
            layers.append(
                IconLayer(
                    name: kind.rawValue,
                    kind: .shape,
                    offsetX: 0,
                    offsetY: 28,
                    scale: 0.72,
                    opacity: 0.92,
                    shapeKind: kind,
                    shapeFillColor: emblemColor
                )
            )
        }

        if let badge = accentBadge, !badge.isEmpty {
            layers.append(
                IconLayer(
                    name: "Tag Badge",
                    kind: .badge,
                    offsetX: 118,
                    offsetY: 112,
                    scale: 0.92,
                    dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 10, offsetX: 0, offsetY: 4, opacity: 0.24),
                    badgeText: badge,
                    badgeBackgroundColor: badgeColor ?? .warmAmber,
                    badgeTextColor: .richBlack
                )
            )
        }

        return IconDocument(
            name: title,
            sourceKind: .library,
            layers: layers
        )
    }
}
