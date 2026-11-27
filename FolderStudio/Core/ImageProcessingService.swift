import AppKit
import CoreGraphics
import CoreImage
import CoreText
import Foundation
import ImageIO
import Vision

public enum ImageProcessingError: LocalizedError, Sendable {
    case unsupportedFormat(String)
    case corruptedImage(String)
    case fileNotReadable(String)
    case copyFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedFormat(ext):
            return "Unsupported image format '.\(ext)'. Supported formats: PNG, JPG, JPEG, HEIC, WEBP, SVG, TIFF."
        case let .corruptedImage(name):
            return "The image file \"\(name)\" appears to be corrupted or could not be decoded."
        case let .fileNotReadable(name):
            return "Could not read \"\(name)\". Check file permissions and try again."
        case let .copyFailed(msg):
            return "Could not save a non-destructive copy of the image: \(msg)"
        }
    }
}

public struct ImportedImageResult: Sendable {
    public let originalFilename: String
    public let relativePath: String
    public let fileExtension: String
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let fileSizeBytes: Int
}

/// Core Graphics + Core Image + Vision engine that imports user images non-destructively,
/// removes backgrounds, renders all 6 macOS folder styles, and composites multi-layer 512x512 icons.
public final class ImageProcessingService: @unchecked Sendable {
    public static let supportedExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "webp", "svg", "tiff", "tif"]

    public let database: FolderStudioDatabase
    public let svgService: SVGRenderingService
    public let emojiService: EmojiRenderingService

    private let ciContext: CIContext
    private let previewMemoryCache = NSCache<NSString, NSImage>()
    private let decodedImageCache = NSCache<NSString, CGImage>()
    private let bgRemovedCache = NSCache<NSString, CGImage>()

    public init(
        database: FolderStudioDatabase,
        svgService: SVGRenderingService = .shared,
        emojiService: EmojiRenderingService = .shared
    ) {
        self.database = database
        self.svgService = svgService
        self.emojiService = emojiService
        self.ciContext = CIContext(options: [.useSoftwareRenderer: false, .highQualityDownsample: true])
        self.previewMemoryCache.countLimit = 500
        self.decodedImageCache.countLimit = 80
        self.bgRemovedCache.countLimit = 40
    }

    // MARK: - Non-Destructive Image Import

    /// Copies the user's source image untouched into Folder Studio's Application Support library
    /// and validates that it decodes properly. Never modifies or overwrites the user's original file.
    public func importImage(from sourceURL: URL) throws -> ImportedImageResult {
        let ext = sourceURL.pathExtension.lowercased()
        guard Self.supportedExtensions.contains(ext) else {
            throw ImageProcessingError.unsupportedFormat(ext)
        }
        guard FileManager.default.isReadableFile(atPath: sourceURL.path) else {
            throw ImageProcessingError.fileNotReadable(sourceURL.lastPathComponent)
        }

        let fileSize = (try? sourceURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let dimensions: (Int, Int)

        if ext == "svg" {
            guard let data = try? Data(contentsOf: sourceURL),
                  let cg = svgService.renderSVGToCGImage(data: data, size: CGSize(width: 512, height: 512)) else {
                throw ImageProcessingError.corruptedImage(sourceURL.lastPathComponent)
            }
            dimensions = (cg.width, cg.height)
        } else {
            guard let src = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
                  CGImageSourceGetCount(src) > 0,
                  let decoded = decodeDownsampledImage(from: sourceURL, maxDimension: 1024) else {
                throw ImageProcessingError.corruptedImage(sourceURL.lastPathComponent)
            }
            let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
            let w = (props?[kCGImagePropertyPixelWidth] as? Int) ?? decoded.width
            let h = (props?[kCGImagePropertyPixelHeight] as? Int) ?? decoded.height
            dimensions = (w, h)
        }

        let uniqueName = "\(UUID().uuidString).\(ext)"
        let destURL = database.resolveUploadedImageURL(relativePath: uniqueName)
        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
        } catch {
            throw ImageProcessingError.copyFailed(error.localizedDescription)
        }

        return ImportedImageResult(
            originalFilename: sourceURL.lastPathComponent,
            relativePath: uniqueName,
            fileExtension: ext,
            pixelWidth: dimensions.0,
            pixelHeight: dimensions.1,
            fileSizeBytes: fileSize
        )
    }

    /// Loads a stored image efficiently, downsampling very large images so memory stays bounded.
    public func loadCGImage(relativePath: String, maxDimension: Int = 1024) -> CGImage? {
        let key = "\(relativePath)_\(maxDimension)" as NSString
        if let cached = decodedImageCache.object(forKey: key) {
            return cached
        }
        let url = database.resolveUploadedImageURL(relativePath: relativePath)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }

        let cg: CGImage?
        if url.pathExtension.lowercased() == "svg" {
            if let data = try? Data(contentsOf: url) {
                cg = svgService.renderSVGToCGImage(data: data, size: CGSize(width: maxDimension, height: maxDimension))
            } else {
                cg = nil
            }
        } else {
            cg = decodeDownsampledImage(from: url, maxDimension: maxDimension)
        }
        if let cg {
            decodedImageCache.setObject(cg, forKey: key)
        }
        return cg
    }

    public func loadThumbnail(relativePath: String, dimension: Int = 256) -> NSImage? {
        guard let cg = loadCGImage(relativePath: relativePath, maxDimension: dimension) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: dimension, height: dimension))
    }

    private func decodeDownsampledImage(from url: URL, maxDimension: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension
        ]
        if let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return thumb
        }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    // MARK: - Background Removal (Vision + Corner-Chroma Fallback)

    public func removeBackground(from image: CGImage, cacheKey: String? = nil) -> CGImage {
        if let cacheKey, let cached = bgRemovedCache.object(forKey: cacheKey as NSString) {
            return cached
        }

        // Primary: Apple Vision Foreground Instance Mask (macOS 14+)
        if let visionResult = removeBackgroundUsingVision(image) {
            if let cacheKey { bgRemovedCache.setObject(visionResult, forKey: cacheKey as NSString) }
            return visionResult
        }

        // Fallback for flat graphics/logos where Vision finds no photographic subject: corner color chroma removal
        let chromaResult = removeUniformCornerBackground(from: image) ?? image
        if let cacheKey { bgRemovedCache.setObject(chromaResult, forKey: cacheKey as NSString) }
        return chromaResult
    }

    private func removeBackgroundUsingVision(_ cgImage: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
            guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
                return nil
            }
            let maskedBuffer = try observation.generateMaskedImage(
                ofInstances: observation.allInstances,
                from: handler,
                croppedToInstancesExtent: false
            )
            let ciImage = CIImage(cvPixelBuffer: maskedBuffer)
            return ciContext.createCGImage(ciImage, from: ciImage.extent)
        } catch {
            return nil
        }
    }

    private func removeUniformCornerBackground(from cgImage: CGImage) -> CGImage? {
        let width = cgImage.width
        let height = cgImage.height
        guard width > 4, height > 4 else { return nil }

        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        // Sample 4 corners; if already transparent, return original untouched.
        let corners = [
            0,
            (width - 1) * 4,
            (height - 1) * bytesPerRow,
            (height - 1) * bytesPerRow + (width - 1) * 4
        ]
        let alphaSum = corners.reduce(0) { $0 + Int(pixels[$1 + 3]) }
        if alphaSum < 500 {
            return cgImage
        }

        let refR = corners.reduce(0) { $0 + Int(pixels[$1]) } / 4
        let refG = corners.reduce(0) { $0 + Int(pixels[$1 + 1]) } / 4
        let refB = corners.reduce(0) { $0 + Int(pixels[$1 + 2]) } / 4

        let threshold = 42.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let dr = Double(Int(pixels[i]) - refR)
            let dg = Double(Int(pixels[i + 1]) - refG)
            let db = Double(Int(pixels[i + 2]) - refB)
            let dist = sqrt(dr * dr + dg * dg + db * db)
            if dist < threshold {
                let feather = max(0.0, (dist - threshold * 0.55) / (threshold * 0.45))
                let factor = min(1.0, feather)
                pixels[i] = UInt8(Double(pixels[i]) * factor)
                pixels[i + 1] = UInt8(Double(pixels[i + 1]) * factor)
                pixels[i + 2] = UInt8(Double(pixels[i + 2]) * factor)
                pixels[i + 3] = UInt8(Double(pixels[i + 3]) * factor)
            }
        }
        return ctx.makeImage()
    }

    // MARK: - Caching & Async Rendering

    public func clearPreviewCaches() {
        previewMemoryCache.removeAllObjects()
        decodedImageCache.removeAllObjects()
        bgRemovedCache.removeAllObjects()
        database.clearPreviewDiskCache()
    }

    public func renderDocument(_ document: IconDocument, pixelDimension: Int = 512, useCache: Bool = true) -> NSImage {
        let cacheKey = "\(document.cacheKey)_\(pixelDimension)" as NSString
        if useCache, let mem = previewMemoryCache.object(forKey: cacheKey) {
            return mem
        }

        let diskURL = database.previewCacheDirectory.appendingPathComponent("\(cacheKey).png")
        if useCache, pixelDimension <= 256, let data = try? Data(contentsOf: diskURL), let img = NSImage(data: data) {
            previewMemoryCache.setObject(img, forKey: cacheKey)
            return img
        }

        let rendered = compositeDocument(document, pixelDimension: pixelDimension)
        if useCache {
            previewMemoryCache.setObject(rendered, forKey: cacheKey)
            if pixelDimension <= 256, let png = FolderIconService.encodeHighResPNG(from: rendered, dimension: pixelDimension) {
                try? png.write(to: diskURL, options: .atomic)
            }
        }
        return rendered
    }

    public func renderLibraryIcon(_ item: IconItem, pixelDimension: Int = 256) -> NSImage {
        let key = "lib_\(item.id)_\(pixelDimension)" as NSString
        if let cached = previewMemoryCache.object(forKey: key) {
            return cached
        }
        let diskURL = database.previewCacheDirectory.appendingPathComponent("lib_\(item.id)_\(pixelDimension).png")
        if pixelDimension <= 256, let data = try? Data(contentsOf: diskURL), let img = NSImage(data: data) {
            previewMemoryCache.setObject(img, forKey: key)
            return img
        }
        let img = compositeDocument(item.toIconDocument(), pixelDimension: pixelDimension)
        previewMemoryCache.setObject(img, forKey: key)
        if pixelDimension <= 256, let png = FolderIconService.encodeHighResPNG(from: img, dimension: pixelDimension) {
            try? png.write(to: diskURL, options: .atomic)
        }
        return img
    }

    // MARK: - 512x512 Multi-Layer Core Graphics Compositor

    private func compositeDocument(_ document: IconDocument, pixelDimension: Int) -> NSImage {
        let dim = max(32, pixelDimension)
        let size = CGSize(width: dim, height: dim)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: dim,
            height: dim,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return NSImage(size: size)
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Scale logical 512x512 coordinates into target pixel dimensions.
        let unitScale = CGFloat(dim) / 512.0
        ctx.saveGState()
        // Flip Y so y=0 is top, y=512 is bottom (matches SwiftUI canvas drag coordinates)
        ctx.translateBy(x: 0, y: CGFloat(dim))
        ctx.scaleBy(x: unitScale, y: -unitScale)

        for layer in document.layers where layer.isVisible {
            drawLayer(layer, in: ctx)
        }

        ctx.restoreGState()

        guard let cg = ctx.makeImage() else { return NSImage(size: size) }
        return NSImage(cgImage: cg, size: NSSize(width: dim, height: dim))
    }

    private func drawLayer(_ layer: IconLayer, in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.setAlpha(CGFloat(max(0, min(1, layer.opacity))))

        // Apply glow or drop shadow around the layer output
        if layer.glow.enabled {
            let glowCol = layer.glow.color.withAlpha(layer.glow.opacity).cgColor
            ctx.setShadow(offset: .zero, blur: CGFloat(layer.glow.radius), color: glowCol)
        } else if layer.dropShadow.enabled {
            let shCol = layer.dropShadow.color.withAlpha(layer.dropShadow.opacity).cgColor
            // Note: because CTM is flipped vertically, positive shadow offsetY in canvas space needs negative CG shadow height
            ctx.setShadow(
                offset: CGSize(width: layer.dropShadow.offsetX, height: -layer.dropShadow.offsetY),
                blur: CGFloat(layer.dropShadow.radius),
                color: shCol
            )
        }

        if layer.blurRadius > 0.2 {
            // Render layer isolated, apply CIGaussianBlur, then draw into ctx
            if let blurred = renderLayerIsolatedWithBlur(layer) {
                drawCGImageTopDown(blurred, in: CGRect(x: 0, y: 0, width: 512, height: 512), ctx: ctx)
                return
            }
        }

        drawLayerGeometry(layer, in: ctx)
    }

    private func renderLayerIsolatedWithBlur(_ layer: IconLayer) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let off = CGContext(
            data: nil,
            width: 512,
            height: 512,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        off.translateBy(x: 0, y: 512)
        off.scaleBy(x: 1, y: -1)
        drawLayerGeometry(layer, in: off)
        guard let raw = off.makeImage() else { return nil }
        let ci = CIImage(cgImage: raw)
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: layer.blurRadius])
        return ciContext.createCGImage(ci, from: CGRect(x: 0, y: 0, width: 512, height: 512))
    }

    private func drawLayerGeometry(_ layer: IconLayer, in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let centerX = 256.0 + layer.offsetX
        let centerY = 256.0 + layer.offsetY
        ctx.translateBy(x: centerX, y: centerY)
        if layer.rotation != 0 {
            ctx.rotate(by: CGFloat(layer.rotation * .pi / 180.0))
        }
        if layer.scale != 1.0 {
            ctx.scaleBy(x: CGFloat(layer.scale), y: CGFloat(layer.scale))
        }
        ctx.translateBy(x: -256.0, y: -256.0)

        switch layer.kind {
        case .background:
            drawBackgroundLayer(layer, in: ctx)
        case .folder:
            drawFolderChassis(
                style: layer.folderStyle,
                primary: layer.folderPrimaryColor,
                secondary: layer.folderSecondaryColor,
                tabColor: layer.folderTabColor,
                border: layer.border,
                innerShadow: layer.innerShadow,
                in: ctx
            )
        case .image:
            drawUploadedImageLayer(layer, in: ctx)
        case .svgIcon:
            drawSVGLayer(layer, in: ctx)
        case .emoji:
            drawEmojiLayer(layer, in: ctx)
        case .text:
            drawTextLayer(layer, in: ctx)
        case .shape:
            drawShapeLayer(layer, in: ctx)
        case .badge:
            drawBadgeLayer(layer, in: ctx)
        }
    }

    // MARK: - Background Layer

    private func drawBackgroundLayer(_ layer: IconLayer, in ctx: CGContext) {
        let cfg = layer.background
        guard cfg.fillKind != .transparent else { return }

        let inset: CGFloat = 24
        let rect = CGRect(x: inset, y: inset, width: 512 - inset * 2, height: 512 - inset * 2)
        let radius = CGFloat(min(max(cfg.cornerRadius, 0), rect.width * 0.5))
        let clipPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        ctx.saveGState()
        ctx.addPath(clipPath)
        ctx.clip()

        let cs = CGColorSpaceCreateDeviceRGB()
        switch cfg.fillKind {
        case .transparent:
            break
        case .solid:
            ctx.setFillColor(cfg.primaryColor.cgColor)
            ctx.fill(rect)
        case .linearGradient:
            let colors = [cfg.primaryColor.cgColor, cfg.secondaryColor.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1]) {
                let rad = cfg.gradientAngle * .pi / 180.0
                let dx = cos(rad) * 256.0
                let dy = sin(rad) * 256.0
                ctx.drawLinearGradient(
                    grad,
                    start: CGPoint(x: 256 - dx, y: 256 - dy),
                    end: CGPoint(x: 256 + dx, y: 256 + dy),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }
        case .radialGradient:
            let colors = [cfg.primaryColor.cgColor, cfg.secondaryColor.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1]) {
                ctx.drawRadialGradient(
                    grad,
                    startCenter: CGPoint(x: 256, y: 210),
                    startRadius: 12,
                    endCenter: CGPoint(x: 256, y: 256),
                    endRadius: 310,
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }
        case .pattern:
            ctx.setFillColor(cfg.primaryColor.cgColor)
            ctx.fill(rect)
            drawPattern(cfg.patternKind, accent: cfg.secondaryColor, in: rect, ctx: ctx)
        }

        ctx.restoreGState()

        if layer.border.enabled && layer.border.width > 0 {
            ctx.saveGState()
            ctx.addPath(clipPath)
            ctx.setStrokeColor(layer.border.color.cgColor)
            ctx.setLineWidth(CGFloat(layer.border.width))
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private func drawPattern(_ kind: PatternKind, accent: CodableColor, in rect: CGRect, ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        let color = accent.withAlpha(0.24).cgColor

        switch kind {
        case .dots:
            ctx.setFillColor(color)
            let step: CGFloat = 28
            for y in stride(from: rect.minY + 14, to: rect.maxY, by: step) {
                for x in stride(from: rect.minX + 14, to: rect.maxX, by: step) {
                    ctx.fillEllipse(in: CGRect(x: x - 4, y: y - 4, width: 8, height: 8))
                }
            }
        case .grid:
            ctx.setStrokeColor(color)
            ctx.setLineWidth(2)
            let step: CGFloat = 32
            for x in stride(from: rect.minX, through: rect.maxX, by: step) {
                ctx.move(to: CGPoint(x: x, y: rect.minY))
                ctx.addLine(to: CGPoint(x: x, y: rect.maxY))
            }
            for y in stride(from: rect.minY, through: rect.maxY, by: step) {
                ctx.move(to: CGPoint(x: rect.minX, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
            ctx.strokePath()
        case .diagonalStripes:
            ctx.setStrokeColor(color)
            ctx.setLineWidth(12)
            for offset in stride(from: -512.0, through: 1024.0, by: 38.0) {
                ctx.move(to: CGPoint(x: offset, y: rect.minY))
                ctx.addLine(to: CGPoint(x: offset + rect.height, y: rect.maxY))
            }
            ctx.strokePath()
        case .rings:
            ctx.setStrokeColor(color)
            ctx.setLineWidth(3)
            for r in stride(from: 36.0, through: 320.0, by: 36.0) {
                ctx.strokeEllipse(in: CGRect(x: 256 - r, y: 256 - r, width: r * 2, height: r * 2))
            }
        case .subtleNoise:
            ctx.setFillColor(accent.withAlpha(0.16).cgColor)
            var seed: UInt64 = 0x517CC1B727220A95
            for _ in 0..<750 {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let rx = rect.minX + CGFloat(seed % UInt64(rect.width))
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let ry = rect.minY + CGFloat(seed % UInt64(rect.height))
                ctx.fill(CGRect(x: rx, y: ry, width: 3, height: 3))
            }
        }
    }

    // MARK: - Authentic macOS Folder Chassis Renderer (All 6 Styles)

    public func makeFolderFrontPath(style: FolderChassisStyle) -> CGPath {
        let corner: CGFloat = (style == .rounded || style == .threeD) ? 38 : (style == .flat ? 20 : 28)
        let frontRect = CGRect(x: 42, y: 150, width: 428, height: 294)
        return CGPath(roundedRect: frontRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
    }

    private func makeFolderBackSilhouette(cornerRadius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let left: CGFloat = 42
        let right: CGFloat = 470
        let topTab: CGFloat = 88
        let tabEnd: CGFloat = 204
        let shoulderY: CGFloat = 132
        let bottom: CGFloat = 444
        let r = cornerRadius

        p.move(to: CGPoint(x: left, y: topTab + r))
        p.addQuadCurve(to: CGPoint(x: left + r, y: topTab), control: CGPoint(x: left, y: topTab))
        p.addLine(to: CGPoint(x: tabEnd - 24, y: topTab))
        p.addCurve(
            to: CGPoint(x: tabEnd + 26, y: shoulderY),
            control1: CGPoint(x: tabEnd + 2, y: topTab),
            control2: CGPoint(x: tabEnd + 4, y: shoulderY)
        )
        p.addLine(to: CGPoint(x: right - r, y: shoulderY))
        p.addQuadCurve(to: CGPoint(x: right, y: shoulderY + r), control: CGPoint(x: right, y: shoulderY))
        p.addLine(to: CGPoint(x: right, y: bottom - r))
        p.addQuadCurve(to: CGPoint(x: right - r, y: bottom), control: CGPoint(x: right, y: bottom))
        p.addLine(to: CGPoint(x: left + r, y: bottom))
        p.addQuadCurve(to: CGPoint(x: left, y: bottom - r), control: CGPoint(x: left, y: bottom))
        p.closeSubpath()
        return p
    }

    private func drawFolderChassis(
        style: FolderChassisStyle,
        primary: CodableColor,
        secondary: CodableColor,
        tabColor: CodableColor,
        border: BorderEffect,
        innerShadow: ShadowEffect,
        in ctx: CGContext
    ) {
        guard style != .none else { return }

        let cs = CGColorSpaceCreateDeviceRGB()
        let corner: CGFloat = (style == .rounded || style == .threeD) ? 38 : (style == .flat ? 20 : 28)
        let backPath = makeFolderBackSilhouette(cornerRadius: corner)
        let frontRect = CGRect(x: 42, y: 154, width: 428, height: 290)
        let frontPath = CGPath(roundedRect: frontRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // 1. Draw back tab & upper shell
        ctx.saveGState()
        ctx.addPath(backPath)
        ctx.clip()

        switch style {
        case .minimal:
            ctx.setFillColor(primary.withAlpha(0.14).cgColor)
            ctx.fill(CGRect(x: 36, y: 80, width: 440, height: 372))
        case .flat:
            ctx.setFillColor(tabColor.darkened(by: 0.14).cgColor)
            ctx.fill(CGRect(x: 36, y: 80, width: 440, height: 372))
        default:
            let backTop = tabColor.darkened(by: 0.08).cgColor
            let backBot = secondary.darkened(by: 0.16).cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [backTop, backBot] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: 88), end: CGPoint(x: 256, y: 240), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
        ctx.restoreGState()

        // 2. Crisp paper-sheet peek inside 3D / Classic / Glossy folders for authentic macOS realism
        if style == .threeD || style == .classic || style == .glossy {
            let sheetRect = CGRect(x: 68, y: 136, width: 376, height: 42)
            let sheetPath = CGPath(roundedRect: sheetRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 6, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.14))
            ctx.addPath(sheetPath)
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: style == .threeD ? 0.90 : 0.45))
            ctx.fillPath()
            ctx.restoreGState()
        }

        // 3. Draw front pocket body
        ctx.saveGState()
        // Clear inherited outer drop shadow while painting internal details
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.addPath(frontPath)
        ctx.clip()

        switch style {
        case .classic:
            let topCol = primary.lightened(by: 0.14).cgColor
            let midCol = primary.cgColor
            let botCol = secondary.cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [topCol, midCol, botCol] as CFArray, locations: [0, 0.48, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: frontRect.minY), end: CGPoint(x: 256, y: frontRect.maxY), options: [])
            }
            // Iconic macOS top rim bevel highlight & bottom subtle crease
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.34))
            ctx.fill(CGRect(x: frontRect.minX, y: frontRect.minY, width: frontRect.width, height: 3.5))
            ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.12))
            ctx.fill(CGRect(x: frontRect.minX, y: frontRect.maxY - 6, width: frontRect.width, height: 6))

        case .rounded:
            let topCol = primary.lightened(by: 0.10).cgColor
            let botCol = secondary.lightened(by: 0.04).cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [topCol, botCol] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 100, y: frontRect.minY), end: CGPoint(x: 410, y: frontRect.maxY), options: [])
            }
            // Soft pillowy inner highlight
            ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.35))
            ctx.setLineWidth(4)
            ctx.addPath(frontPath)
            ctx.strokePath()

        case .flat:
            ctx.setFillColor(primary.cgColor)
            ctx.fill(frontRect)
            // Clean architectural accent strip
            ctx.setFillColor(secondary.withAlpha(0.28).cgColor)
            ctx.fill(CGRect(x: frontRect.minX, y: frontRect.maxY - 14, width: frontRect.width, height: 14))

        case .threeD:
            // Studio directional gradient + extruded depth lip + overhead keylight
            let topCol = primary.lightened(by: 0.24).cgColor
            let midCol = primary.cgColor
            let botCol = secondary.darkened(by: 0.12).cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [topCol, midCol, botCol] as CFArray, locations: [0, 0.52, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 150, y: frontRect.minY), end: CGPoint(x: 340, y: frontRect.maxY), options: [])
            }
            // Radial top-left studio light
            if let radial = CGGradient(
                colorsSpace: cs,
                colors: [CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.32), CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0)] as CFArray,
                locations: [0, 1]
            ) {
                ctx.drawRadialGradient(
                    radial,
                    startCenter: CGPoint(x: 130, y: 185),
                    startRadius: 8,
                    endCenter: CGPoint(x: 160, y: 215),
                    endRadius: 240,
                    options: []
                )
            }
            // Extruded bottom thickness edge
            ctx.setFillColor(secondary.darkened(by: 0.28).withAlpha(0.7).cgColor)
            ctx.fill(CGRect(x: frontRect.minX, y: frontRect.maxY - 12, width: frontRect.width, height: 12))
            // Crisp specular top rim
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.45))
            ctx.fill(CGRect(x: frontRect.minX, y: frontRect.minY, width: frontRect.width, height: 4))

        case .minimal:
            ctx.setFillColor(primary.cgColor)
            ctx.fill(frontRect)
            // Subtle architectural stroke
            ctx.setStrokeColor(secondary.withAlpha(0.55).cgColor)
            ctx.setLineWidth(6)
            ctx.addPath(frontPath)
            ctx.strokePath()

        case .glossy:
            let topCol = primary.lightened(by: 0.16).cgColor
            let botCol = secondary.darkened(by: 0.10).cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [topCol, botCol] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: frontRect.minY), end: CGPoint(x: 256, y: frontRect.maxY), options: [])
            }
            // Curved glossy glass sweep across upper half
            let glossPath = CGMutablePath()
            glossPath.move(to: CGPoint(x: frontRect.minX, y: frontRect.minY))
            glossPath.addLine(to: CGPoint(x: frontRect.maxX, y: frontRect.minY))
            glossPath.addLine(to: CGPoint(x: frontRect.maxX, y: frontRect.minY + 108))
            glossPath.addQuadCurve(
                to: CGPoint(x: frontRect.minX, y: frontRect.minY + 148),
                control: CGPoint(x: 256, y: frontRect.minY + 178)
            )
            glossPath.closeSubpath()
            ctx.addPath(glossPath)
            ctx.clip()
            if let sheen = CGGradient(
                colorsSpace: cs,
                colors: [CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.46), CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.04)] as CFArray,
                locations: [0, 1]
            ) {
                ctx.drawLinearGradient(sheen, start: CGPoint(x: 256, y: frontRect.minY), end: CGPoint(x: 256, y: frontRect.minY + 165), options: [])
            }

        case .none:
            break
        }

        // Optional inner shadow effect
        if innerShadow.enabled {
            ctx.saveGState()
            ctx.setStrokeColor(innerShadow.color.withAlpha(innerShadow.opacity).cgColor)
            ctx.setLineWidth(CGFloat(max(2, innerShadow.radius * 0.7)))
            ctx.addPath(frontPath)
            ctx.strokePath()
            ctx.restoreGState()
        }

        ctx.restoreGState()

        // Minimal back outline stroke
        if style == .minimal {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.addPath(backPath)
            ctx.setStrokeColor(secondary.withAlpha(0.75).cgColor)
            ctx.setLineWidth(5)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Optional user border
        if border.enabled && border.width > 0 {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.addPath(backPath)
            ctx.setStrokeColor(border.color.cgColor)
            ctx.setLineWidth(CGFloat(border.width))
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    // MARK: - Uploaded Image Layer (Non-Destructive Adjustments & Masking)

    private func drawUploadedImageLayer(_ layer: IconLayer, in ctx: CGContext) {
        guard let relPath = layer.imageRelativePath,
              var cgImg = loadCGImage(relativePath: relPath, maxDimension: 1024) else {
            return
        }

        if layer.removeBackground {
            cgImg = removeBackground(from: cgImg, cacheKey: "bgrm_\(relPath)")
        }

        // Apply Core Image non-destructive brightness / contrast / saturation
        if abs(layer.brightness) > 0.005 || abs(layer.contrast - 1.0) > 0.005 || abs(layer.saturation - 1.0) > 0.005 {
            let ci = CIImage(cgImage: cgImg).applyingFilter("CIColorControls", parameters: [
                kCIInputBrightnessKey: layer.brightness,
                kCIInputContrastKey: layer.contrast,
                kCIInputSaturationKey: layer.saturation
            ])
            if let adjusted = ciContext.createCGImage(ci, from: ci.extent) {
                cgImg = adjusted
            }
        }

        let targetRect: CGRect
        let clipPath: CGPath?
        switch layer.maskShape {
        case .none:
            targetRect = CGRect(x: 96, y: 120, width: 320, height: 320)
            clipPath = nil
        case .square:
            targetRect = CGRect(x: 112, y: 158, width: 288, height: 264)
            clipPath = CGPath(rect: targetRect, transform: nil)
        case .roundedSquare:
            targetRect = CGRect(x: 112, y: 164, width: 288, height: 252)
            let cr = CGFloat(min(max(layer.maskCornerRadius, 0), min(targetRect.width, targetRect.height) * 0.5))
            clipPath = CGPath(roundedRect: targetRect, cornerWidth: cr, cornerHeight: cr, transform: nil)
        case .circle:
            targetRect = CGRect(x: 132, y: 168, width: 248, height: 248)
            clipPath = CGPath(ellipseIn: targetRect, transform: nil)
        case .folderFitted:
            targetRect = CGRect(x: 52, y: 162, width: 408, height: 274)
            clipPath = CGPath(roundedRect: targetRect, cornerWidth: 26, cornerHeight: 26, transform: nil)
        }

        ctx.saveGState()
        if let clipPath {
            ctx.addPath(clipPath)
            ctx.clip()
        }

        // Aspect-fill inside targetRect with user pan/zoom
        let imgW = CGFloat(cgImg.width)
        let imgH = CGFloat(cgImg.height)
        let zoom = CGFloat(max(0.25, layer.imageCropZoom))
        let baseScale: CGFloat
        if layer.maskShape == .none {
            baseScale = min(targetRect.width / max(imgW, 1), targetRect.height / max(imgH, 1))
        } else {
            baseScale = max(targetRect.width / max(imgW, 1), targetRect.height / max(imgH, 1))
        }
        let drawW = imgW * baseScale * zoom
        let drawH = imgH * baseScale * zoom
        let drawRect = CGRect(
            x: targetRect.midX - drawW * 0.5 + CGFloat(layer.imageCropOffsetX),
            y: targetRect.midY - drawH * 0.5 + CGFloat(layer.imageCropOffsetY),
            width: drawW,
            height: drawH
        )

        drawCGImageTopDown(cgImg, in: drawRect, ctx: ctx)
        ctx.restoreGState()

        if layer.border.enabled && layer.border.width > 0 {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            if let clipPath {
                ctx.addPath(clipPath)
            } else {
                ctx.addRect(targetRect)
            }
            ctx.setStrokeColor(layer.border.color.cgColor)
            ctx.setLineWidth(CGFloat(layer.border.width))
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    // MARK: - SVG Icon Layer

    private func drawSVGLayer(_ layer: IconLayer, in ctx: CGContext) {
        let iconDim: CGFloat = 196
        let renderSize = CGSize(width: 256, height: 256)
        let nsImage: NSImage?

        if let customRel = layer.svgCustomRelativePath {
            let url = database.resolveUploadedImageURL(relativePath: customRel)
            nsImage = svgService.renderSVGFile(
                at: url,
                size: renderSize,
                tintColor: layer.svgPreserveOriginalColors ? nil : layer.svgTintColor
            )
        } else if let coll = layer.svgCollection, let asset = layer.svgAssetName {
            nsImage = svgService.renderBundledIcon(
                collection: coll,
                name: asset,
                size: renderSize,
                tintColor: layer.svgTintColor,
                preserveOriginalColors: layer.svgPreserveOriginalColors
            )
        } else {
            nsImage = nil
        }

        guard let cg = nsImage?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let rect = CGRect(x: 256 - iconDim * 0.5, y: 256 - iconDim * 0.5, width: iconDim, height: iconDim)
        drawCGImageTopDown(cg, in: rect, ctx: ctx)
    }

    // MARK: - Emoji Layer

    private func drawEmojiLayer(_ layer: IconLayer, in ctx: CGContext) {
        let boxSize: CGFloat = 216
        let boxRect = CGRect(x: 256 - boxSize * 0.5, y: 256 - boxSize * 0.5, width: boxSize, height: boxSize)

        // Optional emoji backdrop shape
        if layer.emojiBackgroundShape != .none {
            let bgPath: CGPath
            switch layer.emojiBackgroundShape {
            case .none:
                bgPath = CGPath(rect: .zero, transform: nil)
            case .circle:
                bgPath = CGPath(ellipseIn: boxRect, transform: nil)
            case .roundedSquare:
                bgPath = CGPath(roundedRect: boxRect, cornerWidth: 38, cornerHeight: 38, transform: nil)
            case .squircle:
                bgPath = CGPath(roundedRect: boxRect, cornerWidth: 66, cornerHeight: 66, transform: nil)
            case .pill:
                let pillRect = CGRect(x: boxRect.minX - 24, y: boxRect.minY + 14, width: boxRect.width + 48, height: boxRect.height - 28)
                bgPath = CGPath(roundedRect: pillRect, cornerWidth: pillRect.height * 0.5, cornerHeight: pillRect.height * 0.5, transform: nil)
            }
            ctx.saveGState()
            ctx.addPath(bgPath)
            ctx.setFillColor(layer.emojiBackgroundColor.cgColor)
            ctx.fillPath()
            if layer.border.enabled && layer.border.width > 0 {
                ctx.setShadow(offset: .zero, blur: 0, color: nil)
                ctx.addPath(bgPath)
                ctx.setStrokeColor(layer.border.color.cgColor)
                ctx.setLineWidth(CGFloat(layer.border.width))
                ctx.strokePath()
            }
            ctx.restoreGState()
        }

        let emojiDim: CGFloat = layer.emojiBackgroundShape == .none ? 204 : 148
        if let emojiImg = emojiService.render(emoji: layer.emojiCharacter, provider: layer.emojiProvider, size: CGSize(width: 256, height: 256)),
           let cg = emojiImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let drawRect = CGRect(x: 256 - emojiDim * 0.5, y: 256 - emojiDim * 0.5, width: emojiDim, height: emojiDim)
            drawCGImageTopDown(cg, in: drawRect, ctx: ctx)
        }
    }

    // MARK: - Text Layer

    private func drawTextLayer(_ layer: IconLayer, in ctx: CGContext) {
        guard !layer.text.isEmpty else { return }

        let nsWeight: NSFont.Weight
        switch layer.fontWeight {
        case .regular: nsWeight = .regular
        case .medium: nsWeight = .medium
        case .semibold: nsWeight = .semibold
        case .bold: nsWeight = .bold
        case .heavy: nsWeight = .heavy
        }

        let fontSize = CGFloat(max(10, layer.fontSize))
        let font: NSFont
        if layer.fontFamily == "SF Pro Rounded" || layer.fontFamily == "System Rounded" {
            let sys = NSFont.systemFont(ofSize: fontSize, weight: nsWeight)
            if let desc = sys.fontDescriptor.withDesign(.rounded), let rounded = NSFont(descriptor: desc, size: fontSize) {
                font = rounded
            } else {
                font = sys
            }
        } else if layer.fontFamily == "SF Mono" {
            font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: nsWeight)
        } else if let custom = NSFont(name: layer.fontFamily, size: fontSize) {
            font = custom
        } else {
            font = NSFont.systemFont(ofSize: fontSize, weight: nsWeight)
        }

        let paragraph = NSMutableParagraphStyle()
        switch layer.textAlignment {
        case .leading: paragraph.alignment = .left
        case .center: paragraph.alignment = .center
        case .trailing: paragraph.alignment = .right
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: layer.textColor.nsColor,
            .paragraphStyle: paragraph
        ]
        let attrStr = NSAttributedString(string: layer.text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        let bounds = CTLineGetBoundsWithOptions(line, [.useOpticalBounds])

        // Flip back right-side-up for CoreText drawing
        ctx.saveGState()
        ctx.translateBy(x: 0, y: 512)
        ctx.scaleBy(x: 1, y: -1)

        let drawX: CGFloat
        switch layer.textAlignment {
        case .leading: drawX = 76
        case .center: drawX = 256 - bounds.width * 0.5 - bounds.origin.x
        case .trailing: drawX = 436 - bounds.width - bounds.origin.x
        }
        let drawY = 256 - bounds.height * 0.5 - bounds.origin.y

        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: drawX, y: drawY)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    // MARK: - Geometric Illustration Shape Layer

    private func drawShapeLayer(_ layer: IconLayer, in ctx: CGContext) {
        let size: CGFloat = 188
        let rect = CGRect(x: 256 - size * 0.5, y: 256 - size * 0.5, width: size, height: size)
        let path: CGPath

        switch layer.shapeKind {
        case .circle:
            path = CGPath(ellipseIn: rect, transform: nil)
        case .roundedRect:
            path = CGPath(roundedRect: rect, cornerWidth: 36, cornerHeight: 36, transform: nil)
        case .pill:
            let pRect = CGRect(x: rect.minX - 26, y: rect.minY + 34, width: rect.width + 52, height: rect.height - 68)
            path = CGPath(roundedRect: pRect, cornerWidth: pRect.height * 0.5, cornerHeight: pRect.height * 0.5, transform: nil)
        case .diamond:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 256, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: 256))
            p.addLine(to: CGPoint(x: 256, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: 256))
            p.closeSubpath()
            path = p
        case .hexagon:
            let p = CGMutablePath()
            let r = size * 0.5
            for i in 0..<6 {
                let angle = Double(i) * (.pi / 3.0) - .pi / 6.0
                let pt = CGPoint(x: 256 + cos(angle) * r, y: 256 + sin(angle) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            path = p
        case .star:
            let p = CGMutablePath()
            let outer = size * 0.5
            let inner = size * 0.22
            for i in 0..<10 {
                let r = (i % 2 == 0) ? outer : inner
                let angle = Double(i) * (.pi / 5.0) - .pi / 2.0
                let pt = CGPoint(x: 256 + cos(angle) * r, y: 256 + sin(angle) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            path = p
        }

        ctx.saveGState()
        ctx.addPath(path)
        ctx.setFillColor(layer.shapeFillColor.cgColor)
        ctx.fillPath()
        if layer.border.enabled && layer.border.width > 0 {
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.addPath(path)
            ctx.setStrokeColor(layer.border.color.cgColor)
            ctx.setLineWidth(CGFloat(layer.border.width))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    // MARK: - Badge Layer

    private func drawBadgeLayer(_ layer: IconLayer, in ctx: CGContext) {
        let label = layer.badgeText.isEmpty ? "NEW" : layer.badgeText
        let font = NSFont.systemFont(ofSize: 34, weight: .heavy)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: layer.badgeTextColor.nsColor
        ]
        let attrStr = NSAttributedString(string: label, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        let textBounds = CTLineGetBoundsWithOptions(line, [.useOpticalBounds])

        let padX: CGFloat = 24
        let padY: CGFloat = 14
        let pillW = max(76, textBounds.width + padX * 2)
        let pillH = max(56, textBounds.height + padY * 2)
        let pillRect = CGRect(x: 256 - pillW * 0.5, y: 256 - pillH * 0.5, width: pillW, height: pillH)
        let pillPath = CGPath(roundedRect: pillRect, cornerWidth: pillH * 0.5, cornerHeight: pillH * 0.5, transform: nil)

        ctx.saveGState()
        ctx.addPath(pillPath)
        ctx.setFillColor(layer.badgeBackgroundColor.cgColor)
        ctx.fillPath()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.addPath(pillPath)
        ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.45))
        ctx.setLineWidth(3)
        ctx.strokePath()

        // Draw badge label right-side-up
        ctx.translateBy(x: 0, y: 512)
        ctx.scaleBy(x: 1, y: -1)
        let tx = 256 - textBounds.width * 0.5 - textBounds.origin.x
        let ty = 256 - textBounds.height * 0.5 - textBounds.origin.y
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: tx, y: ty)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    // MARK: - Helper

    private func drawCGImageTopDown(_ image: CGImage, in rect: CGRect, ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
        ctx.restoreGState()
    }
}
