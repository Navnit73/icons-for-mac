import AppKit
import CoreGraphics
import Foundation

/// Thread-safe, pure Core Graphics SVG parser and renderer supporting bundled open-source SVGs
/// (Lucide, Tabler, Phosphor, Twemoji) and user-uploaded SVG artwork completely offline.
public final class SVGRenderingService: @unchecked Sendable {
    public static let shared = SVGRenderingService()

    private let imageCache = NSCache<NSString, NSImage>()
    private let resourceRootURL: URL?

    public init(resourceRootURL: URL? = nil) {
        self.resourceRootURL = resourceRootURL ?? Self.discoverResourceRoot()
        imageCache.countLimit = 600
    }

    private static func discoverResourceRoot() -> URL? {
        let fm = FileManager.default
        if let bundleRes = Bundle.main.resourceURL {
            if fm.fileExists(atPath: bundleRes.appendingPathComponent("Icons").path) {
                return bundleRes
            }
            let nested = bundleRes.appendingPathComponent("Resources")
            if fm.fileExists(atPath: nested.appendingPathComponent("Icons").path) {
                return nested
            }
        }
        // Fallback for CLI test runs and direct source tree execution
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        let candidates = [
            cwd.appendingPathComponent("FolderStudio/Resources"),
            cwd.appendingPathComponent("Resources"),
            URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Resources")
        ]
        for candidate in candidates {
            if fm.fileExists(atPath: candidate.appendingPathComponent("Icons").path) {
                return candidate
            }
        }
        return nil
    }

    public func resourceURL(subpath: String) -> URL? {
        guard let root = resourceRootURL else { return nil }
        let url = root.appendingPathComponent(subpath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func availableBundledAssets(collection: String) -> [String] {
        guard let dir = resourceURL(subpath: "Icons/\(collection)") else { return [] }
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension.lowercased() == "svg" }
            .map { $0.deletingPathExtension().lastPathComponent }
            .sorted()
    }

    public func loadAssetManifestData() -> Data? {
        guard let url = resourceURL(subpath: "Licenses/asset_manifest.json") else { return nil }
        return try? Data(contentsOf: url)
    }

    public func loadLicenseText(filename: String) -> String? {
        guard let url = resourceURL(subpath: "Licenses/\(filename)") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    public func renderBundledIcon(
        collection: String,
        name: String,
        size: CGSize,
        tintColor: CodableColor?,
        preserveOriginalColors: Bool = false
    ) -> NSImage? {
        let key = "\(collection)/\(name)_\(Int(size.width))x\(Int(size.height))_\(preserveOriginalColors ? "orig" : (tintColor?.hexString ?? "none"))" as NSString
        if let cached = imageCache.object(forKey: key) {
            return cached
        }
        guard let url = resourceURL(subpath: "Icons/\(collection)/\(name).svg"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        guard let rendered = renderSVG(data: data, size: size, tintColor: preserveOriginalColors ? nil : tintColor) else {
            return nil
        }
        imageCache.setObject(rendered, forKey: key)
        return rendered
    }

    public func renderBundledTwemoji(codepoint: String, size: CGSize) -> NSImage? {
        let key = "twemoji/\(codepoint)_\(Int(size.width))x\(Int(size.height))" as NSString
        if let cached = imageCache.object(forKey: key) {
            return cached
        }
        guard let url = resourceURL(subpath: "Emojis/twemoji/\(codepoint).svg"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        guard let rendered = renderSVG(data: data, size: size, tintColor: nil) else {
            return nil
        }
        imageCache.setObject(rendered, forKey: key)
        return rendered
    }

    public func renderSVGFile(at url: URL, size: CGSize, tintColor: CodableColor? = nil) -> NSImage? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return renderSVG(data: data, size: size, tintColor: tintColor)
    }

    public func renderSVG(data: Data, size: CGSize, tintColor: CodableColor? = nil) -> NSImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let parser = NativeSVGParser()
        guard let parsed = parser.parse(data: data) else { return nil }
        guard let cgImage = renderParsedSVG(parsed, size: size, tintColor: tintColor) else { return nil }
        return NSImage(cgImage: cgImage, size: size)
    }

    public func renderSVGToCGImage(data: Data, size: CGSize, tintColor: CodableColor? = nil) -> CGImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let parser = NativeSVGParser()
        guard let parsed = parser.parse(data: data) else { return nil }
        return renderParsedSVG(parsed, size: size, tintColor: tintColor)
    }

    public func clearCache() {
        imageCache.removeAllObjects()
    }

    private func renderParsedSVG(_ svg: ParsedSVGDocument, size: CGSize, tintColor: CodableColor?) -> CGImage? {
        let width = max(1, Int(ceil(size.width)))
        let height = max(1, Int(ceil(size.height)))
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Flip to SVG top-left coordinate system
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)

        let vb = svg.viewBox
        let scaleX = CGFloat(width) / max(vb.width, 0.001)
        let scaleY = CGFloat(height) / max(vb.height, 0.001)
        let fitScale = min(scaleX, scaleY)
        let offsetX = (CGFloat(width) - vb.width * fitScale) * 0.5 - vb.minX * fitScale
        let offsetY = (CGFloat(height) - vb.height * fitScale) * 0.5 - vb.minY * fitScale

        ctx.translateBy(x: offsetX, y: offsetY)
        ctx.scaleBy(x: fitScale, y: fitScale)

        let defaultTint = tintColor?.cgColor
        draw(node: svg.root, in: ctx, inheritedStyle: svg.rootStyle, gradients: svg.gradients, overrideTint: defaultTint)

        return ctx.makeImage()
    }

