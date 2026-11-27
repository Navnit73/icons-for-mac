import Foundation

public enum FolderChassisStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic = "Classic macOS"
    case rounded = "Rounded"
    case flat = "Flat"
    case threeD = "3D Studio"
    case minimal = "Minimal"
    case glossy = "Glossy"
    case none = "No Folder"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .classic: return "Classic"
        case .rounded: return "Rounded"
        case .flat: return "Flat"
        case .threeD: return "3D"
        case .minimal: return "Minimal"
        case .glossy: return "Glossy"
        case .none: return "None"
        }
    }

    public var systemImage: String {
        switch self {
        case .classic: return "folder.fill"
        case .rounded: return "folder.badge.plus"
        case .flat: return "rectangle.fill"
        case .threeD: return "cube.fill"
        case .minimal: return "folder"
        case .glossy: return "sparkles"
        case .none: return "square.dashed"
        }
    }
}

public enum PatternKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case dots = "Dots"
    case grid = "Grid"
    case diagonalStripes = "Stripes"
    case rings = "Rings"
    case subtleNoise = "Grain"

    public var id: String { rawValue }
}

public enum BackgroundFillKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case transparent = "Transparent"
    case solid = "Solid"
    case linearGradient = "Linear Gradient"
    case radialGradient = "Radial Gradient"
    case pattern = "Pattern"

    public var id: String { rawValue }
}

public struct BackgroundConfig: Codable, Equatable, Sendable {
    public var fillKind: BackgroundFillKind
    public var primaryColor: CodableColor
    public var secondaryColor: CodableColor
    public var gradientAngle: Double
    public var patternKind: PatternKind
    public var cornerRadius: Double

    public init(
        fillKind: BackgroundFillKind = .transparent,
        primaryColor: CodableColor = .pureWhite,
        secondaryColor: CodableColor = .deepIndigo,
        gradientAngle: Double = 135,
        patternKind: PatternKind = .dots,
        cornerRadius: Double = 96
    ) {
        self.fillKind = fillKind
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor
        self.gradientAngle = gradientAngle
        self.patternKind = patternKind
        self.cornerRadius = cornerRadius
    }
}

public enum ImageMaskShape: String, Codable, CaseIterable, Identifiable, Sendable {
    case fullFolder = "Full Folder"
    case folderFitted = "Front Pocket"
    case roundedSquare = "Rounded"
    case circle = "Circle"
    case square = "Square"
    case none = "Free"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .fullFolder: return "Full Folder"
        case .folderFitted: return "Front Fit"
        case .roundedSquare: return "Rounded"
        case .circle: return "Circle"
        case .square: return "Square"
        case .none: return "Free"
        }
    }

    public var coverageDescription: String {
        switch self {
        case .fullFolder: return "Cover the entire macOS folder silhouette including the top tab"
        case .folderFitted: return "Fill the front pocket edge-to-edge while keeping a colored folder tab"
        case .roundedSquare: return "Inset image inside a rounded card on the folder"
        case .circle: return "Circular photo badge centered on the folder"
        case .square: return "Sharp-edged square photo frame on the folder"
        case .none: return "Unmasked image floating over the folder"
        }
    }

    public var systemImage: String {
        switch self {
        case .fullFolder: return "folder.fill"
        case .folderFitted: return "rectangle.bottomhalf.inset.filled"
        case .roundedSquare: return "square.inset.filled"
        case .circle: return "circle.inset.filled"
        case .square: return "square.fill"
        case .none: return "photo"
        }
    }

    public var coversEntireFolder: Bool {
        self == .fullFolder
    }
}

public enum EmojiBackgroundShape: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "None"
    case circle = "Circle"
    case roundedSquare = "Rounded"
    case squircle = "Squircle"
    case pill = "Badge"

    public var id: String { rawValue }
}

public enum EmojiProviderID: String, Codable, CaseIterable, Identifiable, Sendable {
    case appleNative = "apple_native"
    case twemoji = "twemoji"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appleNative: return "Apple System Emoji"
        case .twemoji: return "Twemoji (Open Source)"
        }
    }

    public var subtitle: String {
        switch self {
        case .appleNative: return "Native macOS emoji rendering"
        case .twemoji: return "Consistent vector artwork (CC BY 4.0)"
        }
    }
}

