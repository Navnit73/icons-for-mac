import AppKit
import SwiftUI

public struct HomeView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState
    @State private var quickFilter: String = ""

    public init(appState: AppState) {
        self.appState = appState
    }

    private var customizedFoldersCount: Int {
        appState.folders.filter(\.isCustomized).count
    }

    private var activeBackupsCount: Int {
        appState.backups.filter { !$0.isRestored }.count
    }

    private var filteredFolders: [FolderItem] {
        let q = quickFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return Array(appState.folders.prefix(8)) }
        return appState.folders.filter {
            $0.folderName.lowercased().contains(q) || $0.folderPath.lowercased().contains(q)
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header Strip
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("Folder Studio")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            if appState.licenseManager.isPro {
                                AmberProBadge(text: "PRO")
                            } else {
                                Text("FREE")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(StudioTheme.deepIndigo)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(StudioTheme.indigoWash(scheme)))
                            }
                        }
                        Text("Personalize your Mac folders with photos, emojis, SVGs, and custom compositions.")
                            .font(.system(size: 13))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    }
                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            appState.selectedSection = .myImages
                        } label: {
                            Label("Upload Image", systemImage: "photo.badge.plus")
                        }
                        .buttonStyle(SubtleOutlineButtonStyle())

                        Button {
                            appState.selectedSection = .customCreator
                        } label: {
                            Label("New Design", systemImage: "plus")
                        }
                        .buttonStyle(PrimaryIndigoButtonStyle())
                    }
                }

                // 3-Column KPI Strip (Clean modular metric aesthetic in Pure Apple White + Indigo + Black + Amber)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    KPIMetricCard(
                        title: "Customized Folders",
                        value: "\(customizedFoldersCount)",
                        subtitle: "\(appState.folders.count) tracked",
                        badgeText: customizedFoldersCount > 0 ? "Active" : "Ready",
                        badgeColor: StudioTheme.liveGreen
                    ) {
                        Circle()
                            .fill(StudioTheme.liveGreen)
                            .frame(width: 8, height: 8)
                            .padding(.bottom, 6)
                    }

                    KPIMetricCard(
                        title: "Saved Designs",
                        value: "\(appState.designs.count)",
                        subtitle: appState.licenseManager.isPro ? "Unlimited" : "/ \(LicenseManager.freeDesignLimit) free",
                        badgeText: nil
                    ) {
                        StudioMiniSparkline(values: [2, 3, 2, 4, 3, 5, 4, 3, 6, 4, 8, Double(max(appState.designs.count + 3, 5))])
                    }

                    KPIMetricCard(
                        title: "Backups Ready",
                        value: "\(activeBackupsCount)",
                        subtitle: "safe restore",
                        badgeText: appState.autoBackupEnabled ? "Auto" : "Manual",
                        badgeColor: StudioTheme.amberDeep
                    ) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(StudioTheme.warmAmber)
                            .frame(width: 44, height: 5)
                            .padding(.bottom, 6)
                    }
                }

                // Studio Capabilities & Overview Card (Ring Metrics + Quick Launchers)
                StudioCard(padding: 18, elevated: true) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Studio Overview")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            Spacer()
                            Button("Browse All 320+ Icons") {
                                appState.selectedSection = .iconLibrary
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioTheme.deepIndigo)
                            .buttonStyle(.plain)
                        }

                        HStack(spacing: 24) {
                            StudioRingMetric(
                                progress: min(1.0, Double(appState.iconCatalog.allIcons.count) / 320.0),
                                icon: "folder.fill",
                                accent: StudioTheme.deepIndigo,
                                title: "Built-in Library",
                                value: "\(appState.iconCatalog.allIcons.count)",
                                subtitle: "10 curated collections"
                            )

                            Divider().frame(height: 44)

                            StudioRingMetric(
                                progress: min(1.0, Double(appState.emojiCatalog.allEmojis.count) / 260.0),
                                icon: "face.smiling",
                                accent: StudioTheme.warmAmber,
                                title: "Emoji Studio",
                                value: "\(appState.emojiCatalog.allEmojis.count)",
                                subtitle: appState.preferredEmojiProvider.displayName
                            )

                            Divider().frame(height: 44)

                            StudioRingMetric(
                                progress: min(1.0, Double(max(appState.uploadedImages.count, 1)) / 20.0),
                                icon: "photo.fill",
                                accent: StudioTheme.richBlack,
                                title: "My Images",
                                value: "\(appState.uploadedImages.count)",
                                subtitle: "Non-destructive originals"
                            )

                            Spacer()
                        }

                        Divider()

                        // Quick Creation Entry Points
                        HStack(spacing: 10) {
                            QuickLaunchTile(
                                icon: "photo.badge.plus",
                                title: "Photo to Folder",
                                subtitle: "PNG, HEIC, WEBP, SVG",
                                accent: StudioTheme.deepIndigo
                            ) { appState.selectedSection = .myImages }

                            QuickLaunchTile(
                                icon: "face.smiling.inverse",
                                title: "Emoji Folder",
                                subtitle: "Apple & Twemoji",
                                accent: StudioTheme.warmAmber
                            ) { appState.selectedSection = .emojiStudio }

                            QuickLaunchTile(
                                icon: "square.stack.3d.up.fill",
                                title: "Bulk Customize",
                                subtitle: "Auto-match folders",
                                accent: StudioTheme.richBlack
                            ) { appState.selectedSection = .bulkEditor }

                            QuickLaunchTile(
                                icon: "arrow.uturn.backward.circle.fill",
                                title: "Restore Backups",
                                subtitle: "One-click revert",
                                accent: StudioTheme.amberDeep
                            ) { appState.selectedSection = .backupRestore }
                        }
                    }
                }

                // Activity Timeline Card (Amber peak highlights inspired by Mizu Pro chart)
                StudioCard(padding: 16, elevated: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Recent Customization Activity")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            Spacer()
                            Text("\(appState.recentActivities.count) actions logged")
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        }

                        StudioActivityBarChart(
                            values: appState.hourlyActivityHistogram(),
                            leadingLabel: "24 hours ago",
                            trailingLabel: "Now"
                        )
                    }
                }

                // Featured Collection Strip
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Featured Folder Designs")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Spacer()
                        Button("Open Icon Library →") {
                            appState.selectedSection = .iconLibrary
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioTheme.deepIndigo)
                        .buttonStyle(.plain)
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                        ForEach(featuredIcons) { icon in
                            VStack(spacing: 6) {
                                AsyncLibraryIconView(item: icon, imageService: appState.imageService, size: 68)
                                Text(icon.title)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                    .lineLimit(1)
                                Button("Apply") {
                                    let rendered = appState.imageService.renderLibraryIcon(icon, pixelDimension: 512)
                                    appState.pickAndApplyIcon(image: rendered, title: icon.title, source: .library, referenceID: icon.id)
                                }
                                .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(StudioTheme.elevatedCard(scheme))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
                            )
                        }
                    }
                }

                // Live Managed Folders Panel (Inspired by bottom live list + quick search bar)
                StudioCard(padding: 16, elevated: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            HStack(spacing: 6) {
                                Text("Managed Folders")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                Text("\(appState.folders.count)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                            }
                            Spacer()
                            Button {
                                let urls = appState.permissionManager.pickFolders(allowsMultiple: true, title: "Add Folders to Track", prompt: "Add")
                                appState.addFoldersToWorkspace(urls)
                            } label: {
                                Label("Add Folder", systemImage: "folder.badge.plus")
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        }

                        if filteredFolders.isEmpty {
                            HStack(spacing: 12) {
                                Image(systemName: "folder.badge.plus")
                                    .font(.system(size: 22))
                                    .foregroundStyle(StudioTheme.deepIndigo)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(appState.folders.isEmpty ? "No folders customized yet" : "No matching folders")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                    Text("Select any icon, emoji, or image and apply it to a Mac folder — it will appear here with 1-click Finder access and restore.")
                                        .font(.system(size: 12))
                                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                }
                                Spacer()
                            }
                            .padding(.vertical, 10)
                        } else {
                            VStack(spacing: 8) {
                                ForEach(filteredFolders, id: \.folderID) { folder in
                                    ManagedFolderCompactRow(folder: folder, appState: appState)
                                }
                            }
                        }

                        QuickFilterBar(
                            text: $quickFilter,
                            placeholder: "Filter managed folders by name or path…",
                            shortcutHint: "⌘K"
                        )
                    }
                }
            }
            .padding(24)
        }
        .background(StudioTheme.canvas(scheme))
    }

    private var featuredIcons: [IconItem] {
        let ids = ["3d-indigo-studio", "dev-code", "per-photos", "aes-lavender", "min-white-indigo", "3d-amber-gold"]
        return ids.compactMap { appState.iconCatalog.icon(withID: $0) }
    }
}

