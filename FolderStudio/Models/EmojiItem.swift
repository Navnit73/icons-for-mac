import Foundation

public enum EmojiCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case smileys = "Smileys & Emotions"
    case people = "People"
    case animals = "Animals & Nature"
    case food = "Food & Drinks"
    case travel = "Travel & Places"
    case activities = "Activities"
    case objects = "Objects"
    case technology = "Technology"
    case symbols = "Symbols"
    case flags = "Flags"
    case work = "Work"
    case education = "Education"
    case finance = "Finance"
    case development = "Development"
    case entertainment = "Entertainment"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .smileys: return "face.smiling"
        case .people: return "person.2"
        case .animals: return "leaf"
        case .food: return "cup.and.saucer"
        case .travel: return "airplane"
        case .activities: return "figure.run"
        case .objects: return "cube"
        case .technology: return "laptopcomputer"
        case .symbols: return "sparkle"
        case .flags: return "flag"
        case .work: return "briefcase"
        case .education: return "graduationcap"
        case .finance: return "dollarsign.circle"
        case .development: return "chevron.left.forwardslash.chevron.right"
        case .entertainment: return "gamecontroller"
        }
    }
}

public struct EmojiItem: Identifiable, Hashable, Sendable {
    public var id: String { "\(category.rawValue)-\(character)" }
    public let character: String
    public let name: String
    public let keywords: [String]
    public let category: EmojiCategory

    public init(character: String, name: String, keywords: [String], category: EmojiCategory) {
        self.character = character
        self.name = name
        self.keywords = keywords
        self.category = category
    }

    /// Computes canonical Twemoji SVG codepoint string (lowercase hex joined by '-', stripping standalone FE0F when absent of ZWJ).
    public var twemojiCodepoint: String {
        let scalars = character.unicodeScalars.map(\.value)
        let hasZWJ = scalars.contains(0x200D)
        let filtered = hasZWJ ? scalars : scalars.filter { $0 != 0xFE0F }
        return filtered.map { String(format: "%x", $0) }.joined(separator: "-")
    }

    public func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return true }
        if character.contains(q) { return true }
        if name.lowercased().contains(q) { return true }
        if category.rawValue.lowercased().contains(q) { return true }
        return keywords.contains { $0.lowercased().contains(q) }
    }
}
