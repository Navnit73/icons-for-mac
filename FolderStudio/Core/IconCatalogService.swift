import Foundation

/// Provides the built-in curated library of 320+ macOS folder icon compositions across all 10 collections
/// plus smart folder-name-to-icon matching for Bulk Customization.
public final class IconCatalogService: @unchecked Sendable {
    public static let shared = IconCatalogService()

    public let allIcons: [IconItem]

    public init() {
        self.allIcons = Self.buildCatalog()
    }

    public func icons(in collection: IconCollection) -> [IconItem] {
        allIcons.filter { $0.collection == collection }
    }

    public func icon(withID id: String) -> IconItem? {
        allIcons.first { $0.id == id }
    }

    public func search(query: String, collection: IconCollection? = nil, style: FolderChassisStyle? = nil, onlyFree: Bool = false) -> [IconItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allIcons.filter { item in
            if let collection, item.collection != collection { return false }
            if let style, item.folderStyle != style { return false }
            if onlyFree && item.isPro { return false }
            if q.isEmpty { return true }
            if item.title.lowercased().contains(q) { return true }
            if item.collection.rawValue.lowercased().contains(q) { return true }
            if item.folderStyle.rawValue.lowercased().contains(q) { return true }
            return item.tags.contains { $0.lowercased().contains(q) }
        }
    }

    /// Default keyword -> iconID rules used for Bulk Editor auto-suggestions.
    public static let defaultBulkRules: [BulkMappingRule] = [
        BulkMappingRule(keyword: "project", iconID: "dev-code"),
        BulkMappingRule(keyword: "dev", iconID: "dev-terminal"),
        BulkMappingRule(keyword: "code", iconID: "dev-code"),
        BulkMappingRule(keyword: "git", iconID: "dev-git"),
        BulkMappingRule(keyword: "repo", iconID: "dev-git-pr"),
        BulkMappingRule(keyword: "frontend", iconID: "dev-frontend"),
        BulkMappingRule(keyword: "backend", iconID: "dev-backend"),
        BulkMappingRule(keyword: "api", iconID: "dev-api"),
        BulkMappingRule(keyword: "database", iconID: "dev-database"),
        BulkMappingRule(keyword: "sql", iconID: "dev-database"),
        BulkMappingRule(keyword: "photo", iconID: "per-photos"),
        BulkMappingRule(keyword: "picture", iconID: "per-photos"),
        BulkMappingRule(keyword: "image", iconID: "per-gallery"),
        BulkMappingRule(keyword: "screenshot", iconID: "per-gallery"),
        BulkMappingRule(keyword: "video", iconID: "per-videos"),
        BulkMappingRule(keyword: "movie", iconID: "per-movies"),
        BulkMappingRule(keyword: "music", iconID: "per-music"),
        BulkMappingRule(keyword: "audio", iconID: "per-headphones"),
        BulkMappingRule(keyword: "podcast", iconID: "per-headphones"),
        BulkMappingRule(keyword: "download", iconID: "per-downloads"),
        BulkMappingRule(keyword: "document", iconID: "pro-documents"),
        BulkMappingRule(keyword: "doc", iconID: "pro-documents"),
        BulkMappingRule(keyword: "finance", iconID: "pro-finance"),
        BulkMappingRule(keyword: "tax", iconID: "pro-receipts"),
        BulkMappingRule(keyword: "invoice", iconID: "pro-invoices"),
        BulkMappingRule(keyword: "bank", iconID: "pro-banking"),
        BulkMappingRule(keyword: "budget", iconID: "pro-wallet"),
        BulkMappingRule(keyword: "client", iconID: "pro-clients"),
        BulkMappingRule(keyword: "work", iconID: "pro-business"),
        BulkMappingRule(keyword: "business", iconID: "pro-business"),
        BulkMappingRule(keyword: "report", iconID: "pro-reports"),
        BulkMappingRule(keyword: "meeting", iconID: "pro-meetings"),
        BulkMappingRule(keyword: "marketing", iconID: "pro-marketing"),
        BulkMappingRule(keyword: "design", iconID: "cre-design"),
        BulkMappingRule(keyword: "figma", iconID: "cre-ui-systems"),
        BulkMappingRule(keyword: "ui", iconID: "cre-ui-systems"),
        BulkMappingRule(keyword: "art", iconID: "cre-artwork"),
        BulkMappingRule(keyword: "illustration", iconID: "cre-illustrations"),
        BulkMappingRule(keyword: "book", iconID: "edu-books"),
        BulkMappingRule(keyword: "course", iconID: "edu-courses"),
        BulkMappingRule(keyword: "study", iconID: "edu-university"),
        BulkMappingRule(keyword: "uni", iconID: "edu-university"),
        BulkMappingRule(keyword: "school", iconID: "edu-school"),
        BulkMappingRule(keyword: "note", iconID: "edu-notes"),
        BulkMappingRule(keyword: "research", iconID: "edu-research"),
        BulkMappingRule(keyword: "exam", iconID: "edu-exams"),
        BulkMappingRule(keyword: "game", iconID: "gam-games"),
        BulkMappingRule(keyword: "save", iconID: "gam-saves"),
        BulkMappingRule(keyword: "steam", iconID: "gam-launcher"),
        BulkMappingRule(keyword: "travel", iconID: "per-travel"),
        BulkMappingRule(keyword: "trip", iconID: "per-travel"),
        BulkMappingRule(keyword: "family", iconID: "per-family"),
        BulkMappingRule(keyword: "archive", iconID: "cls-graphite")
    ]

    public func suggestIcon(forFolderName name: String, customRules: [BulkMappingRule] = []) -> IconItem {
        let lower = name.lowercased()
        let combinedRules = customRules + Self.defaultBulkRules
        for rule in combinedRules {
            let kw = rule.keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !kw.isEmpty && lower.contains(kw), let found = icon(withID: rule.iconID) {
                return found
            }
        }
        // Fallback deterministic classic/3D color based on folder name hash
        let fallbacks = allIcons.filter { $0.collection == .classic || $0.collection == .threeD }
        let idx = abs(lower.hashValue) % max(fallbacks.count, 1)
        return fallbacks[idx]
    }

    // MARK: - Catalog Builder (320+ Curated Compositions)

