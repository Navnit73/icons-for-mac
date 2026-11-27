import AppKit
import SwiftUI

public struct FolderManagerView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var searchText: String = ""
    @State private var previewingFolder: FolderItem? = nil
    @State private var replacingFolder: FolderItem? = nil

    public init(appState: AppState) {
        self.appState = appState
    }

    private var filteredFolders: [FolderItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return appState.folders }
        return appState.folders.filter {
            $0.folderName.lowercased().contains(q)
            || $0.folderPath.lowercased().contains(q)
            || $0.appliedIconTitle.lowercased().contains(q)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("My Folders")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("Only explicitly selected folders are tracked — Folder Studio never scans your Mac.")
                        .font(.system(size: 12))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }
                Spacer()
                QuickFilterBar(text: $searchText, placeholder: "Filter folders…")
                    .frame(minWidth: 140, idealWidth: 200, maxWidth: 230)
                Button {
                    let urls = appState.permissionManager.pickFolders(allowsMultiple: true, title: "Add Folders to My Folders", prompt: "Add")
                    appState.addFoldersToWorkspace(urls)
                } label: {
                    Label("Add Folders…", systemImage: "folder.badge.plus")
                }
                .buttonStyle(PrimaryIndigoButtonStyle())
            }
            .padding(18)

            Divider()

            if filteredFolders.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "folder.badge.questionmark")
                        .font(.system(size: 36))
                        .foregroundStyle(StudioTheme.deepIndigo)
                    Text(appState.folders.isEmpty ? "No Tracked Folders Yet" : "No Matching Folders")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("Add folders manually or apply any icon from the Library, Emoji Studio, or My Images.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    Button {
                        let urls = appState.permissionManager.pickFolders(allowsMultiple: true, title: "Select Folders", prompt: "Add")
                        appState.addFoldersToWorkspace(urls)
                    } label: {
                        Label("Choose Mac Folders…", systemImage: "folder.badge.plus")
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(filteredFolders, id: \.folderID) { folder in
                            FolderManagerRow(
                                folder: folder,
                                appState: appState,
                                onPreview: { previewingFolder = folder },
                                onReplace: { replacingFolder = folder }
                            )
                        }
                    }
                    .padding(18)
                }
            }
        }
        .background(StudioTheme.canvas(scheme))
        .sheet(item: $previewingFolder) { folder in
            FolderIconDetailSheet(folder: folder, appState: appState)
        }
        .sheet(item: $replacingFolder) { folder in
            ReplaceFolderIconSheet(folder: folder, appState: appState)
        }
    }
}

private struct FolderManagerRow: View {
    @Environment(\.colorScheme) private var scheme
    let folder: FolderItem
    let appState: AppState
    let onPreview: () -> Void
    let onReplace: () -> Void

    var body: some View {
        let validation = appState.permissionManager.validateFolder(at: folder.url)
        StudioCard(padding: 13, elevated: true) {
            HStack(spacing: 14) {
                Button(action: onPreview) {
                    Group {
                        if folder.existsOnDisk {
                            Image(nsImage: appState.folderIconService.currentIcon(for: folder.url, size: CGSize(width: 96, height: 96)))
                                .resizable().aspectRatio(contentMode: .fit)
                        } else if let png = folder.appliedPreviewPNG, let img = NSImage(data: png) {
                            Image(nsImage: img).resizable().aspectRatio(contentMode: .fit).opacity(0.55)
                        } else {
                            Image(systemName: "folder.fill").font(.system(size: 32)).foregroundStyle(StudioTheme.inkTertiary(scheme))
                        }
                    }
                    .frame(width: 48, height: 48)
                    .padding(5)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(StudioTheme.card(scheme)))
                }
                .buttonStyle(.plain)
                .help("Preview Icon")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(folder.folderName)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Text(validation.statusBadge)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(validation.isWritable ? StudioTheme.liveGreen : StudioTheme.dangerRed)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(validation.isWritable ? StudioTheme.liveGreen.opacity(0.12) : StudioTheme.dangerRed.opacity(0.12))
                            )
                    }