    private func draw(
        node: SVGNode,
        in ctx: CGContext,
        inheritedStyle: SVGStyle,
        gradients: [String: SVGGradientDef],
        overrideTint: CGColor?
    ) {
        if node.style.displayNone { return }

        ctx.saveGState()
        defer { ctx.restoreGState() }

        let merged = inheritedStyle.merging(node.style)
        if let transform = node.transform {
            ctx.concatenate(transform)
        }

        if let path = node.path {
            // Fill
            if case let .gradient(gradID) = merged.fill, let grad = gradients[gradID] {
                ctx.saveGState()
                ctx.addPath(path)
                if merged.fillRuleEvenOdd {
                    ctx.clip(using: .evenOdd)
                } else {
                    ctx.clip()
                }
                drawGradient(grad, boundingBox: path.boundingBoxOfPath, in: ctx, opacity: merged.fillOpacity * merged.opacity)
                ctx.restoreGState()
            } else if let fillColor = resolvePaint(merged.fill, overrideTint: overrideTint, opacity: merged.fillOpacity * merged.opacity) {
                ctx.saveGState()
                ctx.addPath(path)
                ctx.setFillColor(fillColor)
                if merged.fillRuleEvenOdd {
                    ctx.fillPath(using: .evenOdd)
                } else {
                    ctx.fillPath()
                }
                ctx.restoreGState()
            }

            // Stroke
            if merged.strokeWidth > 0,
               let strokeColor = resolvePaint(merged.stroke, overrideTint: overrideTint, opacity: merged.strokeOpacity * merged.opacity) {
                ctx.saveGState()
                ctx.addPath(path)
                ctx.setStrokeColor(strokeColor)
                ctx.setLineWidth(CGFloat(merged.strokeWidth))
                ctx.setLineCap(merged.lineCap)
                ctx.setLineJoin(merged.lineJoin)
                ctx.strokePath()
                ctx.restoreGState()
            }
        }

        for child in node.children {
            draw(node: child, in: ctx, inheritedStyle: merged, gradients: gradients, overrideTint: overrideTint)
        }
    }

    private func resolvePaint(_ paint: SVGPaint, overrideTint: CGColor?, opacity: Double) -> CGColor? {
        switch paint {
        case .none:
            return nil
        case .currentColor:
            let base = overrideTint ?? CGColor(srgbRed: 0.08, green: 0.08, blue: 0.12, alpha: 1.0)
            return base.copy(alpha: base.alpha * CGFloat(opacity))
        case let .color(r, g, b, a):
            if let overrideTint {
                return overrideTint.copy(alpha: overrideTint.alpha * CGFloat(a * opacity))
            }
            return CGColor(srgbRed: r, green: g, blue: b, alpha: a * opacity)
        case .gradient:
            return nil
        }
    }

    private func drawGradient(_ grad: SVGGradientDef, boundingBox: CGRect, in ctx: CGContext, opacity: Double) {
        guard !grad.stops.isEmpty else { return }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = grad.stops.map { stop -> CGColor in
            CGColor(srgbRed: stop.r, green: stop.g, blue: stop.b, alpha: stop.a * opacity)
        } as CFArray
        let locations = grad.stops.map { CGFloat($0.offset) }
        guard let cgGrad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) else { return }