private struct QuickLaunchTile: View {
    @Environment(\.colorScheme) private var scheme
    let icon: String
    let title: String
    let subtitle: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(accent.opacity(scheme == .dark ? 0.25 : 0.11))
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(accent == StudioTheme.richBlack && scheme == .dark ? .white : accent)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(StudioTheme.card(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(StudioTheme.hairline(scheme), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ManagedFolderCompactRow: View {
    @Environment(\.colorScheme) private var scheme
    let folder: FolderItem
    let appState: AppState

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let data = folder.appliedPreviewPNG, let img = NSImage(data: data) {
                    Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                } else {
                    Image(nsImage: appState.folderIconService.currentIcon(for: folder.url))
                        .resizable().aspectRatio(contentMode: .fit)
                }
            }
            .frame(width: 34, height: 34)
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(StudioTheme.card(scheme))
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(folder.folderName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text(folder.displayPath)
                        .font(.system(size: 11.5))
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                HStack(spacing: 8) {
                    Text(folder.appliedIconTitle.isEmpty ? "Default macOS Folder" : folder.appliedIconTitle)
                        .font(.system(size: 11))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    Text("·")
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    Text(folder.appliedSourceKind)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(StudioTheme.deepIndigo)
                    if !folder.existsOnDisk {
                        Text("Missing")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(StudioTheme.dangerRed)
                    }
                }
            }

            Spacer()

            HStack(spacing: 6) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([folder.url])
                } label: {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                .help("Reveal in Finder")
                .disabled(!folder.existsOnDisk)

                if folder.isCustomized {
                    Button {
                        appState.restoreFolder(folder)
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                    .help("Restore Original Icon")
                    .disabled(!folder.existsOnDisk)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(StudioTheme.card(scheme))
        )
    }
}
