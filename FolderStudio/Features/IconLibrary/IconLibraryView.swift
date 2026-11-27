import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct IconLibraryView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var searchText: String = ""
    @State private var selectedCollection: IconCollection? = nil
    @State private var selectedStyle: FolderChassisStyle? = nil
    @State private var selectedIcon: IconItem? = nil

    public init(appState: AppState) {
        self.appState = appState
    }

    private var filteredIcons: [IconItem] {
        appState.iconCatalog.search(
            query: searchText,
            collection: selectedCollection,
            style: selectedStyle
        )
    }

    private var activeIcon: IconItem? {
        selectedIcon ?? filteredIcons.first
    }

    public var body: some View {
        GeometryReader { geo in
            let inspectorW: CGFloat = geo.size.width < 760 ? 252 : 300
            HStack(spacing: 0) {
                // Left / Center Grid Browser
                VStack(spacing: 0) {
                // Header & Controls
                VStack(alignment: .leading, spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Built-in Icon Library")
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                Text("\(filteredIcons.count) of \(appState.iconCatalog.allIcons.count) curated macOS folder compositions")
                                    .font(.system(size: 12))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()

                            Picker("Style", selection: $selectedStyle) {
                                Text("All Styles").tag(Optional<FolderChassisStyle>.none)
                                ForEach(FolderChassisStyle.allCases.filter { $0 != .none }) { style in
                                    Text(style.shortLabel).tag(Optional(style))
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(width: 130)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Built-in Icon Library")
                                    .font(.system(size: 19, weight: .bold, design: .rounded))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                Text("\(filteredIcons.count) of \(appState.iconCatalog.allIcons.count) folder icons")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            HStack(spacing: 10) {
                                Picker("Style", selection: $selectedStyle) {
                                    Text("All Styles").tag(Optional<FolderChassisStyle>.none)
                                    ForEach(FolderChassisStyle.allCases.filter { $0 != .none }) { style in
                                        Text(style.shortLabel).tag(Optional(style))
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(width: 135)
                                Spacer()
                            }
                        }
                    }

                    QuickFilterBar(text: $searchText, placeholder: "Search 320+ folder icons (e.g. developer, pastel, 3D, finance, photos)…")

                    // 10 Collection Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            CollectionChip(
                                title: "All (\(appState.iconCatalog.allIcons.count))",
                                icon: "square.grid.2x2",
                                isSelected: selectedCollection == nil
                            ) { selectedCollection = nil }

                            ForEach(IconCollection.allCases) { coll in
                                let count = appState.iconCatalog.icons(in: coll).count
                                CollectionChip(
                                    title: "\(coll.rawValue) (\(count))",
                                    icon: coll.systemImage,
                                    isSelected: selectedCollection == coll
                                ) { selectedCollection = coll }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .padding(18)

                Divider()

                // Responsive Lazy Grid
                if filteredIcons.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 32))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text("No folder icons match your filter")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Button("Reset Filters") {
                            searchText = ""
                            selectedCollection = nil
                            selectedStyle = nil
                        }
                        .buttonStyle(SubtleOutlineButtonStyle())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 118, maximum: 142), spacing: 12)], spacing: 12) {
                            ForEach(filteredIcons) { item in
                                IconLibraryTile(
                                    item: item,
                                    imageService: appState.imageService,
                                    isSelected: activeIcon?.id == item.id,
                                    isFavorite: appState.favoriteLibraryIconIDs.contains(item.id),
                                    onSelect: { selectedIcon = item },
                                    onToggleFavorite: { appState.toggleFavoriteLibraryIcon(item.id) }
                                )
                            }
                        }
                        .padding(18)
                    }
                }
            }
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .background(StudioTheme.canvas(scheme))

                // Right Live Preview & Apply Inspector
                if let icon = activeIcon {
                    Divider()
                    IconLibraryInspector(icon: icon, appState: appState)
                        .frame(width: inspectorW)
                        .frame(maxHeight: .infinity)
                }
            }
        }
    }
}

private struct CollectionChip: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(isSelected ? .white : StudioTheme.inkPrimary(scheme))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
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