        if grad.isRadial {
            let cx = boundingBox.minX + boundingBox.width * CGFloat(grad.cx)
            let cy = boundingBox.minY + boundingBox.height * CGFloat(grad.cy)
            let radius = max(boundingBox.width, boundingBox.height) * CGFloat(grad.r)
            ctx.drawRadialGradient(
                cgGrad,
                startCenter: CGPoint(x: cx, y: cy),
                startRadius: 0,
                endCenter: CGPoint(x: cx, y: cy),
                endRadius: radius,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        } else {
            let start = CGPoint(
                x: boundingBox.minX + boundingBox.width * CGFloat(grad.x1),
                y: boundingBox.minY + boundingBox.height * CGFloat(grad.y1)
            )
            let end = CGPoint(
                x: boundingBox.minX + boundingBox.width * CGFloat(grad.x2),
                y: boundingBox.minY + boundingBox.height * CGFloat(grad.y2)
            )
            ctx.drawLinearGradient(
                cgGrad,
                start: start,
                end: end,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
    }
}

// MARK: - Internal SVG AST & Parser

private enum SVGPaint {
    case none
    case currentColor
    case color(Double, Double, Double, Double)
    case gradient(String)
}

private struct SVGStyle {
    var fill: SVGPaint = .color(0, 0, 0, 1)
    var fillSpecified = false
    var stroke: SVGPaint = .none
    var strokeSpecified = false
    var strokeWidth: Double = 1.0
    var strokeWidthSpecified = false
    var lineCap: CGLineCap = .butt
    var lineCapSpecified = false
    var lineJoin: CGLineJoin = .miter
    var lineJoinSpecified = false
    var opacity: Double = 1.0
    var fillOpacity: Double = 1.0
    var fillOpacitySpecified = false
    var strokeOpacity: Double = 1.0
    var strokeOpacitySpecified = false
    var fillRuleEvenOdd: Bool = false
    var fillRuleSpecified = false
    var displayNone: Bool = false

    func merging(_ child: SVGStyle) -> SVGStyle {
        var out = self
        if child.fillSpecified { out.fill = child.fill; out.fillSpecified = true }
        if child.strokeSpecified { out.stroke = child.stroke; out.strokeSpecified = true }
        if child.strokeWidthSpecified { out.strokeWidth = child.strokeWidth; out.strokeWidthSpecified = true }
        if child.lineCapSpecified { out.lineCap = child.lineCap; out.lineCapSpecified = true }
        if child.lineJoinSpecified { out.lineJoin = child.lineJoin; out.lineJoinSpecified = true }
        if child.fillOpacitySpecified { out.fillOpacity = child.fillOpacity; out.fillOpacitySpecified = true }
        if child.strokeOpacitySpecified { out.strokeOpacity = child.strokeOpacity; out.strokeOpacitySpecified = true }
        if child.fillRuleSpecified { out.fillRuleEvenOdd = child.fillRuleEvenOdd; out.fillRuleSpecified = true }
        out.opacity = max(0, min(1, self.opacity * child.opacity))
        out.displayNone = self.displayNone || child.displayNone
        return out
    }
}

private struct SVGGradientStop {
    var offset: Double
    var r: Double
    var g: Double
    var b: Double
    var a: Double
}

private struct SVGGradientDef {
    var id: String
    var isRadial: Bool
    var x1: Double = 0
    var y1: Double = 0
    var x2: Double = 1
    var y2: Double = 0
    var cx: Double = 0.5
    var cy: Double = 0.5
    var r: Double = 0.5
    var stops: [SVGGradientStop] = []
}

private final class SVGNode {
    var path: CGPath?
    var style: SVGStyle = SVGStyle()
    var transform: CGAffineTransform?
    var children: [SVGNode] = []
}

private struct ParsedSVGDocument {
    var viewBox: CGRect
    var root: SVGNode
    var rootStyle: SVGStyle
    var gradients: [String: SVGGradientDef]
}

private final class NativeSVGParser: NSObject, XMLParserDelegate {
    private var viewBox = CGRect(x: 0, y: 0, width: 24, height: 24)
    private var hasExplicitViewBox = false
    private var rootNode = SVGNode()
    private var rootStyle = SVGStyle()
    private var nodeStack: [SVGNode] = []
    private var skipDepth = 0
    private var currentGradient: SVGGradientDef?
    private var gradients: [String: SVGGradientDef] = [:]

    private static let nonRenderContainerTags: Set<String> = [
        "defs", "clippath", "mask", "title", "desc", "metadata", "symbol", "style", "pattern", "filter"
    ]

    func parse(data: Data) -> ParsedSVGDocument? {
        let xml = XMLParser(data: data)
        xml.delegate = self
        xml.shouldResolveExternalEntities = false
        guard xml.parse() else { return nil }
        return ParsedSVGDocument(viewBox: viewBox, root: rootNode, rootStyle: rootStyle, gradients: gradients)
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attrs: [String: String] = [:]
    ) {
        let tag = elementName.lowercased()
        if tag == "svg" {
            if let vbStr = attrs["viewBox"] ?? attrs["viewbox"] {
                let nums = Self.parseNumbers(vbStr)
                if nums.count == 4, nums[2] > 0, nums[3] > 0 {
                    viewBox = CGRect(x: nums[0], y: nums[1], width: nums[2], height: nums[3])
                    hasExplicitViewBox = true
                }
            }
            if !hasExplicitViewBox {
                let w = Self.parseLength(attrs["width"]) ?? 24
                let h = Self.parseLength(attrs["height"]) ?? 24
                viewBox = CGRect(x: 0, y: 0, width: w, height: h)
            }
            rootStyle = Self.parseStyle(attrs, isRoot: true)
            nodeStack = [rootNode]
            return
        }

        if Self.nonRenderContainerTags.contains(tag) {
            skipDepth += 1
            return
        }

        if tag == "lineargradient" || tag == "radialgradient" {
            if let id = attrs["id"] {
                var def = SVGGradientDef(id: id, isRadial: tag == "radialgradient")
                def.x1 = Self.parsePercent(attrs["x1"]) ?? 0
                def.y1 = Self.parsePercent(attrs["y1"]) ?? 0
                def.x2 = Self.parsePercent(attrs["x2"]) ?? 1
                def.y2 = Self.parsePercent(attrs["y2"]) ?? 0
                def.cx = Self.parsePercent(attrs["cx"]) ?? 0.5
                def.cy = Self.parsePercent(attrs["cy"]) ?? 0.5
                def.r = Self.parsePercent(attrs["r"]) ?? 0.5
                currentGradient = def
            }
            return
        }

        if tag == "stop", var grad = currentGradient {
            let offset = Self.parsePercent(attrs["offset"]) ?? 0
            let mergedAttrs = Self.mergedInlineStyle(attrs)
            let stopColor = Self.parseColor(mergedAttrs["stop-color"] ?? "#000000") ?? (0, 0, 0, 1)
            let stopOpacity = Double(mergedAttrs["stop-opacity"] ?? "1") ?? 1.0
            grad.stops.append(SVGGradientStop(offset: offset, r: stopColor.0, g: stopColor.1, b: stopColor.2, a: stopColor.3 * stopOpacity))
            currentGradient = grad
            return
        }

        if skipDepth > 0 { return }

        let node = SVGNode()
        node.style = Self.parseStyle(attrs, isRoot: false)
        if let tf = attrs["transform"] {
            node.transform = Self.parseTransform(tf)
        }

        switch tag {
        case "g":
            break
        case "path":
            if let d = attrs["d"] {
                node.path = SVGPathParser.parse(d)
            }
        case "rect":
            let x = Self.parseLength(attrs["x"]) ?? 0
            let y = Self.parseLength(attrs["y"]) ?? 0
            let w = Self.parseLength(attrs["width"]) ?? 0
            let h = Self.parseLength(attrs["height"]) ?? 0
            let rx = Self.parseLength(attrs["rx"]) ?? Self.parseLength(attrs["ry"]) ?? 0
            let ry = Self.parseLength(attrs["ry"]) ?? rx
            if w > 0, h > 0 {
                let rect = CGRect(x: x, y: y, width: w, height: h)
                let clampedRx = min(rx, w * 0.5)
                let clampedRy = min(ry, h * 0.5)
                if clampedRx > 0 || clampedRy > 0 {
                    node.path = CGPath(roundedRect: rect, cornerWidth: clampedRx, cornerHeight: clampedRy, transform: nil)
                } else {
                    node.path = CGPath(rect: rect, transform: nil)
                }
            }
        case "circle":
            let cx = Self.parseLength(attrs["cx"]) ?? 0
            let cy = Self.parseLength(attrs["cy"]) ?? 0
            let r = Self.parseLength(attrs["r"]) ?? 0
            if r > 0 {
                node.path = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2), transform: nil)
            }
        case "ellipse":
            let cx = Self.parseLength(attrs["cx"]) ?? 0
            let cy = Self.parseLength(attrs["cy"]) ?? 0
            let rx = Self.parseLength(attrs["rx"]) ?? 0
            let ry = Self.parseLength(attrs["ry"]) ?? 0
            if rx > 0, ry > 0 {
                node.path = CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2), transform: nil)
            }
        case "line":
            let x1 = Self.parseLength(attrs["x1"]) ?? 0
            let y1 = Self.parseLength(attrs["y1"]) ?? 0
            let x2 = Self.parseLength(attrs["x2"]) ?? 0
            let y2 = Self.parseLength(attrs["y2"]) ?? 0
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x1, y: y1))
            p.addLine(to: CGPoint(x: x2, y: y2))
            node.path = p
        case "polyline", "polygon":
            if let pts = attrs["points"] {
                let nums = Self.parseNumbers(pts)
                if nums.count >= 4 {
                    let p = CGMutablePath()
                    p.move(to: CGPoint(x: nums[0], y: nums[1]))
                    var i = 2
                    while i + 1 < nums.count {
                        p.addLine(to: CGPoint(x: nums[i], y: nums[i + 1]))
                        i += 2
                    }
                    if tag == "polygon" { p.closeSubpath() }
                    node.path = p
                }
            }
        default:
            break
        }

        nodeStack.last?.children.append(node)
        nodeStack.append(node)
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let tag = elementName.lowercased()
        if tag == "lineargradient" || tag == "radialgradient" {
            if let grad = currentGradient {
                gradients[grad.id] = grad
            }
            currentGradient = nil
            return
        }
        if Self.nonRenderContainerTags.contains(tag) {
            skipDepth = max(0, skipDepth - 1)
            return
        }
        if skipDepth > 0 { return }
        if nodeStack.count > 1 && tag != "svg" && tag != "stop" {
            nodeStack.removeLast()
        }
    }

    private static func mergedInlineStyle(_ attrs: [String: String]) -> [String: String] {
        var result = attrs
        if let styleStr = attrs["style"] {
            for decl in styleStr.split(separator: ";") {
                let parts = decl.split(separator: ":", maxSplits: 1)
                if parts.count == 2 {
                    let k = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let v = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    result[k] = v
                }
            }
        }
        return result
    }

    private static func parseStyle(_ rawAttrs: [String: String], isRoot: Bool) -> SVGStyle {
        let attrs = mergedInlineStyle(rawAttrs)
        var style = SVGStyle()
        if isRoot {
            style.fill = .color(0, 0, 0, 1)
            style.fillSpecified = true
        }
        if let display = attrs["display"], display.lowercased() == "none" {
            style.displayNone = true
        }
        if let fillStr = attrs["fill"] {
            style.fill = parsePaint(fillStr)
            style.fillSpecified = true
        }
        if let strokeStr = attrs["stroke"] {
            style.stroke = parsePaint(strokeStr)
            style.strokeSpecified = true
        }
        if let sw = parseLength(attrs["stroke-width"]) {
            style.strokeWidth = sw
            style.strokeWidthSpecified = true
        }
        if let lc = attrs["stroke-linecap"]?.lowercased() {
            style.lineCapSpecified = true
            switch lc {
            case "round": style.lineCap = .round
            case "square": style.lineCap = .square
            default: style.lineCap = .butt
            }
        }
        if let lj = attrs["stroke-linejoin"]?.lowercased() {
            style.lineJoinSpecified = true
            switch lj {
            case "round": style.lineJoin = .round
            case "bevel": style.lineJoin = .bevel
            default: style.lineJoin = .miter
            }
        }
        if let op = attrs["opacity"], let val = Double(op.trimmingCharacters(in: .whitespaces)) {
            style.opacity = val
        }
        if let fop = attrs["fill-opacity"], let val = Double(fop.trimmingCharacters(in: .whitespaces)) {
            style.fillOpacity = val
            style.fillOpacitySpecified = true
        }
        if let sop = attrs["stroke-opacity"], let val = Double(sop.trimmingCharacters(in: .whitespaces)) {
            style.strokeOpacity = val
            style.strokeOpacitySpecified = true
        }
        if let rule = attrs["fill-rule"]?.lowercased() {
            style.fillRuleEvenOdd = (rule == "evenodd")
            style.fillRuleSpecified = true
        }
        return style
    }

    private static func parsePaint(_ raw: String) -> SVGPaint {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = s.lowercased()
        if lower == "none" || lower == "transparent" { return .none }
        if lower == "currentcolor" { return .currentColor }
        if lower.hasPrefix("url(#") && lower.hasSuffix(")") {
            let start = s.index(s.startIndex, offsetBy: 5)
            let end = s.index(before: s.endIndex)
            return .gradient(String(s[start..<end]))
        }
        if let c = parseColor(s) {
            return .color(c.0, c.1, c.2, c.3)
        }
        return .currentColor
    }

    private static func parseColor(_ raw: String) -> (Double, Double, Double, Double)? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if s.hasPrefix("#") {
            let hex = String(s.dropFirst())
            var val: UInt64 = 0
            guard Scanner(string: hex).scanHexInt64(&val) else { return nil }
            switch hex.count {
            case 3:
                let r = Double((val >> 8) & 0xF) / 15.0
                let g = Double((val >> 4) & 0xF) / 15.0
                let b = Double(val & 0xF) / 15.0
                return (r, g, b, 1)
            case 6:
                let r = Double((val >> 16) & 0xFF) / 255.0
                let g = Double((val >> 8) & 0xFF) / 255.0
                let b = Double(val & 0xFF) / 255.0
                return (r, g, b, 1)
            case 8:
                let r = Double((val >> 24) & 0xFF) / 255.0
                let g = Double((val >> 16) & 0xFF) / 255.0
                let b = Double((val >> 8) & 0xFF) / 255.0
                let a = Double(val & 0xFF) / 255.0
                return (r, g, b, a)
            default:
                return nil
            }
        }
        if s.hasPrefix("rgb(") || s.hasPrefix("rgba(") {
            let nums = parseNumbers(s)
            if nums.count >= 3 {
                let r = nums[0] > 1 ? nums[0] / 255.0 : nums[0]
                let g = nums[1] > 1 ? nums[1] / 255.0 : nums[1]
                let b = nums[2] > 1 ? nums[2] / 255.0 : nums[2]
                let a = nums.count >= 4 ? nums[3] : 1.0
                return (r, g, b, a)
            }
        }
        switch s {
        case "black": return (0, 0, 0, 1)
        case "white": return (1, 1, 1, 1)
        case "red": return (1, 0, 0, 1)
        case "green": return (0, 0.5, 0, 1)
        case "blue": return (0, 0, 1, 1)
        case "yellow": return (1, 1, 0, 1)
        case "orange": return (1, 0.65, 0, 1)
        case "purple": return (0.5, 0, 0.5, 1)
        case "gray", "grey": return (0.5, 0.5, 0.5, 1)
        default: return nil
        }
    }

    private static func parseLength(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "px", with: "")
            .replacingOccurrences(of: "pt", with: "")
        return Double(cleaned)
    }

    private static func parsePercent(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasSuffix("%"), let v = Double(s.dropLast()) {
            return v / 100.0
        }
        return Double(s)
    }

    private static func parseNumbers(_ raw: String) -> [Double] {
        var result: [Double] = []
        let pattern = #"[+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let ns = raw as NSString
            let matches = regex.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            for m in matches {
                if let v = Double(ns.substring(with: m.range)) {
                    result.append(v)
                }
            }
        }
        return result
    }

    private static func parseTransform(_ raw: String) -> CGAffineTransform {
        var combined = CGAffineTransform.identity
        let pattern = #"([a-zA-Z]+)\s*\(([^)]*)\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return combined }
        let ns = raw as NSString
        let matches = regex.matches(in: raw, range: NSRange(location: 0, length: ns.length))
        for m in matches {
            let fn = ns.substring(with: m.range(at: 1)).lowercased()
            let args = parseNumbers(ns.substring(with: m.range(at: 2)))
            var t = CGAffineTransform.identity
            switch fn {
            case "translate":
                if args.count >= 1 {
                    t = CGAffineTransform(translationX: args[0], y: args.count >= 2 ? args[1] : 0)
                }
            case "scale":
                if args.count >= 1 {
                    t = CGAffineTransform(scaleX: args[0], y: args.count >= 2 ? args[1] : args[0])
                }
            case "rotate":
                if args.count >= 1 {
                    let rad = args[0] * .pi / 180.0
                    if args.count >= 3 {
                        t = CGAffineTransform(translationX: args[1], y: args[2])
                            .rotated(by: rad)
                            .translatedBy(x: -args[1], y: -args[2])
                    } else {
                        t = CGAffineTransform(rotationAngle: rad)
                    }
                }
            case "matrix":
                if args.count == 6 {
                    t = CGAffineTransform(a: args[0], b: args[1], c: args[2], d: args[3], tx: args[4], ty: args[5])
                }
            case "skewx":
                if args.count >= 1 {
                    t = CGAffineTransform(a: 1, b: 0, c: tan(args[0] * .pi / 180.0), d: 1, tx: 0, ty: 0)
                }
            case "skewy":
                if args.count >= 1 {
                    t = CGAffineTransform(a: 1, b: tan(args[0] * .pi / 180.0), c: 0, d: 1, tx: 0, ty: 0)
                }
            default:
                break
            }
            combined = t.concatenating(combined)
        }
        return combined
    }
}