                    Text(folder.displayPath)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    HStack(spacing: 8) {
                        Text("Icon: \(folder.appliedIconTitle.isEmpty ? "Default" : folder.appliedIconTitle)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        Text("·").foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text("Source: \(folder.appliedSourceKind)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(StudioTheme.deepIndigo)
                        Text("·").foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text("Updated \(folder.lastCustomizedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.system(size: 11))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                }

                Spacer()

                HStack(spacing: 6) {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([folder.url])
                    } label: {
                        Label("Finder", systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                    .disabled(!folder.existsOnDisk)

                    Button(action: onPreview) {
                        Image(systemName: "eye")
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                    .help("Preview Icon")

                    Button(action: onReplace) {
                        Label("Change Icon", systemImage: "paintbrush")
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                    .disabled(!validation.isWritable)

                    Button {
                        appState.restoreFolder(folder)
                    } label: {
                        Label("Restore", systemImage: "arrow.uturn.backward")
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                    .disabled(!validation.isWritable || (!folder.isCustomized && !appState.folderIconService.hasCustomIcon(at: folder.url)))

                    Button {
                        appState.removeFolderFromHistory(folder)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(StudioTheme.dangerRed)
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                    .help("Remove from Folder Studio history (does not delete folder files)")
                }
            }
        }
    }
}

private struct FolderIconDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let folder: FolderItem
    let appState: AppState

    var body: some View {
        VStack(spacing: 16) {
            Text(folder.folderName)
                .font(.system(size: 18, weight: .bold, design: .rounded))
            Group {
                if folder.existsOnDisk {
                    Image(nsImage: appState.folderIconService.currentIcon(for: folder.url, size: CGSize(width: 256, height: 256)))
                        .resizable().aspectRatio(contentMode: .fit)
                } else if let png = folder.appliedPreviewPNG, let img = NSImage(data: png) {
                    Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                }
            }
            .frame(width: 180, height: 180)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(StudioTheme.card(scheme)))

            Text(folder.folderPath)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button("Open in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([folder.url])
                }
                .buttonStyle(SubtleOutlineButtonStyle())
                .disabled(!folder.existsOnDisk)

                Button("Restore Original") {
                    appState.restoreFolder(folder)
                    dismiss()
                }
                .buttonStyle(BlackPillButtonStyle())
                .disabled(!folder.existsOnDisk)

                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryIndigoButtonStyle())
            }
        }
        .padding(24)
        .frame(width: 440)
    }
}

private struct ReplaceFolderIconSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let folder: FolderItem
    let appState: AppState
    @State private var query = ""

    var body: some View {
        let icons = appState.iconCatalog.search(query: query)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Choose New Icon for \"\(folder.folderName)\"")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("Pick from your saved designs or the built-in icon library.")
                        .font(.system(size: 12))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            }

            QuickFilterBar(text: $query, placeholder: "Search icons…")

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !appState.designs.isEmpty && query.isEmpty {
                        Text("My Saved Designs")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 10)], spacing: 10) {
                            ForEach(appState.designs, id: \.designID) { design in
                                Button {
                                    if let doc = design.decodedDocument() {
                                        let img = appState.imageService.renderDocument(doc, pixelDimension: 512, useCache: false)
                                        appState.applyIcon(image: img, to: folder.url, title: design.name, source: .customCreator, referenceID: design.designID.uuidString)
                                        dismiss()
                                    }
                                } label: {
                                    VStack(spacing: 4) {
                                        if let png = design.thumbnailPNG, let img = NSImage(data: png) {
                                            Image(nsImage: img).resizable().aspectRatio(contentMode: .fit).frame(width: 56, height: 56)
                                        }
                                        Text(design.name).font(.system(size: 10.5, weight: .medium)).lineLimit(1)
                                    }
                                    .padding(8)
                                    .frame(maxWidth: .infinity)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(StudioTheme.card(scheme)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text("Built-in Library (\(icons.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 10)], spacing: 10) {
                        ForEach(icons) { icon in
                            Button {
                                let img = appState.imageService.renderLibraryIcon(icon, pixelDimension: 512)
                                appState.applyIcon(image: img, to: folder.url, title: icon.title, source: .library, referenceID: icon.id)
                                dismiss()
                            } label: {
                                VStack(spacing: 4) {
                                    AsyncLibraryIconView(item: icon, imageService: appState.imageService, size: 56)
                                    Text(icon.title).font(.system(size: 10.5, weight: .medium)).lineLimit(1)
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity)
                                .background(RoundedRectangle(cornerRadius: 10).fill(StudioTheme.card(scheme)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 620, height: 520)
    }
}
