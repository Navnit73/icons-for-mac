import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct MyDesignsView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState
    @State private var searchText: String = ""

    public init(appState: AppState) {
        self.appState = appState
    }

    private var filteredDesigns: [CustomDesign] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return appState.designs }
        return appState.designs.filter {
            $0.name.lowercased().contains(q) || $0.sourceKind.lowercased().contains(q)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("My Designs")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("\(appState.designs.count) saved project\(appState.designs.count == 1 ? "" : "s") · reopen anytime in Custom Creator")
                        .font(.system(size: 12))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }
                Spacer()
                QuickFilterBar(text: $searchText, placeholder: "Search saved designs…")
                    .frame(minWidth: 140, idealWidth: 210, maxWidth: 240)
                Button {
                    appState.activeEditingDesignID = nil
                    appState.selectedSection = .customCreator
                } label: {
                    Label("New Design", systemImage: "plus")
                }
                .buttonStyle(PrimaryIndigoButtonStyle())
            }
            .padding(18)

            Divider()

            if filteredDesigns.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 36))
                        .foregroundStyle(StudioTheme.deepIndigo)
                    Text(appState.designs.isEmpty ? "No Saved Designs Yet" : "No Matching Designs")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("Save compositions from Custom Creator, Emoji Studio, or My Images to reuse and edit them anytime.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                    HStack(spacing: 10) {
                        Button("Open Custom Creator") { appState.selectedSection = .customCreator }
                            .buttonStyle(PrimaryIndigoButtonStyle())
                        Button("Open Emoji Studio") { appState.selectedSection = .emojiStudio }
                            .buttonStyle(SubtleOutlineButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 260), spacing: 14)], spacing: 14) {
                        ForEach(filteredDesigns, id: \.designID) { design in
                            DesignProjectCard(design: design, appState: appState)
                        }
                    }
                    .padding(18)
                }
            }
        }
        .background(StudioTheme.canvas(scheme))
    }
}

private struct DesignProjectCard: View {
    @Environment(\.colorScheme) private var scheme
    let design: CustomDesign
    let appState: AppState

    var body: some View {
        StudioCard(padding: 14, elevated: true) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    Group {
                        if let png = design.thumbnailPNG, let img = NSImage(data: png) {
                            Image(nsImage: img)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                        } else if let doc = design.decodedDocument() {
                            LiveDocumentPreviewView(document: doc, imageService: appState.imageService, pixelDimension: 256)
                        } else {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(StudioTheme.deepIndigo)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 118)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StudioTheme.card(scheme)))

                    Button {
                        appState.toggleFavoriteDesign(design)
                    } label: {
                        Image(systemName: design.isFavorite ? "star.fill" : "star")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(design.isFavorite ? StudioTheme.warmAmber : StudioTheme.inkTertiary(scheme))
                            .padding(6)
                            .background(Circle().fill(StudioTheme.elevatedCard(scheme)))
                    }
                    .buttonStyle(.plain)
                    .padding(6)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(design.name)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        .lineLimit(1)
                    HStack {
                        Text(design.sourceKind)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(StudioTheme.deepIndigo)
                        Spacer()
                        Text(design.updatedAt.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 10.5))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                }

                HStack(spacing: 6) {
                    Button("Apply") {
                        if let doc = design.decodedDocument() {
                            let img = appState.imageService.renderDocument(doc, pixelDimension: 512, useCache: false)
                            appState.pickAndApplyIcon(image: img, title: design.name, source: .customCreator, referenceID: design.designID.uuidString)
                        }
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle(compact: true))

                    Button("Edit") {
                        appState.openDesignInCreator(design)
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))

                    Spacer()

                    Menu {
                        Button("Duplicate") {
                            if var doc = design.decodedDocument() {
                                doc.id = UUID()
                                doc.name = "\(design.name) Copy"
                                _ = appState.saveDesign(doc)
                            }
                        }
                        Button("Export PNG…") {
                            if let doc = design.decodedDocument(),
                               let dest = appState.permissionManager.pickExportDestination(defaultName: "\(design.name).png", contentType: .png) {
                                let img = appState.imageService.renderDocument(doc, pixelDimension: 512, useCache: false)
                                if let png = FolderIconService.encodeHighResPNG(from: img, dimension: 512) {
                                    try? png.write(to: dest)
                                    appState.showBanner(.success, title: "Exported \(dest.lastPathComponent)")
                                }
                            }
                        }
                        Divider()
                        Button("Delete", role: .destructive) {
                            appState.deleteDesign(design)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 14))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 24)
                }
            }
        }
    }
}