public enum TextAlignOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case leading = "Left"
    case center = "Center"
    case trailing = "Right"

    public var id: String { rawValue }
}

public enum TextWeightOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case regular = "Regular"
    case medium = "Medium"
    case semibold = "Semibold"
    case bold = "Bold"
    case heavy = "Heavy"

    public var id: String { rawValue }
}

public enum VectorShapeKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case circle = "Circle"
    case roundedRect = "Rounded Box"
    case diamond = "Diamond"
    case star = "Star"
    case hexagon = "Hexagon"
    case pill = "Pill"

    public var id: String { rawValue }
}

public struct ShadowEffect: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var color: CodableColor
    public var radius: Double
    public var offsetX: Double
    public var offsetY: Double
    public var opacity: Double

    public init(
        enabled: Bool = false,
        color: CodableColor = .richBlack,
        radius: Double = 14,
        offsetX: Double = 0,
        offsetY: Double = 8,
        opacity: Double = 0.25
    ) {
        self.enabled = enabled
        self.color = color
        self.radius = radius
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.opacity = opacity
    }
}

public struct BorderEffect: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var color: CodableColor
    public var width: Double

    public init(enabled: Bool = false, color: CodableColor = .deepIndigo, width: Double = 6) {
        self.enabled = enabled
        self.color = color
        self.width = width
    }
}

public struct GlowEffect: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var color: CodableColor
    public var radius: Double
    public var opacity: Double

    public init(enabled: Bool = false, color: CodableColor = .warmAmber, radius: Double = 18, opacity: Double = 0.55) {
        self.enabled = enabled
        self.color = color
        self.radius = radius
        self.opacity = opacity
    }
}

public enum IconLayerKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case background = "Background"
    case folder = "Folder"
    case image = "Image"
    case svgIcon = "SVG Icon"
    case emoji = "Emoji"
    case text = "Text"
    case badge = "Badge"
    case shape = "Illustration"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .background: return "square.grid.2x2"
        case .folder: return "folder.fill"
        case .image: return "photo"
        case .svgIcon: return "sparkles.rectangle.stack"
        case .emoji: return "face.smiling"
        case .text: return "textformat"
        case .badge: return "seal.fill"
        case .shape: return "star.square.on.square"
        }
    }
}

