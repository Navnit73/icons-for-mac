import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct EmojiStudioView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    enum EmojiFilterTab: String, CaseIterable, Identifiable {
        case all = "All"
        case favorites = "Favorites"
        case recent = "Recent"
        var id: String { rawValue }
    }

    @State private var searchText: String = ""
    @State private var filterTab: EmojiFilterTab = .all
    @State private var selectedCategory: EmojiCategory? = nil

    // Multi-emoji batch queue
    @State private var multiSelectMode: Bool = false
    @State private var queuedEmojis: [String] = []

    // Styling controls
    @State private var folderStyle: FolderChassisStyle = .threeD
    @State private var folderColor: CodableColor = .deepIndigo
    @State private var emojiScale: Double = 0.86
    @State private var emojiBackdropShape: EmojiBackgroundShape = .none
    @State private var emojiBackdropColor: CodableColor = .pureWhite
    @State private var borderEnabled: Bool = false
    @State private var borderWidth: Double = 6
    @State private var borderColor: CodableColor = .warmAmber
    @State private var shadowEnabled: Bool = true
    @State private var shadowRadius: Double = 14
    @State private var customLabel: String = ""
    @State private var labelColor: CodableColor = .pureWhite
    @State private var labelSize: Double = 46

    public init(appState: AppState) {
        self.appState = appState
    }

    private var displayedEmojis: [EmojiItem] {
        switch filterTab {
        case .all:
            return appState.emojiCatalog.search(query: searchText, category: selectedCategory)
        case .favorites:
            let favs = appState.favoriteEmojis
            return appState.emojiCatalog.allEmojis
                .filter { favs.contains($0.character) && $0.matches(searchText) }
        case .recent:
            let recents = appState.recentEmojis
            return recents.compactMap { ch in
                appState.emojiCatalog.allEmojis.first(where: { $0.character == ch })
                    ?? EmojiItem(character: ch, name: "Emoji", keywords: [], category: .symbols)
            }.filter { $0.matches(searchText) }
        }
    }

    private func buildDocument(for emoji: String) -> IconDocument {
        var layers: [IconLayer] = [.defaultBackground()]
        if folderStyle != .none {
            layers.append(IconLayer(
                name: "Folder Base",
                kind: .folder,
                dropShadow: ShadowEffect(enabled: shadowEnabled, color: .richBlack, radius: 18, offsetX: 0, offsetY: 10, opacity: 0.24),
                border: BorderEffect(enabled: borderEnabled && emojiBackdropShape == .none, color: borderColor, width: borderWidth),
                folderStyle: folderStyle,
                folderPrimaryColor: folderColor,
                folderSecondaryColor: folderColor.darkened(by: 0.18),
                folderTabColor: folderColor.lightened(by: 0.08)
            ))
        }

        let emojiOffsetY: Double = customLabel.trimmingCharacters(in: .whitespaces).isEmpty ? (folderStyle == .none ? 0 : 28) : (folderStyle == .none ? -26 : 6)
        layers.append(IconLayer(
            name: "Emoji \(emoji)",
            kind: .emoji,
            offsetX: 0,
            offsetY: emojiOffsetY,
            scale: emojiScale,
            dropShadow: ShadowEffect(enabled: shadowEnabled, color: .richBlack, radius: shadowRadius, offsetX: 0, offsetY: 6, opacity: 0.26),
            border: BorderEffect(enabled: borderEnabled && emojiBackdropShape != .none, color: borderColor, width: borderWidth),
            emojiCharacter: emoji,
            emojiProvider: appState.preferredEmojiProvider,
            emojiBackgroundShape: emojiBackdropShape,
            emojiBackgroundColor: emojiBackdropColor
        ))

        let trimmed = customLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            layers.append(IconLayer(
                name: "Label",
                kind: .text,
                offsetX: 0,
                offsetY: folderStyle == .none ? 148 : 138,
                scale: 1.0,
                dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 6, offsetX: 0, offsetY: 2, opacity: 0.25),
                text: trimmed,
                fontFamily: "SF Pro Rounded",
                fontSize: labelSize,
                fontWeight: .bold,
                textColor: labelColor,
                textAlignment: .center
            ))
        }

        let emojiName = appState.emojiCatalog.allEmojis.first(where: { $0.character == emoji })?.name ?? "Emoji"
        return IconDocument(
            name: trimmed.isEmpty ? "\(emoji) \(emojiName)" : "\(emoji) \(trimmed)",
            sourceKind: .emoji,
            layers: layers
        )
    }

    public var body: some View {
        GeometryReader { geo in
            let inspectorW: CGFloat = geo.size.width < 760 ? 255 : 310
            HStack(spacing: 0) {
                // Left: Searchable 15-Category Emoji Browser
                VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Emoji Studio")
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                Text("\(appState.emojiCatalog.allEmojis.count) searchable emojis across 15 categories")
                                    .font(.system(size: 12))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()

                            // Modular Provider Switcher
                            Picker("Artwork", selection: $appState.preferredEmojiProvider) {
                                ForEach(EmojiProviderID.allCases) { p in
                                    Text(p == .appleNative ? "Apple Native" : "Twemoji SVG").tag(p)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 210)

                            Toggle("Multi-Select", isOn: $multiSelectMode)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 12, weight: .medium))
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Emoji Studio")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            HStack {
                                Picker("", selection: $appState.preferredEmojiProvider) {
                                    ForEach(EmojiProviderID.allCases) { p in
                                        Text(p == .appleNative ? "Apple" : "Twemoji").tag(p)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .frame(maxWidth: 165)
                                Toggle("Multi-Select", isOn: $multiSelectMode)
                                    .toggleStyle(.checkbox)
                                    .font(.system(size: 12, weight: .medium))
                                Spacer()
                            }
                        }
                    }

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            QuickFilterBar(text: $searchText, placeholder: "Search emoji by name or keyword…")
                            Picker("", selection: $filterTab) {
                                ForEach(EmojiFilterTab.allCases) { tab in
                                    Text(tab.rawValue).tag(tab)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 195)
                        }
                        VStack(spacing: 8) {
                            QuickFilterBar(text: $searchText, placeholder: "Search emoji by name or keyword…")
                            Picker("", selection: $filterTab) {
                                ForEach(EmojiFilterTab.allCases) { tab in
                                    Text(tab.rawValue).tag(tab)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    if filterTab == .all {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                EmojiCatChip(title: "All", isSelected: selectedCategory == nil) {
                                    selectedCategory = nil
                                }
                                ForEach(EmojiCategory.allCases) { cat in
                                    EmojiCatChip(title: cat.rawValue, isSelected: selectedCategory == cat) {
                                        selectedCategory = cat
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    // Multi-Emoji Queue Banner
                    if multiSelectMode {
                        HStack(spacing: 8) {
                            Text("Selected (\(queuedEmojis.count)):")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(StudioTheme.deepIndigo)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 4) {
                                    ForEach(queuedEmojis, id: \.self) { em in
                                        Text(em)
                                            .font(.system(size: 18))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(StudioTheme.elevatedCard(scheme)))
                                    }
                                }
                            }
                            Spacer()
                            Button("Save All (\(queuedEmojis.count))") {
                                var savedCount = 0
                                var remaining: [String] = []
                                var hitLimit = false
                                for em in queuedEmojis {
                                    if hitLimit {
                                        remaining.append(em)
                                        continue
                                    }
                                    let doc = buildDocument(for: em)
                                    if appState.saveDesign(doc) != nil {
                                        savedCount += 1
                                    } else {
                                        hitLimit = true
                                        remaining.append(em)
                                    }
                                }
                                queuedEmojis = remaining
                                if savedCount > 0 {
                                    appState.showBanner(.success, title: "Saved \(savedCount) emoji design\(savedCount == 1 ? "" : "s") to My Designs")
                                }
                            }
                            .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                            .disabled(queuedEmojis.isEmpty)

                            Button("Clear") {
                                queuedEmojis.removeAll()
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(StudioTheme.indigoWash(scheme)))
                    }
                }
                .padding(18)

                Divider()

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 68, maximum: 82), spacing: 10)], spacing: 10) {
                        ForEach(displayedEmojis) { item in
                            let isChosen = appState.selectedStudioEmoji == item.character
                            let isQueued = queuedEmojis.contains(item.character)
                            let isFav = appState.favoriteEmojis.contains(item.character)

                            Button {
                                appState.selectedStudioEmoji = item.character
                                appState.recordEmojiUsed(item.character)
                                if multiSelectMode {
                                    if let idx = queuedEmojis.firstIndex(of: item.character) {
                                        queuedEmojis.remove(at: idx)
                                    } else {
                                        queuedEmojis.append(item.character)
                                    }
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    VStack(spacing: 3) {
                                        EmojiGlyphThumbnail(
                                            emoji: item.character,
                                            provider: appState.preferredEmojiProvider,
                                            emojiService: appState.emojiService
                                        )
                                        Text(item.name)
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 4)

                                    if isFav {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 9))
                                            .foregroundStyle(StudioTheme.warmAmber)
                                            .padding(4)
                                    }
                                }
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(isChosen || isQueued ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(isChosen ? StudioTheme.deepIndigo : (isQueued ? StudioTheme.warmAmber : StudioTheme.hairline(scheme)), lineWidth: (isChosen || isQueued) ? 2 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .help("\(item.name) — \(item.category.rawValue)")
                        }
                    }
                    .padding(18)
                }
            }
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .background(StudioTheme.canvas(scheme))

                Divider()

                // Right: Live Folder Preview & Customizer
                ScrollView {
                let currentEmoji = appState.selectedStudioEmoji
                let liveDoc = buildDocument(for: currentEmoji)
                VStack(alignment: .leading, spacing: 14) {
                    // Live Preview
                    ZStack(alignment: .topTrailing) {
                        LiveDocumentPreviewView(
                            document: liveDoc,
                            imageService: appState.imageService,
                            pixelDimension: 384,
                            showCheckerboard: false
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: 196)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(StudioTheme.elevatedCard(scheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
                        )

                        Button {
                            appState.toggleFavoriteEmoji(currentEmoji)
                        } label: {
                            let isFav = appState.favoriteEmojis.contains(currentEmoji)
                            Image(systemName: isFav ? "star.fill" : "star")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(isFav ? StudioTheme.warmAmber : StudioTheme.inkTertiary(scheme))
                                .padding(7)
                                .background(Circle().fill(StudioTheme.elevatedCard(scheme)))
                        }
                        .buttonStyle(.plain)
                        .padding(10)
                    }

                    // Action Buttons
                    VStack(spacing: 8) {
                        Button {
                            appState.recordEmojiUsed(currentEmoji)
                            let img = appState.imageService.renderDocument(liveDoc, pixelDimension: 512, useCache: false)
                            appState.pickAndApplyIcon(image: img, title: liveDoc.name, source: .emoji, referenceID: currentEmoji)
                        } label: {
                            Label("Apply to Folder…", systemImage: "folder.badge.gearshape")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryIndigoButtonStyle())

                        HStack(spacing: 8) {
                            Button {
                                _ = appState.saveDesign(liveDoc)
                            } label: {
                                Label("Save", systemImage: "square.and.arrow.down")
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(BlackPillButtonStyle(compact: true))

                            Button {
                                appState.openDocumentInCreator(liveDoc)
                            } label: {
                                Label("Layers", systemImage: "slider.horizontal.3")
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        }
                    }

                    Divider()

                    // Folder Style & Color
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Folder Style")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        Picker("Style", selection: $folderStyle) {
                            ForEach(FolderChassisStyle.allCases) { st in
                                Text(st.shortLabel).tag(st)
                            }
                        }
                        .pickerStyle(.menu)

                        if folderStyle != .none {
                            HStack {
                                Text("Folder Color")
                                    .font(.system(size: 12, weight: .medium))
                                Spacer()
                                ColorPicker("", selection: Binding(
                                    get: { folderColor.swiftUIColor },
                                    set: { folderColor = CodableColor(swiftUIColor: $0) }
                                ), supportsOpacity: false)
                                .labelsHidden()
                            }
                            ColorSwatchRow(selectedColor: $folderColor)
                        }
                    }

                    Divider()

                    // Emoji Sizing & Shape
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Emoji Size")
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            Text("\(Int(emojiScale * 100))%")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        }
                        Slider(value: $emojiScale, in: 0.4...1.35)
                            .tint(StudioTheme.deepIndigo)

                        Picker("Backdrop Shape", selection: $emojiBackdropShape) {
                            ForEach(EmojiBackgroundShape.allCases) { sh in
                                Text(sh.rawValue).tag(sh)
                            }
                        }
                        .pickerStyle(.menu)

                        if emojiBackdropShape != .none {
                            HStack {
                                Text("Backdrop Color")
                                    .font(.system(size: 12))
                                Spacer()
                                ColorPicker("", selection: Binding(
                                    get: { emojiBackdropColor.swiftUIColor },
                                    set: { emojiBackdropColor = CodableColor(swiftUIColor: $0) }
                                ), supportsOpacity: true)
                                .labelsHidden()
                            }
                        }
                    }

                    Divider()

                    // Border & Shadow
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Add Border", isOn: $borderEnabled)
                            .font(.system(size: 12, weight: .medium))
                        if borderEnabled {
                            HStack {
                                Slider(value: $borderWidth, in: 2...16)
                                    .tint(StudioTheme.deepIndigo)
                                ColorPicker("", selection: Binding(
                                    get: { borderColor.swiftUIColor },
                                    set: { borderColor = CodableColor(swiftUIColor: $0) }
                                ), supportsOpacity: false)
                                .labelsHidden()
                            }
                        }

                        Toggle("Drop Shadow", isOn: $shadowEnabled)
                            .font(.system(size: 12, weight: .medium))
                        if shadowEnabled {
                            Slider(value: $shadowRadius, in: 4...28)
                                .tint(StudioTheme.deepIndigo)
                        }
                    }

                    Divider()

                    // Custom Text Overlay
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Optional Text Overlay")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        TextField("e.g. PROJECTS, 2026, WORK", text: $customLabel)
                            .textFieldStyle(.roundedBorder)
                        if !customLabel.isEmpty {
                            HStack {
                                Text("Size")
                                    .font(.system(size: 11.5))
                                Slider(value: $labelSize, in: 28...76)
                                    .tint(StudioTheme.deepIndigo)
                                ColorPicker("", selection: Binding(
                                    get: { labelColor.swiftUIColor },
                                    set: { labelColor = CodableColor(swiftUIColor: $0) }
                                ), supportsOpacity: false)
                                .labelsHidden()
                            }
                        }
                    }

                    if appState.preferredEmojiProvider == .twemoji {
                        Text("Twemoji graphics © Twitter, Inc & contributors (CC BY 4.0). Unbundled glyphs fall back cleanly to Apple System Emoji.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                }
                    .padding(16)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: inspectorW)
                .frame(maxHeight: .infinity)
                .background(StudioTheme.sidebar(scheme))
            }
        }
    }
}

private struct EmojiCatChip: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isSelected ? .white : StudioTheme.inkPrimary(scheme))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? StudioTheme.deepIndigo : StudioTheme.card(scheme))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(isSelected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct EmojiGlyphThumbnail: View {
    let emoji: String
    let provider: EmojiProviderID
    let emojiService: EmojiRenderingService
    @State private var rendered: NSImage?

    var body: some View {
        Group {
            if provider == .twemoji, let rendered {
                Image(nsImage: rendered)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 30, height: 30)
            } else {
                Text(emoji)
                    .font(.system(size: 28))
                    .frame(width: 30, height: 30)
            }
        }
        .task(id: "\(provider.rawValue)_\(emoji)") {
            guard provider == .twemoji else { rendered = nil; return }
            let svc = emojiService
            let em = emoji
            rendered = await Task.detached(priority: .userInitiated) {
                svc.render(emoji: em, provider: .twemoji, size: CGSize(width: 64, height: 64))
            }.value
        }
    }
}
