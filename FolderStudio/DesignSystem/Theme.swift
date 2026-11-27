import AppKit
import SwiftUI

public enum AppAppearancePreference: String, CaseIterable, Identifiable, Sendable {
    case light = "Apple White"
    case dark = "Obsidian Dark"
    case system = "System"

    public var id: String { rawValue }

    public var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

/// Pure Apple White + Deep Indigo Purple + Rich Black + Warm Amber design system.
public enum StudioTheme {
    // Brand Core Colors
    public static let deepIndigo = Color(red: 0.231, green: 0.157, blue: 0.800)       // #3B28CC
    public static let indigoDeep = Color(red: 0.169, green: 0.110, blue: 0.620)       // #2B1C9E
    public static let indigoLight = Color(red: 0.388, green: 0.349, blue: 0.945)      // #6359F1
    public static let indigoSoft = Color(red: 0.933, green: 0.925, blue: 0.988)       // #EEECFC

    public static let richBlack = Color(red: 0.039, green: 0.039, blue: 0.059)        // #0A0A0F
    public static let obsidianSurface = Color(red: 0.082, green: 0.086, blue: 0.118)  // #15161E
    public static let obsidianCard = Color(red: 0.114, green: 0.122, blue: 0.165)     // #1D1F2A

    public static let warmAmber = Color(red: 0.961, green: 0.620, blue: 0.043)        // #F59E0B
    public static let amberDeep = Color(red: 0.851, green: 0.467, blue: 0.024)        // #D97706
    public static let amberSoft = Color(red: 0.996, green: 0.953, blue: 0.780)        // #FEF3C7

    public static let liveGreen = Color(red: 0.086, green: 0.639, blue: 0.290)        // #16A34A
    public static let dangerRed = Color(red: 0.863, green: 0.149, blue: 0.149)        // #DC2626

    // Adaptive Surface Tokens (Pure Apple White primary in Light Mode)
    public static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.067, green: 0.071, blue: 0.098) : .white
    }

    public static func sidebar(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.086, green: 0.090, blue: 0.122) : Color(red: 0.976, green: 0.978, blue: 0.988)
    }

    public static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? obsidianCard : Color(red: 0.980, green: 0.982, blue: 0.992)
    }

    public static func elevatedCard(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.141, green: 0.149, blue: 0.200) : .white
    }

    public static func hairline(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.09) : Color(red: 0.890, green: 0.894, blue: 0.925)
    }

    public static func inkPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.965, green: 0.968, blue: 0.985) : richBlack
    }

    public static func inkSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.655, green: 0.667, blue: 0.745) : Color(red: 0.353, green: 0.357, blue: 0.431)
    }

    public static func inkTertiary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.480, green: 0.495, blue: 0.575) : Color(red: 0.545, green: 0.553, blue: 0.620)
    }

    public static func indigoWash(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? deepIndigo.opacity(0.26) : indigoSoft
    }

    public static func amberWash(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? warmAmber.opacity(0.20) : amberSoft
    }

    public static func mutedBar(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.18) : Color(red: 0.855, green: 0.863, blue: 0.910)
    }

    public static let curatedSwatches: [CodableColor] = [
        .deepIndigo,
        .richBlack,
        .warmAmber,
        .pureWhite,
        CodableColor(hex: "#3B9EFF"),
        CodableColor(hex: "#4F46E5"),
        CodableColor(hex: "#7C3AED"),
        CodableColor(hex: "#EC4899"),
        CodableColor(hex: "#EF4444"),
        CodableColor(hex: "#F97316"),
        CodableColor(hex: "#10B981"),
        CodableColor(hex: "#14B8A6"),
        CodableColor(hex: "#64748B"),
        CodableColor(hex: "#C4B5FD"),
        CodableColor(hex: "#F9A8D4"),
        CodableColor(hex: "#FDE68A")
    ]
}

// MARK: - Reusable Button Styles

public struct PrimaryIndigoButtonStyle: ButtonStyle {
    public var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 11 : 15)
            .padding(.vertical, compact ? 6 : 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(configuration.isPressed ? StudioTheme.indigoDeep : StudioTheme.deepIndigo)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct BlackPillButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    public var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .semibold))
            .foregroundStyle(scheme == .dark ? StudioTheme.richBlack : .white)
            .padding(.horizontal, compact ? 11 : 14)
            .padding(.vertical, compact ? 6 : 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(scheme == .dark ? Color.white : StudioTheme.richBlack)
                    .opacity(configuration.isPressed ? 0.85 : 1.0)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct SubtleOutlineButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    public var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .medium))
            .foregroundStyle(StudioTheme.inkPrimary(scheme))
            .padding(.horizontal, compact ? 10 : 13)
            .padding(.vertical, compact ? 5 : 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(StudioTheme.elevatedCard(scheme))
                    .opacity(configuration.isPressed ? 0.75 : 1.0)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
            )
    }
}

