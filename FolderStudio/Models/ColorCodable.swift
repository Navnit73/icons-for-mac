import AppKit
import SwiftUI

public struct CodableColor: Codable, Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }

    public init(hex: String, alpha: Double = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        switch cleaned.count {
        case 6:
            self.red = Double((value >> 16) & 0xFF) / 255.0
            self.green = Double((value >> 8) & 0xFF) / 255.0
            self.blue = Double(value & 0xFF) / 255.0
            self.alpha = alpha
        case 8:
            self.red = Double((value >> 24) & 0xFF) / 255.0
            self.green = Double((value >> 16) & 0xFF) / 255.0
            self.blue = Double((value >> 8) & 0xFF) / 255.0
            self.alpha = Double(value & 0xFF) / 255.0
        default:
            self.red = 0.23
            self.green = 0.16
            self.blue = 0.80
            self.alpha = alpha
        }
    }

    public init(nsColor: NSColor) {
        let rgb = nsColor.usingColorSpace(.sRGB) ?? nsColor
        self.red = Double(rgb.redComponent)
        self.green = Double(rgb.greenComponent)
        self.blue = Double(rgb.blueComponent)
        self.alpha = Double(rgb.alphaComponent)
    }

    public init(swiftUIColor: Color) {
        self.init(nsColor: NSColor(swiftUIColor))
    }

    public var nsColor: NSColor {
        NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public var cgColor: CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    public var hexString: String {
        let r = Int(round(red * 255))
        let g = Int(round(green * 255))
        let b = Int(round(blue * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    public func darkened(by amount: Double) -> CodableColor {
        CodableColor(
            red: max(0, red * (1.0 - amount)),
            green: max(0, green * (1.0 - amount)),
            blue: max(0, blue * (1.0 - amount)),
            alpha: alpha
        )
    }

    public func lightened(by amount: Double) -> CodableColor {
        CodableColor(
            red: min(1, red + (1.0 - red) * amount),
            green: min(1, green + (1.0 - green) * amount),
            blue: min(1, blue + (1.0 - blue) * amount),
            alpha: alpha
        )
    }

    public func withAlpha(_ newAlpha: Double) -> CodableColor {
        CodableColor(red: red, green: green, blue: blue, alpha: newAlpha)
    }

    // Signature Folder Studio palette presets
    public static let pureWhite = CodableColor(hex: "#FFFFFF")
    public static let deepIndigo = CodableColor(hex: "#3B28CC")
    public static let richBlack = CodableColor(hex: "#0A0A0F")
    public static let warmAmber = CodableColor(hex: "#F59E0B")
    public static let macBlue = CodableColor(hex: "#3B9EFF")
    public static let clear = CodableColor(red: 0, green: 0, blue: 0, alpha: 0)
}