/// Complete SVG path `d` grammar parser (M/m, L/l, H/h, V/v, C/c, S/s, Q/q, T/t, A/a, Z/z).
private enum SVGPathParser {
    static func parse(_ d: String) -> CGPath {
        let path = CGMutablePath()
        let chars = Array(d.unicodeScalars)
        var idx = 0
        let count = chars.count

        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastControl = CGPoint.zero
        var lastCommand: Character = " "

        func skipSeparators() {
            while idx < count {
                let c = chars[idx]
                if c == " " || c == "\t" || c == "\n" || c == "\r" || c == "," {
                    idx += 1
                } else {
                    break
                }
            }
        }

        func isCommand(_ scalar: UnicodeScalar) -> Bool {
            switch scalar {
            case "M", "m", "L", "l", "H", "h", "V", "v", "C", "c", "S", "s", "Q", "q", "T", "t", "A", "a", "Z", "z":
                return true
            default:
                return false
            }
        }

        func readNumber() -> Double? {
            skipSeparators()
            guard idx < count else { return nil }
            let start = idx
            if chars[idx] == "+" || chars[idx] == "-" { idx += 1 }
            var hasDigits = false
            while idx < count && chars[idx] >= "0" && chars[idx] <= "9" {
                idx += 1
                hasDigits = true
            }
            if idx < count && chars[idx] == "." {
                idx += 1
                while idx < count && chars[idx] >= "0" && chars[idx] <= "9" {
                    idx += 1
                    hasDigits = true
                }
            }
            if !hasDigits {
                idx = start
                return nil
            }
            if idx < count && (chars[idx] == "e" || chars[idx] == "E") {
                let expMark = idx
                idx += 1
                if idx < count && (chars[idx] == "+" || chars[idx] == "-") { idx += 1 }
                var expDigits = false
                while idx < count && chars[idx] >= "0" && chars[idx] <= "9" {
                    idx += 1
                    expDigits = true
                }
                if !expDigits { idx = expMark }
            }
            let str = String(String.UnicodeScalarView(chars[start..<idx]))
            return Double(str)
        }

        func readFlag() -> Bool? {
            skipSeparators()
            guard idx < count else { return nil }
            if chars[idx] == "0" { idx += 1; return false }
            if chars[idx] == "1" { idx += 1; return true }
            return nil
        }

        var cmd: Character = " "
        while idx < count {
            skipSeparators()
            guard idx < count else { break }

            if isCommand(chars[idx]) {
                cmd = Character(chars[idx])
                idx += 1
            } else if cmd == " " {
                break
            }

            switch cmd {
            case "M", "m":
                guard let x = readNumber(), let y = readNumber() else { idx = count; break }
                let pt = cmd == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.move(to: pt)
                current = pt
                subpathStart = pt
                lastControl = pt
                lastCommand = cmd
                cmd = (cmd == "m") ? "l" : "L"

            case "L", "l":
                guard let x = readNumber(), let y = readNumber() else { idx = count; break }
                let pt = cmd == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addLine(to: pt)
                current = pt
                lastControl = pt
                lastCommand = cmd

            case "H", "h":
                guard let x = readNumber() else { idx = count; break }
                let nx = cmd == "h" ? current.x + x : x
                let pt = CGPoint(x: nx, y: current.y)
                path.addLine(to: pt)
                current = pt
                lastControl = pt
                lastCommand = cmd

            case "V", "v":
                guard let y = readNumber() else { idx = count; break }
                let ny = cmd == "v" ? current.y + y : y
                let pt = CGPoint(x: current.x, y: ny)
                path.addLine(to: pt)
                current = pt
                lastControl = pt
                lastCommand = cmd

            case "C", "c":
                guard let x1 = readNumber(), let y1 = readNumber(),
                      let x2 = readNumber(), let y2 = readNumber(),
                      let x = readNumber(), let y = readNumber() else { idx = count; break }
                let rel = (cmd == "c")
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastControl = c2
                lastCommand = cmd

            case "S", "s":
                guard let x2 = readNumber(), let y2 = readNumber(),
                      let x = readNumber(), let y = readNumber() else { idx = count; break }
                let rel = (cmd == "s")
                let c1: CGPoint
                if lastCommand == "C" || lastCommand == "c" || lastCommand == "S" || lastCommand == "s" {
                    c1 = CGPoint(x: 2 * current.x - lastControl.x, y: 2 * current.y - lastControl.y)
                } else {
                    c1 = current
                }
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastControl = c2
                lastCommand = cmd

            case "Q", "q":
                guard let x1 = readNumber(), let y1 = readNumber(),
                      let x = readNumber(), let y = readNumber() else { idx = count; break }
                let rel = (cmd == "q")
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addQuadCurve(to: end, control: c1)
                current = end
                lastControl = c1
                lastCommand = cmd

            case "T", "t":
                guard let x = readNumber(), let y = readNumber() else { idx = count; break }
                let rel = (cmd == "t")
                let c1: CGPoint
                if lastCommand == "Q" || lastCommand == "q" || lastCommand == "T" || lastCommand == "t" {
                    c1 = CGPoint(x: 2 * current.x - lastControl.x, y: 2 * current.y - lastControl.y)
                } else {
                    c1 = current
                }
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addQuadCurve(to: end, control: c1)
                current = end
                lastControl = c1
                lastCommand = cmd

            case "A", "a":
                guard let rx = readNumber(), let ry = readNumber(),
                      let xAxisRot = readNumber(),
                      let largeArc = readFlag(), let sweep = readFlag(),
                      let x = readNumber(), let y = readNumber() else { idx = count; break }
                let end = (cmd == "a") ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                addSVGArc(
                    to: path,
                    from: current,
                    to: end,
                    rx: abs(rx),
                    ry: abs(ry),
                    xAxisRotationDegrees: xAxisRot,
                    largeArc: largeArc,
                    sweep: sweep
                )
                current = end
                lastControl = end
                lastCommand = cmd

            case "Z", "z":
                path.closeSubpath()
                current = subpathStart
                lastControl = subpathStart
                lastCommand = cmd
                cmd = " "

            default:
                idx += 1
            }
        }
        return path
    }