// MARK: - Modular Utility Cards (Inspired by clean macOS metric panels)

public struct StudioCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    private let padding: CGFloat
    private let elevated: Bool
    private let content: () -> Content

    public init(padding: CGFloat = 16, elevated: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.elevated = elevated
        self.content = content
    }

    public var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(elevated ? StudioTheme.elevatedCard(scheme) : StudioTheme.card(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
            )
    }
}

public struct KPIMetricCard<Trailing: View>: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let value: String
    let subtitle: String?
    let badgeText: String?
    let badgeColor: Color
    let trailing: () -> Trailing

    public init(
        title: String,
        value: String,
        subtitle: String? = nil,
        badgeText: String? = nil,
        badgeColor: Color = StudioTheme.liveGreen,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.badgeText = badgeText
        self.badgeColor = badgeColor
        self.trailing = trailing
    }

    public var body: some View {
        StudioCard(padding: 14, elevated: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    Spacer()
                    if let badgeText {
                        Text(badgeText)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(badgeColor)
                    }
                }
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text(value)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                    Spacer()
                    trailing()
                }
            }
        }
    }
}

public struct StudioMiniSparkline: View {
    @Environment(\.colorScheme) private var scheme
    let values: [Double]

    public init(values: [Double]) {
        self.values = values
    }

    public var body: some View {
        let maxVal = max(values.max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(Array(values.enumerated()), id: \.offset) { idx, val in
                let isPeak = idx == values.count - 1 || val >= maxVal * 0.92
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(isPeak ? StudioTheme.warmAmber : StudioTheme.mutedBar(scheme))
                    .frame(width: 3, height: max(4, CGFloat(val / maxVal) * 22))
            }
        }
        .frame(height: 22, alignment: .bottom)
    }
}

public struct StudioActivityBarChart: View {
    @Environment(\.colorScheme) private var scheme
    let values: [Double]
    let leadingLabel: String
    let trailingLabel: String

    public init(values: [Double], leadingLabel: String, trailingLabel: String) {
        self.values = values
        self.leadingLabel = leadingLabel
        self.trailingLabel = trailingLabel
    }

    public var body: some View {
        let maxVal = max(values.max() ?? 1, 1)
        VStack(spacing: 8) {
            GeometryReader { geo in
                let count = max(values.count, 1)
                let spacing: CGFloat = 4
                let barWidth = max(4, (geo.size.width - CGFloat(count - 1) * spacing) / CGFloat(count))
                HStack(alignment: .bottom, spacing: spacing) {
                    ForEach(Array(values.enumerated()), id: \.offset) { idx, val in
                        let ratio = max(0.10, min(1.0, val / maxVal))
                        let highlight = idx >= count - 3 && val > 0
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(highlight ? StudioTheme.warmAmber : StudioTheme.mutedBar(scheme))
                            .frame(width: barWidth, height: max(6, geo.size.height * CGFloat(ratio)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: 68)

            HStack {
                Text(leadingLabel)
                    .font(.system(size: 11))
                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                Spacer()
                Text(trailingLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
            }
        }
    }
}

public struct StudioRingMetric: View {
    @Environment(\.colorScheme) private var scheme
    let progress: Double
    let icon: String
    let accent: Color
    let title: String
    let value: String
    let subtitle: String

    public init(progress: Double, icon: String, accent: Color, title: String, value: String, subtitle: String) {
        self.progress = min(max(progress, 0.04), 1.0)
        self.icon = icon
        self.accent = accent
        self.title = title
        self.value = value
        self.subtitle = subtitle
    }

    public var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(StudioTheme.hairline(scheme), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
            }
        }
    }
}

@MainActor
public enum AppBrandIcon {
    /// Resolves the canonical Folder Studio app icon (`AppIcon.png` / `AppIcon.icns`) from the app bundle or dev workspace.
    public static let nsImage: NSImage? = {
        let fm = FileManager.default
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        let devCandidates = [
            cwd.appendingPathComponent("FolderStudio/Resources/AppIcon.png"),
            cwd.appendingPathComponent("Branding/AppIcon-1024.png")
        ]
        for url in devCandidates where fm.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                return img
            }
        }
        return nil
    }()
}

public struct AppBrandIconView: View {
    public let size: CGFloat

    public init(size: CGFloat = 34) {
        self.size = size
    }