    private static func buildCatalog() -> [IconItem] {
        var items: [IconItem] = []

        // ------------------------------------------------------------------
        // 1. CLASSIC COLLECTION (32 icons)
        // ------------------------------------------------------------------
        let classicColors: [(String, String, String, String, Bool)] = [
            ("cls-blue", "Classic Blue", "#3B9EFF", "blue macos default azure", false),
            ("cls-indigo", "Classic Deep Indigo", "#3B28CC", "indigo purple studio brand", false),
            ("cls-green", "Classic Green", "#22C55E", "green emerald nature", false),
            ("cls-yellow", "Classic Yellow", "#FACC15", "yellow gold bright", false),
            ("cls-amber", "Classic Amber", "#F59E0B", "amber warm gold orange", false),
            ("cls-red", "Classic Red", "#EF4444", "red crimson urgent", false),
            ("cls-purple", "Classic Purple", "#8B5CF6", "purple violet", false),
            ("cls-orange", "Classic Orange", "#F97316", "orange sunset", false),
            ("cls-grey", "Classic Grey", "#94A3B8", "grey gray silver neutral", false),
            ("cls-graphite", "Classic Graphite", "#475569", "graphite slate archive dark", false),
            ("cls-black", "Classic Obsidian Black", "#14141B", "black dark onyx", false),
            ("cls-white", "Classic Pure White", "#F4F5F9", "white clean apple light", false),
            ("cls-teal", "Classic Teal", "#14B8A6", "teal cyan aqua", true),
            ("cls-sky", "Classic Sky", "#0EA5E9", "sky blue ocean", true),
            ("cls-rose", "Classic Rose", "#F43F5E", "rose coral pink", true),
            ("cls-lime", "Classic Lime", "#84CC16", "lime citrus fresh", true),
            ("cls-cobalt", "Classic Cobalt", "#2563EB", "cobalt royal blue", true),
            ("cls-plum", "Classic Plum", "#7E22CE", "plum deep violet", true),
            ("cls-bronze", "Classic Bronze", "#B45309", "bronze copper warm", true),
            ("cls-emerald", "Classic Emerald", "#059669", "emerald forest green", true)
        ]
        for (id, title, hex, tags, isPro) in classicColors {
            let isLight = (id == "cls-white" || id == "cls-yellow")
            items.append(IconItem(
                id: id,
                title: title,
                collection: .classic,
                folderStyle: .classic,
                primaryColor: CodableColor(hex: hex),
                secondaryColor: isLight ? CodableColor(hex: "#CBD5E1") : nil,
                emblem: .none,
                emblemColor: isLight ? .richBlack : .pureWhite,
                tags: tags.split(separator: " ").map(String.init),
                isPro: isPro
            ))
        }
        // Classic Tonal Emblem Variants (12 more = 32 Classic)
        let classicEmblems: [(String, String, String, String, String, Bool)] = [
            ("cls-star-blue", "Blue Starred", "#3B9EFF", "lucide", "star", false),
            ("cls-heart-red", "Red Favorites", "#EF4444", "lucide", "heart", false),
            ("cls-lock-black", "Black Private", "#14141B", "lucide", "lock", true),
            ("cls-cloud-sky", "Sky Cloud", "#0EA5E9", "lucide", "cloud", true),
            ("cls-bolt-amber", "Amber Quick", "#F59E0B", "lucide", "zap", true),
            ("cls-home-indigo", "Indigo Home", "#3B28CC", "lucide", "house", false),
            ("cls-archive-grey", "Grey Archive", "#64748B", "lucide", "archive", true),
            ("cls-inbox-blue", "Blue Inbox", "#2563EB", "lucide", "inbox", true),
            ("cls-tag-green", "Green Tagged", "#16A34A", "lucide", "tag", true),
            ("cls-clock-orange", "Orange Recent", "#EA580C", "lucide", "clock", true),
            ("cls-shield-indigo", "Indigo Vault", "#312E81", "lucide", "shield", true),
            ("cls-bookmark-purple", "Purple Saved", "#7C3AED", "lucide", "bookmark", true)
        ]
        for (id, title, hex, coll, asset, isPro) in classicEmblems {
            items.append(IconItem(
                id: id,
                title: title,
                collection: .classic,
                folderStyle: .classic,
                primaryColor: CodableColor(hex: hex),
                emblem: .svg(collection: coll, asset: asset),
                emblemColor: CodableColor.pureWhite.withAlpha(0.92),
                tags: ["classic", title.lowercased(), asset],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 2. AESTHETIC COLLECTION (32 icons)
        // ------------------------------------------------------------------
        let aestheticBase: [(String, String, String, String, EmblemSpec, Bool)] = [
            ("aes-pastel-pink", "Pastel Pink", "#F9A8D4", "#9D174D", .none, false),
            ("aes-lavender", "Lavender Mist", "#C4B5FD", "#4C1D95", .none, false),
            ("aes-baby-blue", "Baby Blue", "#93C5FD", "#1E3A8A", .none, false),
            ("aes-mint", "Mint Green", "#86EFAC", "#14532D", .none, false),
            ("aes-peach", "Warm Peach", "#FDBA74", "#7C2D12", .none, false),
            ("aes-cream", "Soft Cream", "#FEF3C7", "#78350F", .none, false),
            ("aes-soft-purple", "Soft Purple", "#DDD6FE", "#3B28CC", .none, false),
            ("aes-blush", "Rosewater Blush", "#FECDD3", "#881337", .svg(collection: "lucide", asset: "heart"), false),
            ("aes-lilac-spark", "Lilac Sparkle", "#D8B4FE", "#581C87", .svg(collection: "lucide", asset: "sparkles"), true),
            ("aes-matcha", "Matcha Leaf", "#BBF7D0", "#166534", .svg(collection: "lucide", asset: "leaf"), true),
            ("aes-buttercream", "Buttercream Sun", "#FDE68A", "#92400E", .svg(collection: "lucide", asset: "sun"), true),
            ("aes-periwinkle", "Periwinkle Moon", "#BFDBFE", "#1E40AF", .svg(collection: "lucide", asset: "moon"), true),
            ("aes-apricot-star", "Apricot Star", "#FED7AA", "#9A3412", .svg(collection: "phosphor", asset: "star-duotone"), true),
            ("aes-sage-home", "Sage Sanctuary", "#A7F3D0", "#065F46", .svg(collection: "phosphor", asset: "house-duotone"), true),
            ("aes-cloud-mist", "Cloud Mist", "#E0F2FE", "#075985", .svg(collection: "phosphor", asset: "cloud-duotone"), true),
            ("aes-oat-coffee", "Oat Latte", "#F5E6D3", "#5C3A21", .svg(collection: "phosphor", asset: "coffee-duotone"), true),
            ("aes-orchid-cam", "Orchid Memories", "#F5D0FE", "#701A75", .svg(collection: "phosphor", asset: "camera-duotone"), true),
            ("aes-petal-music", "Petal Melodies", "#FBCFE8", "#831843", .svg(collection: "phosphor", asset: "music-notes-duotone"), true),
            ("aes-iris-book", "Iris Journal", "#C7D2FE", "#312E81", .svg(collection: "phosphor", asset: "book-open-duotone"), true),
            ("aes-pistachio-art", "Pistachio Studio", "#D9F99D", "#3F6212", .svg(collection: "phosphor", asset: "palette-duotone"), true),
            ("aes-coral-flame", "Coral Glow", "#FCA5A5", "#7F1D1D", .svg(collection: "phosphor", asset: "fire-duotone"), true),
            ("aes-aqua-planet", "Aqua Dream", "#99F6E4", "#115E59", .svg(collection: "phosphor", asset: "planet-duotone"), true),
            ("aes-wisteria-crown", "Wisteria Crown", "#E9D5FF", "#6B21A8", .svg(collection: "phosphor", asset: "crown-duotone"), true),
            ("aes-vanilla-heart", "Vanilla Love", "#FFF7ED", "#9A3412", .svg(collection: "phosphor", asset: "heart-duotone"), true),
            ("aes-sky-plane", "Skyline Escape", "#BAE6FD", "#0C4A6E", .svg(collection: "phosphor", asset: "airplane-tilt-duotone"), true),
            ("aes-melon-notes", "Melon Diary", "#FECACA", "#991B1B", .svg(collection: "phosphor", asset: "notebook-duotone"), true),
            ("aes-indigo-pastel", "Indigo Silk", "#A5B4FC", "#1E1B4B", .svg(collection: "phosphor", asset: "sparkle-duotone"), true),
            ("aes-lemon-bulb", "Lemon Ideas", "#FEF08A", "#854D0E", .svg(collection: "lucide", asset: "lightbulb"), true),
            ("aes-pearl-diamond", "Pearl Gem", "#F1F5F9", "#334155", .svg(collection: "tabler", asset: "diamond"), true),
            ("aes-rose-pen", "Rose Sketch", "#FDA4AF", "#881337", .svg(collection: "phosphor", asset: "pen-nib-duotone"), true),
            ("aes-mint-folder", "Mint Curated", "#6EE7B7", "#064E3B", .svg(collection: "phosphor", asset: "folder-star-duotone"), true),
            ("aes-amber-cream", "Honey Amber", "#FDE68A", "#B45309", .svg(collection: "phosphor", asset: "lightning-duotone"), true)
        ]
        for (id, title, bgHex, fgHex, emblem, isPro) in aestheticBase {
            let base = CodableColor(hex: bgHex)
            items.append(IconItem(
                id: id,
                title: title,
                collection: .aesthetic,
                folderStyle: .rounded,
                primaryColor: base,
                secondaryColor: base.darkened(by: 0.12),
                tabColor: base.darkened(by: 0.06),
                emblem: emblem,
                emblemColor: CodableColor(hex: fgHex),
                tags: ["aesthetic", "pastel", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 3. 3D FOLDER ICONS COLLECTION (32 icons)
        // ------------------------------------------------------------------
        let threeDSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, String?, Bool)] = [
            ("3d-indigo-studio", "3D Deep Indigo", .threeD, "#3B28CC", .none, nil, false),
            ("3d-amber-gold", "3D Warm Amber", .threeD, "#F59E0B", .none, nil, false),
            ("3d-obsidian", "3D Obsidian Black", .threeD, "#181822", .none, nil, false),
            ("3d-cobalt", "3D Cobalt Blue", .threeD, "#2563EB", .none, nil, false),
            ("3d-emerald", "3D Emerald", .threeD, "#10B981", .none, nil, false),
            ("3d-crimson", "3D Crimson", .threeD, "#E11D48", .none, nil, true),
            ("3d-violet", "3D Royal Violet", .threeD, "#7C3AED", .none, nil, true),
            ("3d-cyan", "3D Aqua Glass", .threeD, "#06B6D4", .none, nil, true),
            ("3d-glossy-indigo", "Glossy Indigo", .glossy, "#3B28CC", .none, nil, false),
            ("3d-glossy-amber", "Glossy Amber", .glossy, "#D97706", .none, nil, true),
            ("3d-glossy-azure", "Glossy Azure", .glossy, "#0284C7", .none, nil, true),
            ("3d-glossy-ruby", "Glossy Ruby", .glossy, "#DC2626", .none, nil, true),
            ("3d-glossy-jade", "Glossy Jade", .glossy, "#059669", .none, nil, true),
            ("3d-glossy-onyx", "Glossy Onyx", .glossy, "#111118", .none, nil, true),
            ("3d-glossy-rose", "Glossy Rose", .glossy, "#EC4899", .none, nil, true),
            ("3d-glossy-silver", "Glossy Titanium", .glossy, "#64748B", .none, nil, true),
            ("3d-rocket", "3D Launchpad", .threeD, "#3B28CC", .svg(collection: "phosphor", asset: "rocket-launch-fill"), "NEW", false),
            ("3d-star", "3D Starred", .threeD, "#F59E0B", .svg(collection: "phosphor", asset: "star-fill"), nil, true),
            ("3d-crown", "3D VIP Vault", .threeD, "#181822", .svg(collection: "phosphor", asset: "crown-fill"), "VIP", true),
            ("3d-lightning", "3D Turbo", .threeD, "#4F46E5", .svg(collection: "phosphor", asset: "lightning-fill"), nil, true),
            ("3d-heart", "3D Favorites", .threeD, "#E11D48", .svg(collection: "phosphor", asset: "heart-fill"), nil, true),
            ("3d-code", "3D Dev Core", .threeD, "#1E1B4B", .svg(collection: "phosphor", asset: "code-fill"), nil, true),
            ("3d-camera", "3D Media Studio", .threeD, "#0284C7", .svg(collection: "phosphor", asset: "camera-fill"), nil, true),
            ("3d-music", "3D Soundstage", .threeD, "#7C3AED", .svg(collection: "phosphor", asset: "music-notes-fill"), nil, true),
            ("3d-work", "3D Executive", .threeD, "#0F172A", .svg(collection: "phosphor", asset: "briefcase-fill"), nil, true),
            ("3d-gaming", "3D Arcade", .threeD, "#EA580C", .svg(collection: "phosphor", asset: "game-controller-fill"), nil, true),
            ("3d-cloud-gloss", "Glossy Cloud", .glossy, "#2563EB", .svg(collection: "lucide", asset: "cloud"), nil, true),
            ("3d-shield-gloss", "Glossy Shield", .glossy, "#181822", .svg(collection: "lucide", asset: "shield"), nil, true),
            ("3d-globe-gloss", "Glossy Web", .glossy, "#0D9488", .svg(collection: "lucide", asset: "globe"), nil, true),
            ("3d-layers-gloss", "Glossy Layers", .glossy, "#4338CA", .svg(collection: "lucide", asset: "layers"), nil, true),
            ("3d-flame-gloss", "Glossy Hot", .glossy, "#DC2626", .svg(collection: "lucide", asset: "flame"), nil, true),
            ("3d-sparkles-gloss", "Glossy Magic", .glossy, "#6D28D9", .svg(collection: "lucide", asset: "sparkles"), nil, true)
        ]
        for (id, title, style, hex, emblem, badge, isPro) in threeDSpecs {
            items.append(IconItem(
                id: id,
                title: title,
                collection: .threeD,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                emblem: emblem,
                emblemColor: id == "3d-crown" ? .warmAmber : .pureWhite,
                accentBadge: badge,
                badgeColor: .warmAmber,
                tags: ["3d", "glossy", "realistic", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 4. MINIMAL COLLECTION (32 icons)
        // ------------------------------------------------------------------
        let minimalSpecs: [(String, String, FolderChassisStyle, String, String, EmblemSpec, Bool)] = [
            ("min-white-black", "Apple White Outline", .minimal, "#FFFFFF", "#0A0A0F", .none, false),
            ("min-white-indigo", "White & Deep Indigo", .minimal, "#FFFFFF", "#3B28CC", .none, false),
            ("min-white-amber", "White & Warm Amber", .minimal, "#FFFFFF", "#D97706", .none, false),
            ("min-flat-black", "Flat Carbon Black", .flat, "#111118", "#FFFFFF", .none, false),
            ("min-flat-indigo", "Flat Deep Indigo", .flat, "#3B28CC", "#FFFFFF", .none, false),
            ("min-flat-amber", "Flat Amber", .flat, "#F59E0B", "#0A0A0F", .none, false),
            ("min-flat-stone", "Flat Alabaster", .flat, "#E5E7EB", "#111827", .none, false),
            ("min-flat-slate", "Flat Slate", .flat, "#334155", "#F8FAFC", .none, true),
            ("min-circle-white", "Minimal Circle", .minimal, "#FFFFFF", "#0A0A0F", .shape(.circle), true),
            ("min-diamond-indigo", "Minimal Diamond", .minimal, "#FFFFFF", "#3B28CC", .shape(.diamond), true),
            ("min-hex-black", "Minimal Hexagon", .minimal, "#FFFFFF", "#111118", .shape(.hexagon), true),
            ("min-star-amber", "Minimal Star", .minimal, "#FFFFFF", "#D97706", .shape(.star), true),
            ("min-box-indigo", "Geometric Box", .flat, "#111118", "#F59E0B", .shape(.roundedRect), true),
            ("min-pill-white", "Swiss Pill", .flat, "#F3F4F6", "#3B28CC", .shape(.pill), true),
            ("min-code", "Mono Code", .minimal, "#FFFFFF", "#0A0A0F", .svg(collection: "lucide", asset: "code"), false),
            ("min-doc", "Mono Document", .minimal, "#FFFFFF", "#0A0A0F", .svg(collection: "lucide", asset: "file-text"), true),
            ("min-cam", "Mono Camera", .minimal, "#FFFFFF", "#0A0A0F", .svg(collection: "lucide", asset: "camera"), true),
            ("min-music", "Mono Music", .minimal, "#FFFFFF", "#0A0A0F", .svg(collection: "lucide", asset: "music"), true),
            ("min-lock", "Mono Lock", .minimal, "#FFFFFF", "#0A0A0F", .svg(collection: "lucide", asset: "lock"), true),
            ("min-globe", "Mono Globe", .minimal, "#FFFFFF", "#3B28CC", .svg(collection: "lucide", asset: "globe"), true),
            ("min-cloud", "Mono Cloud", .minimal, "#FFFFFF", "#3B28CC", .svg(collection: "lucide", asset: "cloud"), true),
            ("min-layers", "Mono Layers", .minimal, "#FFFFFF", "#3B28CC", .svg(collection: "lucide", asset: "layers"), true),
            ("min-search", "Mono Search", .minimal, "#FFFFFF", "#0A0A0F", .svg(collection: "lucide", asset: "search"), true),
            ("min-bell", "Mono Alerts", .minimal, "#FFFFFF", "#D97706", .svg(collection: "lucide", asset: "bell"), true),
            ("min-flat-code", "Black Flat Code", .flat, "#0A0A0F", "#FFFFFF", .svg(collection: "lucide", asset: "terminal"), true),
            ("min-flat-star", "Black Flat Star", .flat, "#0A0A0F", "#F59E0B", .svg(collection: "lucide", asset: "star"), true),
            ("min-flat-heart", "Indigo Flat Heart", .flat, "#3B28CC", "#FFFFFF", .svg(collection: "lucide", asset: "heart"), true),
            ("min-flat-bolt", "Indigo Flat Zap", .flat, "#3B28CC", "#F59E0B", .svg(collection: "lucide", asset: "zap"), true),
            ("min-a", "Monogram A", .minimal, "#FFFFFF", "#0A0A0F", .monogram("A"), true),
            ("min-01", "Index 01", .minimal, "#FFFFFF", "#3B28CC", .monogram("01"), true),
            ("min-02", "Index 02", .minimal, "#FFFFFF", "#3B28CC", .monogram("02"), true),
            ("min-03", "Index 03", .minimal, "#FFFFFF", "#D97706", .monogram("03"), true)
        ]
        for (id, title, style, bgHex, fgHex, emblem, isPro) in minimalSpecs {
            items.append(IconItem(
                id: id,
                title: title,
                collection: .minimal,
                folderStyle: style,
                primaryColor: CodableColor(hex: bgHex),
                secondaryColor: CodableColor(hex: fgHex),
                tabColor: CodableColor(hex: bgHex).darkened(by: 0.08),
                emblem: emblem,
                emblemColor: CodableColor(hex: fgHex),
                tags: ["minimal", "flat", "monochrome", "outline", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 5. DEVELOPER COLLECTION (36 icons — NO copyrighted brand logos)
        // ------------------------------------------------------------------
        let devSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, String?, Bool)] = [
            ("dev-code", "Code Projects", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "code-xml"), nil, false),
            ("dev-git", "Git Repositories", .classic, "#181822", .svg(collection: "lucide", asset: "git-branch"), nil, false),
            ("dev-terminal", "Terminal & CLI", .flat, "#0A0A0F", .svg(collection: "lucide", asset: "terminal"), nil, false),
            ("dev-database", "Databases", .threeD, "#1E40AF", .svg(collection: "lucide", asset: "database"), nil, false),
            ("dev-frontend", "Frontend Web", .classic, "#4F46E5", .svg(collection: "tabler", asset: "world-www"), "FE", false),
            ("dev-backend", "Backend Services", .classic, "#1E293B", .svg(collection: "lucide", asset: "server"), "BE", false),
            ("dev-js", "JavaScript", .flat, "#F59E0B", .monogram("JS"), nil, false),
            ("dev-ts", "TypeScript", .flat, "#2563EB", .monogram("TS"), nil, true),
            ("dev-python", "Python", .threeD, "#1D4ED8", .monogram("PY"), "3.13", false),
            ("dev-vue", "Vue Workspace", .classic, "#059669", .monogram("VUE"), nil, true),
            ("dev-react", "React Components", .classic, "#0284C7", .monogram("JSX"), nil, true),
            ("dev-node", "Node.js Runtime", .classic, "#15803D", .monogram("NODE"), nil, true),
            ("dev-swift", "Swift & macOS", .threeD, "#EA580C", .monogram("SW"), nil, true),
            ("dev-rust", "Rust Systems", .flat, "#181822", .monogram("RS"), nil, true),
            ("dev-go", "Go Services", .classic, "#0891B2", .monogram("GO"), nil, true),
            ("dev-api", "REST & GraphQL API", .threeD, "#4338CA", .svg(collection: "tabler", asset: "api"), nil, true),
            ("dev-git-pr", "Pull Requests", .classic, "#6D28D9", .svg(collection: "lucide", asset: "git-pull-request"), nil, true),
            ("dev-git-commit", "Commits & Releases", .classic, "#312E81", .svg(collection: "lucide", asset: "git-commit-horizontal"), nil, true),
            ("dev-cloud", "Cloud Infra", .threeD, "#0284C7", .svg(collection: "tabler", asset: "cloud-computing"), nil, true),
            ("dev-cpu", "Hardware & Systems", .flat, "#111118", .svg(collection: "lucide", asset: "cpu"), nil, true),
            ("dev-bugs", "Bug Fixes & QA", .classic, "#DC2626", .svg(collection: "lucide", asset: "bug"), nil, true),
            ("dev-json", "Schemas & Config", .minimal, "#FFFFFF", .svg(collection: "lucide", asset: "braces"), nil, true),
            ("dev-scripts", "Scripts & Automation", .classic, "#374151", .svg(collection: "lucide", asset: "file-code"), nil, true),
            ("dev-packages", "Packages & SDKs", .threeD, "#B45309", .svg(collection: "lucide", asset: "package"), nil, true),
            ("dev-containers", "Containers", .classic, "#0369A1", .svg(collection: "lucide", asset: "boxes"), nil, true),
            ("dev-pipelines", "CI/CD Pipelines", .threeD, "#4F46E5", .svg(collection: "lucide", asset: "workflow"), nil, true),
            ("dev-security", "Security & Auth", .flat, "#0F172A", .svg(collection: "phosphor", asset: "shield-check-duotone"), nil, true),
            ("dev-keys", "SSH Keys & Secrets", .classic, "#181822", .svg(collection: "lucide", asset: "key"), nil, true),
            ("dev-tools", "Dev Tools", .classic, "#475569", .svg(collection: "lucide", asset: "wrench"), nil, true),
            ("dev-settings", "Dotfiles & Env", .flat, "#334155", .svg(collection: "lucide", asset: "cog"), nil, true),
            ("dev-binary", "Compiled Binaries", .flat, "#1E1B4B", .svg(collection: "tabler", asset: "binary"), nil, true),
            ("dev-brackets", "Libraries", .classic, "#6366F1", .svg(collection: "tabler", asset: "brackets"), nil, true),
            ("dev-laptop", "Local Sandbox", .rounded, "#3B28CC", .svg(collection: "tabler", asset: "device-laptop"), nil, true),
            ("dev-ai", "AI & ML Models", .threeD, "#3B28CC", .monogram("AI"), "ML", true),
            ("dev-sql", "SQL Migrations", .classic, "#0F766E", .monogram("SQL"), nil, true),
            ("dev-docs", "API Docs", .minimal, "#FFFFFF", .svg(collection: "tabler", asset: "code"), nil, true)
        ]
        for (id, title, style, hex, emblem, badge, isPro) in devSpecs {
            let isWhite = (hex == "#FFFFFF")
            let isYellow = (hex == "#F59E0B")
            items.append(IconItem(
                id: id,
                title: title,
                collection: .developer,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                secondaryColor: isWhite ? CodableColor(hex: "#3B28CC") : nil,
                emblem: emblem,
                emblemColor: isWhite ? .deepIndigo : (isYellow ? .richBlack : .pureWhite),
                accentBadge: badge,
                badgeColor: .warmAmber,
                tags: ["developer", "dev", "coding", "programming", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 6. PROFESSIONAL COLLECTION (34 icons)
        // ------------------------------------------------------------------
        let proSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, Bool)] = [
            ("pro-business", "Business HQ", .threeD, "#111118", .svg(collection: "lucide", asset: "briefcase"), false),
            ("pro-documents", "Documents", .classic, "#2563EB", .svg(collection: "lucide", asset: "file-text"), false),
            ("pro-finance", "Finance", .threeD, "#065F46", .svg(collection: "phosphor", asset: "currency-dollar-duotone"), false),
            ("pro-marketing", "Marketing", .classic, "#7C3AED", .svg(collection: "lucide", asset: "trending-up"), false),
            ("pro-clients", "Clients", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "users"), false),
            ("pro-reports", "Reports & KPIs", .classic, "#0F172A", .svg(collection: "lucide", asset: "chart-bar"), false),
            ("pro-projects", "Projects", .threeD, "#4338CA", .svg(collection: "lucide", asset: "clipboard-list"), false),
            ("pro-meetings", "Meetings", .classic, "#D97706", .svg(collection: "lucide", asset: "calendar"), false),
            ("pro-analytics", "Analytics", .flat, "#1E3A8A", .svg(collection: "lucide", asset: "chart-pie"), true),
            ("pro-company", "Company Ops", .classic, "#334155", .svg(collection: "lucide", asset: "building-2"), true),
            ("pro-mail", "Correspondence", .classic, "#0284C7", .svg(collection: "lucide", asset: "mail"), true),
            ("pro-goals", "OKRs & Strategy", .threeD, "#DC2626", .svg(collection: "lucide", asset: "target"), true),
            ("pro-receipts", "Receipts & Taxes", .classic, "#047857", .svg(collection: "lucide", asset: "receipt"), true),
            ("pro-banking", "Banking", .flat, "#064E3B", .svg(collection: "lucide", asset: "landmark"), true),
            ("pro-wallet", "Budgets", .classic, "#B45309", .svg(collection: "lucide", asset: "wallet"), true),
            ("pro-cards", "Expenses", .flat, "#1E293B", .svg(collection: "lucide", asset: "credit-card"), true),
            ("pro-revenue", "Revenue", .threeD, "#D97706", .svg(collection: "lucide", asset: "coins"), true),
            ("pro-accounting", "Accounting", .classic, "#0F766E", .svg(collection: "lucide", asset: "calculator"), true),
            ("pro-invoices", "Invoices", .minimal, "#FFFFFF", .svg(collection: "tabler", asset: "file-invoice"), true),
            ("pro-decks", "Presentations", .threeD, "#4F46E5", .svg(collection: "tabler", asset: "presentation"), true),
            ("pro-insights", "BI Reports", .classic, "#1D4ED8", .svg(collection: "tabler", asset: "report-analytics"), true),
            ("pro-savings", "Treasury", .rounded, "#10B981", .svg(collection: "tabler", asset: "pig-money"), true),
            ("pro-team", "Team Directory", .classic, "#3B28CC", .svg(collection: "tabler", asset: "users-group"), true),
            ("pro-events", "Schedule", .classic, "#EA580C", .svg(collection: "tabler", asset: "calendar-event"), true),
            ("pro-growth", "Growth Metrics", .threeD, "#059669", .svg(collection: "phosphor", asset: "chart-line-up-duotone"), true),
            ("pro-legal", "Legal & Contracts", .flat, "#14141B", .svg(collection: "lucide", asset: "shield"), true),
            ("pro-hr", "People & HR", .rounded, "#6D28D9", .svg(collection: "phosphor", asset: "users-three-duotone"), true),
            ("pro-q1", "Quarter Q1", .minimal, "#FFFFFF", .monogram("Q1"), true),
            ("pro-q2", "Quarter Q2", .minimal, "#FFFFFF", .monogram("Q2"), true),
            ("pro-q3", "Quarter Q3", .minimal, "#FFFFFF", .monogram("Q3"), true),
            ("pro-q4", "Quarter Q4", .minimal, "#FFFFFF", .monogram("Q4"), true),
            ("pro-hr-docs", "Policies", .classic, "#475569", .svg(collection: "phosphor", asset: "file-text-duotone"), true),
            ("pro-bank-hq", "Corporate Bank", .classic, "#0F172A", .svg(collection: "tabler", asset: "building-bank"), true),
            ("pro-exec", "Executive Briefs", .glossy, "#181822", .svg(collection: "phosphor", asset: "briefcase-duotone"), true)
        ]
        for (id, title, style, hex, emblem, isPro) in proSpecs {
            let isWhite = (hex == "#FFFFFF")
            items.append(IconItem(
                id: id,
                title: title,
                collection: .professional,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                secondaryColor: isWhite ? .richBlack : nil,
                emblem: emblem,
                emblemColor: isWhite ? .richBlack : .pureWhite,
                tags: ["professional", "work", "office", "business", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 7. PERSONAL COLLECTION (32 icons)
        // ------------------------------------------------------------------
        let personalSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, Bool)] = [
            ("per-photos", "Photos", .threeD, "#EC4899", .svg(collection: "lucide", asset: "camera"), false),
            ("per-videos", "Videos", .threeD, "#7C3AED", .svg(collection: "lucide", asset: "video"), false),
            ("per-music", "Music", .threeD, "#E11D48", .svg(collection: "lucide", asset: "music"), false),
            ("per-downloads", "Downloads", .classic, "#2563EB", .svg(collection: "lucide", asset: "download"), false),
            ("per-travel", "Travel", .threeD, "#0EA5E9", .svg(collection: "lucide", asset: "plane"), false),
            ("per-family", "Family", .rounded, "#F43F5E", .svg(collection: "lucide", asset: "heart"), false),
            ("per-personal-docs", "Personal Docs", .classic, "#3B28CC", .svg(collection: "lucide", asset: "file-text"), false),
            ("per-gallery", "Image Gallery", .classic, "#DB2777", .svg(collection: "lucide", asset: "image"), true),
            ("per-movies", "Movies & Cinema", .flat, "#181822", .svg(collection: "lucide", asset: "film"), true),
            ("per-headphones", "Audio & Podcasts", .classic, "#6D28D9", .svg(collection: "lucide", asset: "headphones"), true),
            ("per-home", "Home & Living", .rounded, "#D97706", .svg(collection: "lucide", asset: "house"), true),
            ("per-maps", "Road Trips", .classic, "#059669", .svg(collection: "lucide", asset: "map"), true),
            ("per-compass", "Adventures", .threeD, "#0D9488", .svg(collection: "lucide", asset: "compass"), true),
            ("per-luggage", "Vacations", .rounded, "#0284C7", .svg(collection: "tabler", asset: "luggage"), true),
            ("per-coffee", "Recipes & Food", .rounded, "#92400E", .svg(collection: "lucide", asset: "coffee"), true),
            ("per-nature", "Garden & Plants", .rounded, "#16A34A", .svg(collection: "lucide", asset: "leaf"), true),
            ("per-favorites", "Starred Memories", .threeD, "#F59E0B", .svg(collection: "lucide", asset: "star"), true),
            ("per-cloud-dl", "Cloud Downloads", .classic, "#3B82F6", .svg(collection: "tabler", asset: "cloud-download"), true),
            ("per-film-strip", "Home Clips", .glossy, "#4338CA", .svg(collection: "phosphor", asset: "film-strip-duotone"), true),
            ("per-album", "Photo Albums", .rounded, "#EC4899", .svg(collection: "phosphor", asset: "image-duotone"), true),
            ("per-playlists", "Playlists", .glossy, "#9333EA", .svg(collection: "phosphor", asset: "music-notes-duotone"), true),
            ("per-journal", "Daily Journal", .minimal, "#FFFFFF", .svg(collection: "lucide", asset: "notebook"), true),
            ("per-wishlist", "Wishlist", .rounded, "#F97316", .svg(collection: "lucide", asset: "sparkles"), true),
            ("per-health", "Wellness", .rounded, "#10B981", .svg(collection: "tabler", asset: "heart"), true),
            ("per-private", "Private Vault", .flat, "#111118", .svg(collection: "lucide", asset: "lock"), true),
            ("per-sun", "Summer Trips", .threeD, "#F59E0B", .svg(collection: "lucide", asset: "sun"), true),
            ("per-night", "Night Shots", .flat, "#1E1B4B", .svg(collection: "lucide", asset: "moon"), true),
            ("per-fire", "Highlights", .threeD, "#EA580C", .svg(collection: "lucide", asset: "flame"), true),
            ("per-bookmarks", "Saved Links", .classic, "#4F46E5", .svg(collection: "lucide", asset: "bookmark"), true),
            ("per-archive", "Old Backups", .classic, "#64748B", .svg(collection: "lucide", asset: "archive"), true),
            ("per-inbox", "To Sort", .minimal, "#FFFFFF", .svg(collection: "lucide", asset: "inbox"), true),
            ("per-house-alt", "Real Estate", .classic, "#0F766E", .svg(collection: "tabler", asset: "home-2"), true)
        ]
        for (id, title, style, hex, emblem, isPro) in personalSpecs {
            let isWhite = (hex == "#FFFFFF")
            items.append(IconItem(
                id: id,
                title: title,
                collection: .personal,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                secondaryColor: isWhite ? .deepIndigo : nil,
                emblem: emblem,
                emblemColor: isWhite ? .deepIndigo : .pureWhite,
                tags: ["personal", "life", "media", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 8. EDUCATION COLLECTION (30 icons)
        // ------------------------------------------------------------------
        let eduSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, Bool)] = [
            ("edu-books", "Books & Reading", .classic, "#B45309", .svg(collection: "lucide", asset: "book-open"), false),
            ("edu-courses", "Courses", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "graduation-cap"), false),
            ("edu-notes", "Class Notes", .rounded, "#F59E0B", .svg(collection: "lucide", asset: "notebook"), false),
            ("edu-research", "Research", .threeD, "#0D9488", .svg(collection: "lucide", asset: "microscope"), false),
            ("edu-university", "University", .classic, "#1E3A8A", .svg(collection: "lucide", asset: "library"), false),
            ("edu-exams", "Exams & Prep", .classic, "#DC2626", .svg(collection: "lucide", asset: "award"), false),
            ("edu-school", "Schoolwork", .classic, "#2563EB", .svg(collection: "tabler", asset: "school"), true),
            ("edu-chemistry", "Chemistry & Lab", .threeD, "#7C3AED", .svg(collection: "lucide", asset: "flask-conical"), true),
            ("edu-physics", "Physics & STEM", .flat, "#0F172A", .svg(collection: "tabler", asset: "atom"), true),
            ("edu-math", "Mathematics", .classic, "#4338CA", .svg(collection: "tabler", asset: "math"), true),
            ("edu-writing", "Essays & Writing", .rounded, "#EA580C", .svg(collection: "lucide", asset: "pencil"), true),
            ("edu-ideas", "Study Ideas", .threeD, "#D97706", .svg(collection: "lucide", asset: "lightbulb"), true),
            ("edu-certificates", "Certificates", .glossy, "#059669", .svg(collection: "tabler", asset: "certificate"), true),
            ("edu-languages", "Languages", .classic, "#0284C7", .svg(collection: "tabler", asset: "language"), true),
            ("edu-study-notes", "Lecture Notes", .minimal, "#FFFFFF", .svg(collection: "tabler", asset: "notes"), true),
            ("edu-textbooks", "Textbooks", .classic, "#92400E", .svg(collection: "tabler", asset: "book"), true),
            ("edu-grad-duo", "Thesis & Degree", .threeD, "#312E81", .svg(collection: "phosphor", asset: "graduation-cap-duotone"), true),
            ("edu-lab-duo", "Experiments", .threeD, "#0891B2", .svg(collection: "phosphor", asset: "flask-duotone"), true),
            ("edu-reading-duo", "Literature", .rounded, "#9A3412", .svg(collection: "phosphor", asset: "book-open-duotone"), true),
            ("edu-notebook-duo", "Study Journal", .rounded, "#4F46E5", .svg(collection: "phosphor", asset: "notebook-duotone"), true),
            ("edu-bio", "Biology", .classic, "#16A34A", .svg(collection: "lucide", asset: "leaf"), true),
            ("edu-astro", "Astronomy", .flat, "#181822", .svg(collection: "phosphor", asset: "planet-duotone"), true),
            ("edu-history", "History", .classic, "#78350F", .svg(collection: "lucide", asset: "landmark"), true),
            ("edu-geography", "Geography", .classic, "#0369A1", .svg(collection: "lucide", asset: "globe"), true),
            ("edu-cs", "Computer Science", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "cpu"), true),
            ("edu-bookmarks", "Citations", .minimal, "#FFFFFF", .svg(collection: "lucide", asset: "bookmark"), true),
            ("edu-101", "Course 101", .flat, "#111118", .monogram("101"), true),
            ("edu-phd", "PhD Research", .threeD, "#3B28CC", .monogram("PhD"), true),
            ("edu-mba", "MBA Program", .classic, "#0F172A", .monogram("MBA"), true),
            ("edu-lab-notes", "Lab Reports", .classic, "#0F766E", .svg(collection: "lucide", asset: "clipboard-list"), true)
        ]
        for (id, title, style, hex, emblem, isPro) in eduSpecs {
            let isWhite = (hex == "#FFFFFF")
            items.append(IconItem(
                id: id,
                title: title,
                collection: .education,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                secondaryColor: isWhite ? .deepIndigo : nil,
                emblem: emblem,
                emblemColor: isWhite ? .deepIndigo : .pureWhite,
                tags: ["education", "study", "school", "university", "learning", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 9. CREATIVE COLLECTION (32 icons — NO copyrighted brand logos)
        // ------------------------------------------------------------------
        let creativeSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, Bool)] = [
            ("cre-design", "Design Studio", .threeD, "#7C3AED", .svg(collection: "lucide", asset: "palette"), false),
            ("cre-ui-systems", "UI & Prototyping", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "layers"), false),
            ("cre-illustrations", "Illustrations", .threeD, "#EC4899", .svg(collection: "lucide", asset: "pen-tool"), false),
            ("cre-photography", "Photography", .classic, "#181822", .svg(collection: "lucide", asset: "aperture"), false),
            ("cre-artwork", "Artwork", .rounded, "#F59E0B", .svg(collection: "lucide", asset: "brush"), false),
            ("cre-video-editing", "Video Editing", .threeD, "#4F46E5", .svg(collection: "lucide", asset: "clapperboard"), false),
            ("cre-vectors", "Vector Graphics", .classic, "#6366F1", .svg(collection: "tabler", asset: "vector"), true),
            ("cre-typography", "Fonts & Type", .minimal, "#FFFFFF", .svg(collection: "tabler", asset: "typography"), true),
            ("cre-swatches", "Color Palettes", .rounded, "#E11D48", .svg(collection: "tabler", asset: "color-swatch"), true),
            ("cre-magic", "Retouching & FX", .glossy, "#9333EA", .svg(collection: "lucide", asset: "wand-sparkles"), true),
            ("cre-shapes", "Icons & Shapes", .threeD, "#0EA5E9", .svg(collection: "lucide", asset: "shapes"), true),
            ("cre-cuts", "Print & Layout", .classic, "#0F172A", .svg(collection: "lucide", asset: "scissors"), true),
            ("cre-paint-duo", "Digital Painting", .threeD, "#DB2777", .svg(collection: "phosphor", asset: "paint-brush-duotone"), true),
            ("cre-palette-duo", "Brand Identity", .glossy, "#3B28CC", .svg(collection: "phosphor", asset: "palette-duotone"), true),
            ("cre-nib-duo", "Calligraphy", .flat, "#111118", .svg(collection: "phosphor", asset: "pen-nib-duotone"), true),
            ("cre-aperture-duo", "RAW Captures", .threeD, "#334155", .svg(collection: "phosphor", asset: "aperture-duotone"), true),
            ("cre-camera-t", "Photo Shoots", .classic, "#0284C7", .svg(collection: "tabler", asset: "camera"), true),
            ("cre-video-t", "Motion Reels", .classic, "#6D28D9", .svg(collection: "tabler", asset: "video"), true),
            ("cre-brush-t", "Sketches", .rounded, "#EA580C", .svg(collection: "tabler", asset: "brush"), true),
            ("cre-3d-art", "3D Assets", .threeD, "#1D4ED8", .monogram("3D"), true),
            ("cre-ux", "UX Research", .classic, "#0D9488", .monogram("UX"), true),
            ("cre-ui", "UI Components", .threeD, "#3B28CC", .monogram("UI"), true),
            ("cre-svg", "SVG Library", .flat, "#F59E0B", .monogram("SVG"), true),
            ("cre-raw", "RAW Archive", .flat, "#14141B", .monogram("RAW"), true),
            ("cre-sfx", "Sound Design", .classic, "#7E22CE", .svg(collection: "lucide", asset: "headphones"), true),
            ("cre-exports", "Final Exports", .threeD, "#059669", .svg(collection: "lucide", asset: "package"), true),
            ("cre-moodboard", "Moodboards", .rounded, "#F43F5E", .svg(collection: "lucide", asset: "sparkles"), true),
            ("cre-storyboards", "Storyboards", .classic, "#475569", .svg(collection: "lucide", asset: "film"), true),
            ("cre-wireframes", "Wireframes", .minimal, "#FFFFFF", .svg(collection: "lucide", asset: "layout-grid".replacingOccurrences(of: "layout-grid", with: "shapes")), true),
            ("cre-mockups", "Device Mockups", .classic, "#1E293B", .svg(collection: "tabler", asset: "device-laptop"), true),
            ("cre-studio-amber", "Creative Amber", .glossy, "#D97706", .svg(collection: "lucide", asset: "star"), true),
            ("cre-gems", "Premium Assets", .threeD, "#3B28CC", .svg(collection: "tabler", asset: "diamond"), true)
        ]
        for (id, title, style, hex, emblem, isPro) in creativeSpecs {
            let isWhite = (hex == "#FFFFFF")
            let isAmber = (hex == "#F59E0B" && id == "cre-svg")
            items.append(IconItem(
                id: id,
                title: title,
                collection: .creative,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                secondaryColor: isWhite ? .richBlack : nil,
                emblem: emblem,
                emblemColor: isWhite ? .richBlack : (isAmber ? .richBlack : .pureWhite),
                tags: ["creative", "design", "art", "studio", "figma", "ui", title.lowercased()],
                isPro: isPro
            ))
        }

        // ------------------------------------------------------------------
        // 10. GAMING COLLECTION (30 icons — NO copyrighted brand logos)
        // ------------------------------------------------------------------
        let gamingSpecs: [(String, String, FolderChassisStyle, String, EmblemSpec, String?, Bool)] = [
            ("gam-games", "Games Library", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "gamepad-2"), nil, false),
            ("gam-saves", "Game Saves", .classic, "#059669", .svg(collection: "lucide", asset: "archive"), "SAV", false),
            ("gam-launcher", "PC Game Launcher", .threeD, "#111118", .svg(collection: "lucide", asset: "rocket"), "PLAY", false),
            ("gam-entertainment", "Entertainment", .glossy, "#E11D48", .svg(collection: "lucide", asset: "sparkles"), nil, false),
            ("gam-trophies", "Achievements", .threeD, "#F59E0B", .svg(collection: "lucide", asset: "trophy"), nil, false),
            ("gam-retro", "Retro Arcade", .threeD, "#7C3AED", .svg(collection: "lucide", asset: "joystick"), nil, true),
            ("gam-rpg", "RPG Quests", .classic, "#B91C1C", .svg(collection: "lucide", asset: "swords"), nil, true),
            ("gam-board", "Tabletop & Dice", .rounded, "#EA580C", .svg(collection: "lucide", asset: "dice-5"), nil, true),
            ("gam-champions", "Esports", .flat, "#0A0A0F", .svg(collection: "lucide", asset: "crown"), "GG", true),
            ("gam-speedrun", "Speedruns", .threeD, "#D97706", .svg(collection: "lucide", asset: "zap"), nil, true),
            ("gam-chess", "Strategy & Chess", .flat, "#1E293B", .svg(collection: "tabler", asset: "chess"), nil, true),
            ("gam-cards", "Card Games", .classic, "#DC2626", .svg(collection: "tabler", asset: "cards"), nil, true),
            ("gam-controller-t", "Controller Profiles", .classic, "#2563EB", .svg(collection: "tabler", asset: "device-gamepad-2"), nil, true),
            ("gam-trophy-t", "High Scores", .glossy, "#B45309", .svg(collection: "tabler", asset: "trophy"), nil, true),
            ("gam-controller-duo", "Console Emulation", .threeD, "#4F46E5", .svg(collection: "phosphor", asset: "game-controller-duotone"), nil, true),
            ("gam-trophy-duo", "Tournament Replays", .threeD, "#D97706", .svg(collection: "phosphor", asset: "trophy-duotone"), nil, true),
            ("gam-crown-duo", "Boss Saves", .threeD, "#181822", .svg(collection: "phosphor", asset: "crown-duotone"), nil, true),
            ("gam-mods", "Game Mods", .classic, "#0D9488", .svg(collection: "lucide", asset: "wrench"), "MOD", true),
            ("gam-screenshots", "Captures & Clips", .classic, "#0284C7", .svg(collection: "lucide", asset: "camera"), nil, true),
            ("gam-soundtracks", "Game OSTs", .glossy, "#9333EA", .svg(collection: "lucide", asset: "headphones"), nil, true),
            ("gam-streaming", "Stream Assets", .threeD, "#6D28D9", .svg(collection: "lucide", asset: "video"), "LIVE", true),
            ("gam-scifi", "Sci-Fi Worlds", .threeD, "#1E1B4B", .svg(collection: "phosphor", asset: "planet-duotone"), nil, true),
            ("gam-coop", "Co-Op Sessions", .classic, "#16A34A", .svg(collection: "lucide", asset: "users"), nil, true),
            ("gam-loot", "DLC & Add-ons", .threeD, "#F59E0B", .svg(collection: "tabler", asset: "diamond"), "DLC", true),
            ("gam-fps", "Action & FPS", .flat, "#991B1B", .monogram("FPS"), nil, true),
            ("gam-mmo", "MMO Guilds", .classic, "#312E81", .monogram("MMO"), nil, true),
            ("gam-indie", "Indie Gems", .rounded, "#EC4899", .svg(collection: "lucide", asset: "heart"), nil, true),
            ("gam-vr", "VR & Spatial", .glossy, "#0891B2", .monogram("VR"), nil, true),
            ("gam-roms", "Classic ROMs", .flat, "#111118", .monogram("ROM"), nil, true),
            ("gam-builds", "Game Dev Builds", .threeD, "#3B28CC", .svg(collection: "lucide", asset: "code"), nil, true)
        ]
        for (id, title, style, hex, emblem, badge, isPro) in gamingSpecs {
            items.append(IconItem(
                id: id,
                title: title,
                collection: .gaming,
                folderStyle: style,
                primaryColor: CodableColor(hex: hex),
                emblem: emblem,
                emblemColor: (id == "gam-champions" || id == "gam-crown-duo") ? .warmAmber : .pureWhite,
                accentBadge: badge,
                badgeColor: .warmAmber,
                tags: ["gaming", "games", "steam", "entertainment", "arcade", title.lowercased()],
                isPro: isPro
            ))
        }

        return items
    }
}
