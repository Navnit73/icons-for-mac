import AppKit
import SwiftUI

public struct ContentView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    private let sidebarGroups: [(title: String, items: [SidebarSection])] = [
        ("Overview", [.home]),
        ("Create", [.iconLibrary, .emojiStudio, .myImages, .customCreator]),
        ("Manage", [.myDesigns, .myFolders, .bulkEditor]),
        ("Collections", [.favorites, .recentlyUsed]),
        ("System", [.backupRestore, .settings])
    ]

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationSplitView {
            // Native macOS Sidebar styled in Pure Apple White + Deep Indigo + Black + Amber
            VStack(spacing: 0) {
                // Brand Mark Header
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(StudioTheme.deepIndigo)
                            .frame(width: 30, height: 30)
                        Image(systemName: "folder.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                        Circle()
                            .fill(StudioTheme.warmAmber)
                            .frame(width: 7, height: 7)
                            .offset(x: 9, y: -8)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 5) {
                            Text("Folder Studio")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            if appState.licenseManager.isPro {
                                AmberProBadge(text: "PRO")
                            }
                        }
                        Text("macOS Icon Suite")
                            .font(.system(size: 10.5))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 10)

                // Sidebar Quick Search Trigger (⌘K)
                Button {
                    appState.isCommandPalettePresented = true
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("Quick Jump…")
                            .font(.system(size: 12))
                        Spacer()
                        Text("⌘K")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(RoundedRectangle(cornerRadius: 4).fill(StudioTheme.card(scheme)))
                    }
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(StudioTheme.elevatedCard(scheme)))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(StudioTheme.hairline(scheme), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(sidebarGroups, id: \.title) { group in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(group.title.uppercased())
                                    .font(.system(size: 10, weight: .bold))
                                    .tracking(0.6)
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                    .padding(.horizontal, 10)
                                    .padding(.bottom, 2)

                                ForEach(group.items) { section in
                                    SidebarNavRow(
                                        section: section,
                                        isSelected: appState.selectedSection == section,
                                        badgeText: badgeCount(for: section)
                                    ) {
                                        appState.selectedSection = section
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 14)
                }

                Divider()

                // Compact Footer Pro / Status Strip
                HStack(spacing: 8) {
                    Circle()
                        .fill(StudioTheme.liveGreen)
                        .frame(width: 7, height: 7)
                    Text("Offline Ready")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    Spacer()
                    if !appState.licenseManager.isPro {
                        Button("Upgrade") {
                            appState.proPromptFeature = nil
                            appState.isProUpgradeSheetPresented = true
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(StudioTheme.amberDeep)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
            }
            .background(StudioTheme.sidebar(scheme))
            .navigationSplitViewColumnWidth(min: 205, ideal: 222, max: 255)
        } detail: {
            ZStack(alignment: .top) {
                detailDestination(for: appState.selectedSection)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let banner = appState.banner {
                    StatusBannerOverlay(banner: banner, appState: appState)
                        .padding(.top, 12)
                        .padding(.horizontal, 20)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.18), value: appState.banner?.id)
        }
        .preferredColorScheme(appState.appearance.colorScheme)
        .sheet(isPresented: $appState.isOpenSourceLicensesPresented) {
            OpenSourceLicensesSheet(svgService: appState.svgService)
        }
        .sheet(isPresented: $appState.isProUpgradeSheetPresented) {
            ProUpgradeSheet(appState: appState)
        }
        .sheet(isPresented: $appState.isCommandPalettePresented) {
            CommandPaletteSheet(appState: appState)
        }
    }

    @ViewBuilder
    private func detailDestination(for section: SidebarSection) -> some View {
        switch section {
        case .home:
            HomeView(appState: appState)
        case .iconLibrary:
            IconLibraryView(appState: appState)
        case .emojiStudio:
            EmojiStudioView(appState: appState)
        case .myDesigns:
            MyDesignsView(appState: appState)
        case .myImages:
            ImageImporterView(appState: appState)
        case .customCreator:
            CustomCreatorView(appState: appState)
        case .myFolders:
            FolderManagerView(appState: appState)
        case .bulkEditor:
            BulkEditorView(appState: appState)
        case .favorites:
            FavoritesView(appState: appState)
        case .recentlyUsed:
            RecentlyUsedView(appState: appState)
        case .backupRestore:
            BackupRestoreView(appState: appState)
        case .settings:
            SettingsView(appState: appState)
        }
    }

    private func badgeCount(for section: SidebarSection) -> String? {
        switch section {
        case .iconLibrary: return "\(appState.iconCatalog.allIcons.count)"
        case .myDesigns: return appState.designs.isEmpty ? nil : "\(appState.designs.count)"
        case .myImages: return appState.uploadedImages.isEmpty ? nil : "\(appState.uploadedImages.count)"
        case .myFolders: return appState.folders.isEmpty ? nil : "\(appState.folders.count)"
        case .backupRestore:
            let active = appState.backups.filter { !$0.isRestored }.count
            return active == 0 ? nil : "\(active)"
        default: return nil
        }
    }
}

private struct SidebarNavRow: View {
    @Environment(\.colorScheme) private var scheme
    let section: SidebarSection
    let isSelected: Bool
    let badgeText: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : StudioTheme.inkSecondary(scheme))
                    .frame(width: 18)

                Text(section.rawValue)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : StudioTheme.inkPrimary(scheme))

                Spacer()

                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? .white.opacity(0.9) : StudioTheme.inkTertiary(scheme))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule().fill(isSelected ? Color.white.opacity(0.20) : StudioTheme.elevatedCard(scheme))
                        )
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(isSelected ? StudioTheme.deepIndigo : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct StatusBannerOverlay: View {
    @Environment(\.colorScheme) private var scheme
    let banner: StatusBannerMessage
    let appState: AppState

    private var accentColor: Color {
        switch banner.kind {
        case .success: return StudioTheme.liveGreen
        case .error: return StudioTheme.dangerRed
        case .info: return StudioTheme.deepIndigo
        }
    }

    private var iconName: String {
        switch banner.kind {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: iconName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(accentColor)

            VStack(alignment: .leading, spacing: 1) {
                Text(banner.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                if let detail = banner.detail {
                    Text(detail)
                        .font(.system(size: 11.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }
            }

            Spacer(minLength: 12)

            if banner.canUndo {
                Button("Undo") {
                    appState.undoLastFolderChange()
                }
                .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            }

            Button {
                appState.dismissBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: 620)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(StudioTheme.elevatedCard(scheme))
                .shadow(color: Color.black.opacity(0.12), radius: 14, x: 0, y: 5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(accentColor.opacity(0.35), lineWidth: 1.2)
        )
    }
}

private struct CommandPaletteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState
    @State private var query: String = ""

    var body: some View {
        let matchingSections = SidebarSection.allCases.filter {
            query.isEmpty || $0.rawValue.localizedCaseInsensitiveContains(query)
        }
        let matchingIcons = query.isEmpty ? [] : Array(appState.iconCatalog.search(query: query).prefix(8))
        let matchingEmojis = query.isEmpty ? [] : Array(appState.emojiCatalog.search(query: query).prefix(8))

        VStack(alignment: .leading, spacing: 12) {
            QuickFilterBar(text: $query, placeholder: "Jump to section, search 320+ icons, or find an emoji…", shortcutHint: "ESC")

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !matchingSections.isEmpty {
                        Text("SECTIONS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        ForEach(matchingSections) { sec in
                            Button {
                                appState.selectedSection = sec
                                dismiss()
                            } label: {
                                HStack {
                                    Image(systemName: sec.systemImage)
                                        .foregroundStyle(StudioTheme.deepIndigo)
                                        .frame(width: 20)
                                    Text(sec.rawValue)
                                        .font(.system(size: 13, weight: .medium))
                                    Spacer()
                                    Text(sec.groupTitle)
                                        .font(.system(size: 11))
                                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(StudioTheme.card(scheme)))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !matchingIcons.isEmpty {
                        Text("BUILT-IN ICONS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        ForEach(matchingIcons) { ic in
                            Button {
                                let img = appState.imageService.renderLibraryIcon(ic, pixelDimension: 512)
                                dismiss()
                                appState.pickAndApplyIcon(image: img, title: ic.title, source: .library, referenceID: ic.id)
                            } label: {
                                HStack {
                                    AsyncLibraryIconView(item: ic, imageService: appState.imageService, size: 28)
                                    Text(ic.title).font(.system(size: 13, weight: .medium))
                                    Spacer()
                                    Text("Apply to Folder…").font(.system(size: 11, weight: .semibold)).foregroundStyle(StudioTheme.deepIndigo)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8).fill(StudioTheme.card(scheme)))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !matchingEmojis.isEmpty {
                        Text("EMOJIS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        ForEach(matchingEmojis) { em in
                            Button {
                                appState.recordEmojiUsed(em.character)
                                appState.selectedSection = .emojiStudio
                                dismiss()
                            } label: {
                                HStack {
                                    Text(em.character).font(.system(size: 20))
                                    Text(em.name).font(.system(size: 13, weight: .medium))
                                    Spacer()
                                    Text(em.category.rawValue).font(.system(size: 11)).foregroundStyle(StudioTheme.inkTertiary(scheme))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8).fill(StudioTheme.card(scheme)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxHeight: 340)
        }
        .padding(18)
        .frame(width: 520)
    }
}