    /// Converts an SVG elliptical arc into cubic Bezier segments per the W3C SVG 1.1 F.6.5 implementation notes.
    private static func addSVGArc(
        to path: CGMutablePath,
        from p1: CGPoint,
        to p2: CGPoint,
        rx rawRx: Double,
        ry rawRy: Double,
        xAxisRotationDegrees: Double,
        largeArc: Bool,
        sweep: Bool
    ) {
        if p1 == p2 { return }
        if rawRx < 1e-6 || rawRy < 1e-6 {
            path.addLine(to: p2)
            return
        }

        let phi = xAxisRotationDegrees * .pi / 180.0
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)

        let dx2 = (p1.x - p2.x) * 0.5
        let dy2 = (p1.y - p2.y) * 0.5
        let x1p = cosPhi * dx2 + sinPhi * dy2
        let y1p = -sinPhi * dx2 + cosPhi * dy2

        var rx = rawRx
        var ry = rawRy
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1.0 {
            let s = sqrt(lambda)
            rx *= s
            ry *= s
        }

        let rxSq = rx * rx
        let rySq = ry * ry
        let x1pSq = x1p * x1p
        let y1pSq = y1p * y1p

        let num = max(0, rxSq * rySq - rxSq * y1pSq - rySq * x1pSq)
        let den = rxSq * y1pSq + rySq * x1pSq
        let coef = (largeArc == sweep ? -1.0 : 1.0) * sqrt(den > 1e-12 ? num / den : 0)
        let cxp = coef * (rx * y1p / ry)
        let cyp = coef * -(ry * x1p / rx)