private struct IconLibraryTile: View {
    @Environment(\.colorScheme) private var scheme
    let item: IconItem
    let imageService: ImageProcessingService
    let isSelected: Bool
    let isFavorite: Bool
    let onSelect: () -> Void
    let onToggleFavorite: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    AsyncLibraryIconView(item: item, imageService: imageService, size: 78)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)

                    Button(action: onToggleFavorite) {
                        Image(systemName: isFavorite ? "star.fill" : "star")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isFavorite ? StudioTheme.warmAmber : StudioTheme.inkTertiary(scheme))
                            .padding(4)
                            .background(Circle().fill(StudioTheme.elevatedCard(scheme).opacity(0.9)))
                    }
                    .buttonStyle(.plain)
                }

                VStack(spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        .lineLimit(1)
                    Text(item.folderStyle.shortLabel)
                        .font(.system(size: 10))
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isSelected ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(isSelected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct IconLibraryInspector: View {
    @Environment(\.colorScheme) private var scheme
    let icon: IconItem
    let appState: AppState
    @State private var previewOnDarkDesktop = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Live Preview Stage
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(previewOnDarkDesktop ? StudioTheme.obsidianSurface : Color(red: 0.96, green: 0.965, blue: 0.985))
                        VStack(spacing: 8) {
                            AsyncLibraryIconView(item: icon, imageService: appState.imageService, size: 156)
                            Text(icon.title)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(previewOnDarkDesktop ? .white : StudioTheme.richBlack)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(previewOnDarkDesktop ? Color.white.opacity(0.10) : Color.black.opacity(0.05))
                                )
                        }
                    }
                    .frame(height: 215)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
                    )

                    HStack {
                        Text("Finder Preview")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Spacer()
                        Picker("", selection: $previewOnDarkDesktop) {
                            Text("Light").tag(false)
                            Text("Dark").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 110)
                    }
                }

                // Title & Metadata
                VStack(alignment: .leading, spacing: 6) {
                    Text(icon.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    HStack(spacing: 6) {
                        Label(icon.collection.rawValue, systemImage: icon.collection.systemImage)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(StudioTheme.deepIndigo)
                        Text("·")
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text(icon.folderStyle.rawValue)
                            .font(.system(size: 11.5))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    }
                    Text(icon.collection.tagline)
                        .font(.system(size: 12))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }

                // Actions
                VStack(spacing: 8) {
                    Button {
                        let rendered = appState.imageService.renderLibraryIcon(icon, pixelDimension: 512)
                        appState.pickAndApplyIcon(image: rendered, title: icon.title, source: .library, referenceID: icon.id)
                    } label: {
                        HStack {
                            Image(systemName: "folder.badge.gearshape")
                            Text("Apply to Folder…")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle())

                    Button {
                        appState.openDocumentInCreator(icon.toIconDocument())
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                            Text("Customize in Creator")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(BlackPillButtonStyle())

                    HStack(spacing: 8) {
                        Button {
                            appState.toggleFavoriteLibraryIcon(icon.id)
                        } label: {
                            let isFav = appState.favoriteLibraryIconIDs.contains(icon.id)
                            Label(isFav ? "Favorited" : "Favorite", systemImage: isFav ? "star.fill" : "star")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SubtleOutlineButtonStyle())

                        Button {
                            if let dest = appState.permissionManager.pickExportDestination(defaultName: "\(icon.id).png", contentType: .png) {
                                let img = appState.imageService.renderLibraryIcon(icon, pixelDimension: 512)
                                if let png = FolderIconService.encodeHighResPNG(from: img, dimension: 512) {
                                    try? png.write(to: dest)
                                    appState.showBanner(.success, title: "Exported \(dest.lastPathComponent)")
                                }
                            }
                        } label: {
                            Label("PNG", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SubtleOutlineButtonStyle())
                    }
                }

                Divider()

                // Palette & Tags
                VStack(alignment: .leading, spacing: 8) {
                    Text("Composition Details")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    HStack(spacing: 8) {
                        Circle().fill(icon.primaryColor.swiftUIColor).frame(width: 18, height: 18)
                            .overlay(Circle().stroke(Color.black.opacity(0.15), lineWidth: 1))
                        Text(icon.primaryColor.hexString)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        Spacer()
                        Text("512 × 512 px")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                    if !icon.tags.isEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(icon.tags.prefix(8), id: \.self) { tag in
                                Text("#\(tag)")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(StudioTheme.card(scheme)))
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(StudioTheme.sidebar(scheme))
    }
}