    public var body: some View {
        Group {
            if let img = AppBrandIcon.nsImage {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    // Compensate for standard macOS 100px Dock squircle margin so icon aligns crisply inside UI chrome
                    .scaleEffect(1.16)
            } else {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(StudioTheme.deepIndigo)
                    .overlay(
                        Image(systemName: "folder.fill")
                            .font(.system(size: size * 0.44, weight: .bold))
                            .foregroundStyle(.white)
                    )
            }
        }
        .frame(width: size, height: size)
    }
}

public struct QuickFilterBar: View {
    @Environment(\.colorScheme) private var scheme
    @Binding var text: String
    let placeholder: String
    let shortcutHint: String?

    public init(text: Binding<String>, placeholder: String = "Search...", shortcutHint: String? = nil) {
        self._text = text
        self.placeholder = placeholder
        self.shortcutHint = shortcutHint
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(StudioTheme.inkTertiary(scheme))
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(StudioTheme.inkPrimary(scheme))
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                }
                .buttonStyle(.plain)
            }
            if let shortcutHint {
                Text(shortcutHint)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(StudioTheme.card(scheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
                    )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(StudioTheme.elevatedCard(scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
        )
    }
}

public struct ColorSwatchRow: View {
    @Binding var selectedColor: CodableColor
    let swatches: [CodableColor]

    public init(selectedColor: Binding<CodableColor>, swatches: [CodableColor] = StudioTheme.curatedSwatches) {
        self._selectedColor = selectedColor
        self.swatches = swatches
    }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 22, maximum: 26), spacing: 7)], alignment: .leading, spacing: 7) {
            ForEach(swatches, id: \.hexString) { swatch in
                let isSelected = swatch.hexString == selectedColor.hexString
                Button {
                    selectedColor = swatch
                } label: {
                    Circle()
                        .fill(swatch.swiftUIColor)
                        .frame(width: 22, height: 22)
                        .overlay(
                            Circle()
                                .stroke(Color.black.opacity(0.15), lineWidth: 0.8)
                        )
                        .overlay(
                            Circle()
                                .stroke(StudioTheme.deepIndigo, lineWidth: isSelected ? 2.5 : 0)
                                .padding(-2.5)
                        )
                }
                .buttonStyle(.plain)
                .help(swatch.hexString)
            }
        }
    }
}

/// Renders a library IconItem lazily off the main thread with caching.
public struct AsyncLibraryIconView: View {
    let item: IconItem
    let imageService: ImageProcessingService
    let size: CGFloat
    @State private var rendered: NSImage?

    public init(item: IconItem, imageService: ImageProcessingService, size: CGFloat = 76) {
        self.item = item
        self.imageService = imageService
        self.size = size
    }

    public var body: some View {
        Group {
            if let rendered {
                Image(nsImage: rendered)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(item.primaryColor.swiftUIColor.opacity(0.18))
                    .overlay(
                        ProgressView()
                            .controlSize(.small)
                    )
            }
        }
        .frame(width: size, height: size)
        .task(id: item.id) {
            let service = imageService
            let icon = item
            let px = Int(max(128, size * 2))
            let img = await Task.detached(priority: .userInitiated) {
                service.renderLibraryIcon(icon, pixelDimension: px)
            }.value
            self.rendered = img
        }
    }
}

/// Renders an IconDocument live without blocking the UI thread.
public struct LiveDocumentPreviewView: View {
    let document: IconDocument
    let imageService: ImageProcessingService
    let pixelDimension: Int
    let showCheckerboard: Bool
    @State private var image: NSImage?

    public init(
        document: IconDocument,
        imageService: ImageProcessingService,
        pixelDimension: Int = 512,
        showCheckerboard: Bool = false
    ) {
        self.document = document
        self.imageService = imageService
        self.pixelDimension = pixelDimension
        self.showCheckerboard = showCheckerboard
    }

    public var body: some View {
        ZStack {
            if showCheckerboard {
                CheckerboardBackground()
            }
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                ProgressView()
            }
        }
        .task(id: document.cacheKey) {
            let doc = document
            let service = imageService
            let dim = pixelDimension
            let rendered = await Task.detached(priority: .userInitiated) {
                service.renderDocument(doc, pixelDimension: dim, useCache: false)
            }.value
            self.image = rendered
        }
    }
}

public struct CheckerboardBackground: View {
    public init() {}

    public var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 12
            let light = Color(white: 0.96)
            let dark = Color(white: 0.89)
            let cols = Int(ceil(size.width / step))
            let rows = Int(ceil(size.height / step))
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: CGFloat(c) * step, y: CGFloat(r) * step, width: step, height: step)
                    ctx.fill(Path(rect), with: .color((r + c).isMultiple(of: 2) ? light : dark))
                }
            }
        }
    }
}
