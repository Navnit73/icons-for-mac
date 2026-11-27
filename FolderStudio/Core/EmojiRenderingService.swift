import AppKit
import CoreGraphics
import CoreText
import Foundation

/// Protocol for pluggable emoji artwork providers (Apple native system emoji, Twemoji, or future custom sets).
public protocol EmojiArtworkProvider: Sendable {
    var providerID: EmojiProviderID { get }
    var displayName: String { get }
    func canRender(emoji: String) -> Bool
    func render(emoji: String, size: CGSize) -> NSImage?
}

/// Renders emojis using macOS's native Apple Color Emoji font via CoreText,
/// explicitly verifying glyph availability rather than assuming every font supports emoji glyphs.
public final class AppleNativeEmojiProvider: EmojiArtworkProvider, @unchecked Sendable {
    public let providerID: EmojiProviderID = .appleNative
    public let displayName: String = "Apple System Emoji"

    public init() {}

    public func canRender(emoji: String) -> Bool {
        guard !emoji.isEmpty else { return false }
        let font = CTFontCreateWithName("AppleColorEmoji" as CFString, 64, nil)
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let attrStr = NSAttributedString(string: emoji, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        let runs = CTLineGetGlyphRuns(line) as NSArray
        guard runs.count > 0 else { return false }
        for case let run as CTRun in runs {
            let count = CTRunGetGlyphCount(run)
            if count == 0 { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            if glyphs.contains(where: { $0 != 0 }) {
                return true
            }
        }
        return false
    }

    public func render(emoji: String, size: CGSize) -> NSImage? {
        guard !emoji.isEmpty, size.width > 0, size.height > 0 else { return nil }
        let pxWidth = max(1, Int(ceil(size.width)))
        let pxHeight = max(1, Int(ceil(size.height)))
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pxWidth,
            height: pxHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Explicitly select Apple Color Emoji so non-emoji system fonts are never assumed to carry emoji glyphs.
        let fontSize = min(size.width, size.height) * 0.78
        let emojiFont = CTFontCreateWithName("AppleColorEmoji" as CFString, fontSize, nil)
        let fallbackFont = CTFontCreateForString(emojiFont, emoji as CFString, CFRange(location: 0, length: (emoji as NSString).length))
        let attrs: [NSAttributedString.Key: Any] = [.font: fallbackFont]
        let attrStr = NSAttributedString(string: emoji, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)

        let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds, .useOpticalBounds])
        let drawX = (CGFloat(pxWidth) - bounds.width) * 0.5 - bounds.origin.x
        let drawY = (CGFloat(pxHeight) - bounds.height) * 0.5 - bounds.origin.y

        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: drawX, y: drawY)
        CTLineDraw(line, ctx)

        guard let cgImage = ctx.makeImage() else { return nil }
        return NSImage(cgImage: cgImage, size: size)
    }
}

/// Renders open-source Twemoji SVG artwork bundled offline in the app, with clean native fallback for unbundled glyphs.
public final class TwemojiArtworkProvider: EmojiArtworkProvider, @unchecked Sendable {
    public let providerID: EmojiProviderID = .twemoji
    public let displayName: String = "Twemoji (Open Source)"
    private let svgService: SVGRenderingService

    public init(svgService: SVGRenderingService = .shared) {
        self.svgService = svgService
    }

    public static func codepointString(for emoji: String) -> String {
        let scalars = emoji.unicodeScalars.map(\.value)
        let hasZWJ = scalars.contains(0x200D)
        let filtered = hasZWJ ? scalars : scalars.filter { $0 != 0xFE0F }
        return filtered.map { String(format: "%x", $0) }.joined(separator: "-")
    }

    public func canRender(emoji: String) -> Bool {
        let cp = Self.codepointString(for: emoji)
        return svgService.resourceURL(subpath: "Emojis/twemoji/\(cp).svg") != nil
    }

    public func render(emoji: String, size: CGSize) -> NSImage? {
        let cp = Self.codepointString(for: emoji)
        if let svgImage = svgService.renderBundledTwemoji(codepoint: cp, size: size) {
            return svgImage
        }
        // Try stripped variant without FE0F even for ZWJ sequences
        let stripped = emoji.unicodeScalars
            .map(\.value)
            .filter { $0 != 0xFE0F }
            .map { String(format: "%x", $0) }
            .joined(separator: "-")
        if stripped != cp, let svgImage = svgService.renderBundledTwemoji(codepoint: stripped, size: size) {
            return svgImage
        }
        return nil
    }
}

/// Modular emoji rendering coordinator supporting multiple pluggable artwork providers and caching.
public final class EmojiRenderingService: @unchecked Sendable {
    public static let shared = EmojiRenderingService()

    private var providers: [EmojiProviderID: any EmojiArtworkProvider]
    private let fallbackProvider: AppleNativeEmojiProvider
    private let cache = NSCache<NSString, NSImage>()
    private let lock = NSLock()

    public init(svgService: SVGRenderingService = .shared) {
        let native = AppleNativeEmojiProvider()
        let twemoji = TwemojiArtworkProvider(svgService: svgService)
        self.fallbackProvider = native
        self.providers = [
            .appleNative: native,
            .twemoji: twemoji
        ]
        self.cache.countLimit = 500
    }

    public func register(provider: any EmojiArtworkProvider) {
        lock.lock()
        defer { lock.unlock() }
        providers[provider.providerID] = provider
    }

    public func hasBundledTwemoji(for emoji: String) -> Bool {
        lock.lock()
        let provider = providers[.twemoji]
        lock.unlock()
        return provider?.canRender(emoji: emoji) ?? false
    }

    public func render(emoji: String, provider preferred: EmojiProviderID, size: CGSize) -> NSImage? {
        let key = "\(preferred.rawValue)_\(emoji)_\(Int(size.width))x\(Int(size.height))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        lock.lock()
        let selected = providers[preferred]
        lock.unlock()

        let rendered: NSImage?
        if let img = selected?.render(emoji: emoji, size: size) {
            rendered = img
        } else {
            rendered = fallbackProvider.render(emoji: emoji, size: size)
        }

        if let rendered {
            cache.setObject(rendered, forKey: key)
        }
        return rendered
    }

    public func clearCache() {
        cache.removeAllObjects()
    }
}