        let cx = cosPhi * cxp - sinPhi * cyp + (p1.x + p2.x) * 0.5
        let cy = sinPhi * cxp + cosPhi * cyp + (p1.y + p2.y) * 0.5

        func vecAngle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy
            let len = sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy))
            guard len > 1e-12 else { return 0 }
            let clamped = max(-1.0, min(1.0, dot / len))
            var ang = acos(clamped)
            if ux * vy - uy * vx < 0 { ang = -ang }
            return ang
        }

        let ux = (x1p - cxp) / rx
        let uy = (y1p - cyp) / ry
        let vx = (-x1p - cxp) / rx
        let vy = (-y1p - cyp) / ry

        let theta1 = vecAngle(1, 0, ux, uy)
        var dTheta = vecAngle(ux, uy, vx, vy)
        if !sweep && dTheta > 0 { dTheta -= 2 * .pi }
        if sweep && dTheta < 0 { dTheta += 2 * .pi }

        let segments = max(1, Int(ceil(abs(dTheta) / (.pi / 2.0))))
        let delta = dTheta / Double(segments)
        let alpha = (4.0 / 3.0) * tan(delta / 4.0)

        var t = theta1
        for _ in 0..<segments {
            let tNext = t + delta
            let cosT = cos(t), sinT = sin(t)
            let cosN = cos(tNext), sinN = sin(tNext)

            let e1x = cosT - alpha * sinT
            let e1y = sinT + alpha * cosT
            let e2x = cosN + alpha * sinN
            let e2y = sinN - alpha * cosN

            func mapPoint(_ x: Double, _ y: Double) -> CGPoint {
                let px = rx * x
                let py = ry * y
                return CGPoint(
                    x: cosPhi * px - sinPhi * py + cx,
                    y: sinPhi * px + cosPhi * py + cy
                )
            }

            path.addCurve(
                to: mapPoint(cosN, sinN),
                control1: mapPoint(e1x, e1y),
                control2: mapPoint(e2x, e2y)
            )
            t = tNext
        }
    }
}