public struct IconLayer: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: IconLayerKind
    public var isVisible: Bool
    public var isLocked: Bool

    // Transform in normalized 512x512 space (center = 0,0)
    public var offsetX: Double
    public var offsetY: Double
    public var scale: Double
    public var rotation: Double
    public var opacity: Double
    public var blurRadius: Double

    // Effects
    public var dropShadow: ShadowEffect
    public var innerShadow: ShadowEffect
    public var border: BorderEffect
    public var glow: GlowEffect

    // Background payload
    public var background: BackgroundConfig

    // Folder payload
    public var folderStyle: FolderChassisStyle
    public var folderPrimaryColor: CodableColor
    public var folderSecondaryColor: CodableColor
    public var folderTabColor: CodableColor

    // Uploaded Image payload (non-destructive reference + adjustments)
    public var imageRelativePath: String?
    public var imageOriginalFilename: String?
    public var removeBackground: Bool
    public var imageCropOffsetX: Double
    public var imageCropOffsetY: Double
    public var imageCropZoom: Double
    public var brightness: Double
    public var contrast: Double
    public var saturation: Double
    public var maskShape: ImageMaskShape
    public var maskCornerRadius: Double
    public var imageFolderDepthIntensity: Double
    public var imageColorTintOpacity: Double
    public var imageColorTint: CodableColor
    public var imageShowTabCrease: Bool
    public var imageFinishStyle: FolderChassisStyle

    // SVG Icon payload
    public var svgCollection: String? // "lucide", "tabler", "phosphor", "custom"
    public var svgAssetName: String?
    public var svgCustomRelativePath: String?
    public var svgTintColor: CodableColor
    public var svgPreserveOriginalColors: Bool

    // Emoji payload
    public var emojiCharacter: String
    public var emojiProvider: EmojiProviderID
    public var emojiBackgroundShape: EmojiBackgroundShape
    public var emojiBackgroundColor: CodableColor

    // Text payload
    public var text: String
    public var fontFamily: String
    public var fontSize: Double
    public var fontWeight: TextWeightOption
    public var textColor: CodableColor
    public var textAlignment: TextAlignOption

    // Badge / Shape payload
    public var shapeKind: VectorShapeKind
    public var shapeFillColor: CodableColor
    public var badgeText: String
    public var badgeBackgroundColor: CodableColor
    public var badgeTextColor: CodableColor

    public init(
        id: UUID = UUID(),
        name: String,
        kind: IconLayerKind,
        isVisible: Bool = true,
        isLocked: Bool = false,
        offsetX: Double = 0,
        offsetY: Double = 0,
        scale: Double = 1.0,
        rotation: Double = 0,
        opacity: Double = 1.0,
        blurRadius: Double = 0,
        dropShadow: ShadowEffect = ShadowEffect(),
        innerShadow: ShadowEffect = ShadowEffect(enabled: false, color: .richBlack, radius: 10, offsetX: 0, offsetY: 3, opacity: 0.25),
        border: BorderEffect = BorderEffect(),
        glow: GlowEffect = GlowEffect(),
        background: BackgroundConfig = BackgroundConfig(),
        folderStyle: FolderChassisStyle = .classic,
        folderPrimaryColor: CodableColor = .deepIndigo,
        folderSecondaryColor: CodableColor = CodableColor(hex: "#2B1C9E"),
        folderTabColor: CodableColor = CodableColor(hex: "#5240E8"),
        imageRelativePath: String? = nil,
        imageOriginalFilename: String? = nil,
        removeBackground: Bool = false,
        imageCropOffsetX: Double = 0,
        imageCropOffsetY: Double = 0,
        imageCropZoom: Double = 1.0,
        brightness: Double = 0,
        contrast: Double = 1.0,
        saturation: Double = 1.0,
        maskShape: ImageMaskShape = .fullFolder,
        maskCornerRadius: Double = 32,
        imageFolderDepthIntensity: Double = 0.55,
        imageColorTintOpacity: Double = 0.0,
        imageColorTint: CodableColor = .deepIndigo,
        imageShowTabCrease: Bool = true,
        imageFinishStyle: FolderChassisStyle = .threeD,
        svgCollection: String? = "lucide",
        svgAssetName: String? = "sparkles",
        svgCustomRelativePath: String? = nil,
        svgTintColor: CodableColor = .pureWhite,
        svgPreserveOriginalColors: Bool = false,
        emojiCharacter: String = "🚀",
        emojiProvider: EmojiProviderID = .appleNative,
        emojiBackgroundShape: EmojiBackgroundShape = .none,
        emojiBackgroundColor: CodableColor = .pureWhite,
        text: String = "DEV",
        fontFamily: String = "SF Pro Rounded",
        fontSize: Double = 72,
        fontWeight: TextWeightOption = .bold,
        textColor: CodableColor = .pureWhite,
        textAlignment: TextAlignOption = .center,
        shapeKind: VectorShapeKind = .roundedRect,
        shapeFillColor: CodableColor = .warmAmber,
        badgeText: String = "NEW",
        badgeBackgroundColor: CodableColor = .warmAmber,
        badgeTextColor: CodableColor = .richBlack
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.isVisible = isVisible
        self.isLocked = isLocked
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.scale = scale
        self.rotation = rotation
        self.opacity = opacity
        self.blurRadius = blurRadius
        self.dropShadow = dropShadow
        self.innerShadow = innerShadow
        self.border = border
        self.glow = glow
        self.background = background
        self.folderStyle = folderStyle
        self.folderPrimaryColor = folderPrimaryColor
        self.folderSecondaryColor = folderSecondaryColor
        self.folderTabColor = folderTabColor
        self.imageRelativePath = imageRelativePath
        self.imageOriginalFilename = imageOriginalFilename
        self.removeBackground = removeBackground
        self.imageCropOffsetX = imageCropOffsetX
        self.imageCropOffsetY = imageCropOffsetY
        self.imageCropZoom = imageCropZoom
        self.brightness = brightness
        self.contrast = contrast
        self.saturation = saturation
        self.maskShape = maskShape
        self.maskCornerRadius = maskCornerRadius
        self.imageFolderDepthIntensity = imageFolderDepthIntensity
        self.imageColorTintOpacity = imageColorTintOpacity
        self.imageColorTint = imageColorTint
        self.imageShowTabCrease = imageShowTabCrease
        self.imageFinishStyle = imageFinishStyle
        self.svgCollection = svgCollection
        self.svgAssetName = svgAssetName
        self.svgCustomRelativePath = svgCustomRelativePath
        self.svgTintColor = svgTintColor
        self.svgPreserveOriginalColors = svgPreserveOriginalColors
        self.emojiCharacter = emojiCharacter
        self.emojiProvider = emojiProvider
        self.emojiBackgroundShape = emojiBackgroundShape
        self.emojiBackgroundColor = emojiBackgroundColor
        self.text = text
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.textColor = textColor
        self.textAlignment = textAlignment
        self.shapeKind = shapeKind
        self.shapeFillColor = shapeFillColor
        self.badgeText = badgeText
        self.badgeBackgroundColor = badgeBackgroundColor
        self.badgeTextColor = badgeTextColor
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        kind = try c.decode(IconLayerKind.self, forKey: .kind)
        isVisible = try c.decodeIfPresent(Bool.self, forKey: .isVisible) ?? true
        isLocked = try c.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        offsetX = try c.decodeIfPresent(Double.self, forKey: .offsetX) ?? 0
        offsetY = try c.decodeIfPresent(Double.self, forKey: .offsetY) ?? 0
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? 1.0
        rotation = try c.decodeIfPresent(Double.self, forKey: .rotation) ?? 0
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        blurRadius = try c.decodeIfPresent(Double.self, forKey: .blurRadius) ?? 0
        dropShadow = try c.decodeIfPresent(ShadowEffect.self, forKey: .dropShadow) ?? ShadowEffect()
        innerShadow = try c.decodeIfPresent(ShadowEffect.self, forKey: .innerShadow) ?? ShadowEffect()
        border = try c.decodeIfPresent(BorderEffect.self, forKey: .border) ?? BorderEffect()
        glow = try c.decodeIfPresent(GlowEffect.self, forKey: .glow) ?? GlowEffect()
        background = try c.decodeIfPresent(BackgroundConfig.self, forKey: .background) ?? BackgroundConfig()
        folderStyle = try c.decodeIfPresent(FolderChassisStyle.self, forKey: .folderStyle) ?? .classic
        folderPrimaryColor = try c.decodeIfPresent(CodableColor.self, forKey: .folderPrimaryColor) ?? .deepIndigo
        folderSecondaryColor = try c.decodeIfPresent(CodableColor.self, forKey: .folderSecondaryColor) ?? CodableColor(hex: "#2B1C9E")
        folderTabColor = try c.decodeIfPresent(CodableColor.self, forKey: .folderTabColor) ?? CodableColor(hex: "#5240E8")
        imageRelativePath = try c.decodeIfPresent(String.self, forKey: .imageRelativePath)
        imageOriginalFilename = try c.decodeIfPresent(String.self, forKey: .imageOriginalFilename)
        removeBackground = try c.decodeIfPresent(Bool.self, forKey: .removeBackground) ?? false
        imageCropOffsetX = try c.decodeIfPresent(Double.self, forKey: .imageCropOffsetX) ?? 0
        imageCropOffsetY = try c.decodeIfPresent(Double.self, forKey: .imageCropOffsetY) ?? 0
        imageCropZoom = try c.decodeIfPresent(Double.self, forKey: .imageCropZoom) ?? 1.0
        brightness = try c.decodeIfPresent(Double.self, forKey: .brightness) ?? 0
        contrast = try c.decodeIfPresent(Double.self, forKey: .contrast) ?? 1.0
        saturation = try c.decodeIfPresent(Double.self, forKey: .saturation) ?? 1.0
        if let rawMask = try c.decodeIfPresent(String.self, forKey: .maskShape) {
            if let parsed = ImageMaskShape(rawValue: rawMask) {
                maskShape = parsed
            } else if rawMask == "Folder Fit" {
                maskShape = .folderFitted
            } else if rawMask == "None" {
                maskShape = .none
            } else {
                maskShape = .fullFolder
            }
        } else {
            maskShape = .fullFolder
        }
        maskCornerRadius = try c.decodeIfPresent(Double.self, forKey: .maskCornerRadius) ?? 32
        imageFolderDepthIntensity = try c.decodeIfPresent(Double.self, forKey: .imageFolderDepthIntensity) ?? 0.55
        imageColorTintOpacity = try c.decodeIfPresent(Double.self, forKey: .imageColorTintOpacity) ?? 0.0
        imageColorTint = try c.decodeIfPresent(CodableColor.self, forKey: .imageColorTint) ?? .deepIndigo
        imageShowTabCrease = try c.decodeIfPresent(Bool.self, forKey: .imageShowTabCrease) ?? true
        imageFinishStyle = try c.decodeIfPresent(FolderChassisStyle.self, forKey: .imageFinishStyle) ?? .threeD
        svgCollection = try c.decodeIfPresent(String.self, forKey: .svgCollection)
        svgAssetName = try c.decodeIfPresent(String.self, forKey: .svgAssetName)
        svgCustomRelativePath = try c.decodeIfPresent(String.self, forKey: .svgCustomRelativePath)
        svgTintColor = try c.decodeIfPresent(CodableColor.self, forKey: .svgTintColor) ?? .pureWhite
        svgPreserveOriginalColors = try c.decodeIfPresent(Bool.self, forKey: .svgPreserveOriginalColors) ?? false
        emojiCharacter = try c.decodeIfPresent(String.self, forKey: .emojiCharacter) ?? "🚀"
        emojiProvider = try c.decodeIfPresent(EmojiProviderID.self, forKey: .emojiProvider) ?? .appleNative
        emojiBackgroundShape = try c.decodeIfPresent(EmojiBackgroundShape.self, forKey: .emojiBackgroundShape) ?? .none
        emojiBackgroundColor = try c.decodeIfPresent(CodableColor.self, forKey: .emojiBackgroundColor) ?? .pureWhite
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        fontFamily = try c.decodeIfPresent(String.self, forKey: .fontFamily) ?? "SF Pro Rounded"
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? 72
        fontWeight = try c.decodeIfPresent(TextWeightOption.self, forKey: .fontWeight) ?? .bold
        textColor = try c.decodeIfPresent(CodableColor.self, forKey: .textColor) ?? .pureWhite
        textAlignment = try c.decodeIfPresent(TextAlignOption.self, forKey: .textAlignment) ?? .center
        shapeKind = try c.decodeIfPresent(VectorShapeKind.self, forKey: .shapeKind) ?? .roundedRect
        shapeFillColor = try c.decodeIfPresent(CodableColor.self, forKey: .shapeFillColor) ?? .warmAmber
        badgeText = try c.decodeIfPresent(String.self, forKey: .badgeText) ?? "NEW"
        badgeBackgroundColor = try c.decodeIfPresent(CodableColor.self, forKey: .badgeBackgroundColor) ?? .warmAmber
        badgeTextColor = try c.decodeIfPresent(CodableColor.self, forKey: .badgeTextColor) ?? .richBlack
    }

    public static func defaultBackground() -> IconLayer {
        IconLayer(name: "Background", kind: .background, background: BackgroundConfig(fillKind: .transparent))
    }

    public static func defaultFolder(
        style: FolderChassisStyle = .classic,
        primary: CodableColor = .deepIndigo,
        secondary: CodableColor? = nil,
        tab: CodableColor? = nil
    ) -> IconLayer {
        let sec = secondary ?? primary.darkened(by: 0.20)
        let tabCol = tab ?? primary.lightened(by: 0.10)
        return IconLayer(
            name: "Folder Base",
            kind: .folder,
            dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 18, offsetX: 0, offsetY: 10, opacity: 0.24),
            folderStyle: style,
            folderPrimaryColor: primary,
            folderSecondaryColor: sec,
            folderTabColor: tabCol
        )
    }
}

public enum IconSourceKind: String, Codable, Sendable {
    case library = "Icon Library"
    case emoji = "Emoji Studio"
    case uploadedImage = "My Image"
    case customCreator = "Custom Creator"
    case bulk = "Bulk Editor"
}

public struct IconDocument: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var sourceKind: IconSourceKind
    public var layers: [IconLayer]
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String = "Untitled Folder",
        sourceKind: IconSourceKind = .customCreator,
        layers: [IconLayer] = [
            .defaultBackground(),
            .defaultFolder(style: .threeD, primary: .deepIndigo)
        ],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.sourceKind = sourceKind
        self.layers = layers
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var cacheKey: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(layers) else { return id.uuidString }
        var hash: UInt64 = 14695981039346656037
        for byte in data {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return String(format: "%016llx", hash)
    }
}