public struct FavoritesView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var favoriteLibraryIcons: [IconItem] {
        appState.iconCatalog.allIcons.filter { appState.favoriteLibraryIconIDs.contains($0.id) }
    }

    private var favoriteDesigns: [CustomDesign] {
        appState.designs.filter(\.isFavorite)
    }

    private var favoriteEmojiList: [EmojiItem] {
        appState.emojiCatalog.allEmojis.filter { appState.favoriteEmojis.contains($0.character) }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Favorites")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("Quick access to your starred library icons, custom designs, and favorite emojis.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }

                // Favorite Library Icons
                VStack(alignment: .leading, spacing: 10) {
                    Text("Starred Library Icons (\(favoriteLibraryIcons.count))")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    if favoriteLibraryIcons.isEmpty {
                        Text("Star any folder icon in Icon Library to pin it here.")
                            .font(.system(size: 12))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 124, maximum: 150), spacing: 12)], spacing: 12) {
                            ForEach(favoriteLibraryIcons) { icon in
                                StudioCard(padding: 10, elevated: true) {
                                    VStack(spacing: 8) {
                                        AsyncLibraryIconView(item: icon, imageService: appState.imageService, size: 72)
                                        Text(icon.title)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .lineLimit(1)
                                        HStack(spacing: 6) {
                                            Button("Apply") {
                                                let img = appState.imageService.renderLibraryIcon(icon, pixelDimension: 512)
                                                appState.pickAndApplyIcon(image: img, title: icon.title, source: .library, referenceID: icon.id)
                                            }
                                            .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                                            Button {
                                                appState.toggleFavoriteLibraryIcon(icon.id)
                                            } label: {
                                                Image(systemName: "star.slash")
                                                    .font(.system(size: 11))
                                            }
                                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Favorite Emojis
                VStack(alignment: .leading, spacing: 10) {
                    Text("Favorite Emojis (\(favoriteEmojiList.count))")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    if favoriteEmojiList.isEmpty {
                        Text("Star emojis in Emoji Studio to keep them ready.")
                            .font(.system(size: 12))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 112, maximum: 135), spacing: 10)], spacing: 10) {
                            ForEach(favoriteEmojiList) { item in
                                StudioCard(padding: 10, elevated: true) {
                                    VStack(spacing: 6) {
                                        Text(item.character).font(.system(size: 32))
                                        Text(item.name)
                                            .font(.system(size: 11, weight: .medium))
                                            .lineLimit(1)
                                        Button("Use") {
                                            appState.selectedStudioEmoji = item.character
                                            appState.recordEmojiUsed(item.character)
                                            appState.selectedSection = .emojiStudio
                                        }
                                        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                                    }
                                }
                            }
                        }
                    }
                }

                // Favorite Saved Designs
                VStack(alignment: .leading, spacing: 10) {
                    Text("Starred Custom Designs (\(favoriteDesigns.count))")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    if favoriteDesigns.isEmpty {
                        Text("Star saved projects in My Designs to access them here.")
                            .font(.system(size: 12))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 250), spacing: 12)], spacing: 12) {
                            ForEach(favoriteDesigns, id: \.designID) { design in
                                DesignProjectCard(design: design, appState: appState)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(StudioTheme.canvas(scheme))
    }
}

public struct RecentlyUsedView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Recently Used")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Text("Your recent folder icon applications and emojis for rapid reuse.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    }
                    Spacer()
                }

                // Recent Emojis Strip
                if !appState.recentEmojis.isEmpty {
                    StudioCard(padding: 14, elevated: true) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recent Emojis")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(appState.recentEmojis, id: \.self) { em in
                                        Button {
                                            appState.selectedStudioEmoji = em
                                            appState.selectedSection = .emojiStudio
                                        } label: {
                                            Text(em)
                                                .font(.system(size: 24))
                                                .padding(8)
                                                .background(RoundedRectangle(cornerRadius: 10).fill(StudioTheme.card(scheme)))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }

                // Recent Applications Log
                StudioCard(padding: 16, elevated: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recent Icon Applications (\(appState.recentActivities.count))")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))

                        if appState.recentActivities.isEmpty {
                            Text("Once you apply an icon to a Mac folder, it will appear here with instant 1-click reuse.")
                                .font(.system(size: 12.5))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                .padding(.vertical, 10)
                        } else {
                            VStack(spacing: 8) {
                                ForEach(appState.recentActivities, id: \.activityID) { act in
                                    HStack(spacing: 12) {
                                        Group {
                                            if let png = act.previewPNG, let img = NSImage(data: png) {
                                                Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                                            } else {
                                                Image(systemName: "folder.fill")
                                                    .foregroundStyle(StudioTheme.deepIndigo)
                                            }
                                        }
                                        .frame(width: 36, height: 36)
                                        .padding(4)
                                        .background(RoundedRectangle(cornerRadius: 9).fill(StudioTheme.card(scheme)))

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(act.title)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                            HStack(spacing: 6) {
                                                Text(act.subtitle)
                                                    .font(.system(size: 11.5))
                                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                                Text("·").foregroundStyle(StudioTheme.inkTertiary(scheme))
                                                Text(act.kind)
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundStyle(StudioTheme.deepIndigo)
                                            }
                                        }

                                        Spacer()

                                        Text(act.timestamp.formatted(date: .abbreviated, time: .shortened))
                                            .font(.system(size: 11))
                                            .foregroundStyle(StudioTheme.inkTertiary(scheme))

                                        if act.previewPNG != nil || appState.iconCatalog.icon(withID: act.referenceID) != nil {
                                            Button("Reuse") {
                                                if let img = appState.resolveHighResImage(for: act) {
                                                    appState.pickAndApplyIcon(
                                                        image: img,
                                                        title: act.title,
                                                        source: IconSourceKind(rawValue: act.kind) ?? .library,
                                                        referenceID: act.referenceID
                                                    )
                                                }
                                            }
                                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                                        }
                                    }
                                    .padding(9)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(StudioTheme.card(scheme)))
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(StudioTheme.canvas(scheme))
    }
}
