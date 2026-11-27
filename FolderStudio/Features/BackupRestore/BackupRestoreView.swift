import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct BackupRestoreView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var selectedBackupIDs: Set<UUID> = []
    @State private var showRestored: Bool = true
    @State private var confirmRestoreAll: Bool = false

    public init(appState: AppState) {
        self.appState = appState
    }

    private var displayedBackups: [BackupRecord] {
        showRestored ? appState.backups : appState.backups.filter { !$0.isRestored }
    }

    private var unrestoredCount: Int {
        appState.backups.filter { !$0.isRestored }.count
    }

    @ViewBuilder
    private var backupActionButtons: some View {
        if !selectedBackupIDs.isEmpty {
            Button("Restore Selected (\(selectedBackupIDs.count))") {
                let chosen = appState.backups.filter { selectedBackupIDs.contains($0.backupID) }
                var earliestByPath: [String: BackupRecord] = [:]
                for rec in chosen.reversed() where earliestByPath[rec.folderPath] == nil {
                    earliestByPath[rec.folderPath] = rec
                }
                var ok = 0
                var skipped = 0
                for (_, rec) in earliestByPath {
                    if appState.restoreBackupRecord(rec, silent: true) { ok += 1 } else { skipped += 1 }
                }
                selectedBackupIDs.removeAll()
                let note = skipped > 0 ? " (\(skipped) unavailable)" : ""
                appState.showBanner(skipped == 0 ? .success : .info, title: "Restored \(ok) selected folder\(ok == 1 ? "" : "s")\(note)")
            }
            .buttonStyle(BlackPillButtonStyle(compact: true))
        }

        Button {
            if let data = appState.exportConfigurationBundle(),
               let dest = appState.permissionManager.pickExportDestination(
                defaultName: "FolderStudio-Backup-\(Date().formatted(.iso8601.year().month().day())).json",
                contentType: .json
               ) {
                do {
                    try data.write(to: dest, options: .atomic)
                    appState.showBanner(.success, title: "Exported configuration to \(dest.lastPathComponent)")
                } catch {
                    appState.showBanner(.error, title: "Export Failed", detail: error.localizedDescription)
                }
            }
        } label: {
            Label("Export Config…", systemImage: "square.and.arrow.up")
        }
        .buttonStyle(SubtleOutlineButtonStyle(compact: true))

        Button {
            if let src = appState.permissionManager.pickConfigurationImportFile(),
               let data = try? Data(contentsOf: src) {
                do {
                    let res = try appState.importConfigurationBundle(from: data)
                    appState.showBanner(
                        .success,
                        title: "Imported Configuration",
                        detail: "Added \(res.designs) designs, \(res.presets) presets, and \(res.backups) backup records."
                    )
                } catch {
                    appState.showBanner(.error, title: "Import Failed", detail: error.localizedDescription)
                }
            }
        } label: {
            Label("Import Config…", systemImage: "square.and.arrow.down")
        }
        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Backup & Restore")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Text("Original folder icon states are captured before every modification. Folder files are never altered or deleted.")
                            .font(.system(size: 12))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    }
                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            appState.undoLastFolderChange()
                        } label: {
                            Label("Undo Last Change", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(SubtleOutlineButtonStyle())
                        .disabled(!appState.canUndoFolderChange)

                        Button {
                            confirmRestoreAll = true
                        } label: {
                            Label("Restore All (\(unrestoredCount))", systemImage: "arrow.counterclockwise.circle.fill")
                        }
                        .buttonStyle(PrimaryIndigoButtonStyle())
                        .disabled(unrestoredCount == 0)
                    }
                }

                // Toolbar Actions (responsive wrap for narrow windows)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        Toggle("Auto-Backup", isOn: $appState.autoBackupEnabled)
                            .toggleStyle(.switch)
                            .tint(StudioTheme.deepIndigo)
                            .font(.system(size: 12, weight: .medium))

                        Divider().frame(height: 18)

                        Toggle("Show Restored", isOn: $showRestored)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 12))

                        Spacer(minLength: 8)

                        backupActionButtons
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            Toggle("Auto-Backup", isOn: $appState.autoBackupEnabled)
                                .toggleStyle(.switch)
                                .tint(StudioTheme.deepIndigo)
                                .font(.system(size: 12, weight: .medium))
                            Toggle("Show Restored", isOn: $showRestored)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 12))
                            Spacer()
                        }
                        HStack(spacing: 8) {
                            backupActionButtons
                            Spacer()
                        }
                    }
                }
            }
            .padding(18)

            Divider()

            if displayedBackups.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 36))
                        .foregroundStyle(StudioTheme.warmAmber)
                    Text("No Backup Snapshots Yet")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("Whenever you customize a Mac folder, Folder Studio snapshots its original icon state here so you can restore it anytime.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(displayedBackups, id: \.backupID) { record in
                            BackupRecordRow(
                                record: record,
                                isSelected: selectedBackupIDs.contains(record.backupID),
                                appState: appState,
                                onToggleSelect: {
                                    if selectedBackupIDs.contains(record.backupID) {
                                        selectedBackupIDs.remove(record.backupID)
                                    } else {
                                        selectedBackupIDs.insert(record.backupID)
                                    }
                                }
                            )
                        }
                    }
                    .padding(18)
                }
            }
        }
        .background(StudioTheme.canvas(scheme))
        .confirmationDialog(
            "Restore All Customized Folders?",
            isPresented: $confirmRestoreAll,
            titleVisibility: .visible
        ) {
            Button("Restore All (\(unrestoredCount) Backups)", role: .destructive) {
                appState.restoreAllCustomizedFolders()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Each accessible folder will be restored to the icon state captured before Folder Studio modified it. Missing folders or disconnected drives will be skipped safely.")
        }
    }
}

private struct BackupRecordRow: View {
    @Environment(\.colorScheme) private var scheme
    let record: BackupRecord
    let isSelected: Bool
    let appState: AppState
    let onToggleSelect: () -> Void

    var body: some View {
        let validation = appState.permissionManager.validateFolder(at: URL(fileURLWithPath: record.folderPath, isDirectory: true))
        StudioCard(padding: 12, elevated: true) {
            HStack(spacing: 12) {
                Button(action: onToggleSelect) {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 15))
                        .foregroundStyle(isSelected ? StudioTheme.deepIndigo : StudioTheme.inkTertiary(scheme))
                }
                .buttonStyle(.plain)

                // Original -> Applied Visual Diff
                HStack(spacing: 6) {
                    Group {
                        if record.hadCustomIcon, let orig = record.originalIconPNG, let img = NSImage(data: orig) {
                            Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                        } else {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(Color(red: 0.23, green: 0.62, blue: 1.0))
                        }
                    }
                    .frame(width: 34, height: 34)
                    .help(record.hadCustomIcon ? "Original Custom Icon" : "Default macOS Folder")

                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))

                    Group {
                        if let applied = record.appliedIconPNG, let img = NSImage(data: applied) {
                            Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                        } else {
                            Image(systemName: "sparkles")
                                .foregroundStyle(StudioTheme.deepIndigo)
                        }
                    }
                    .frame(width: 34, height: 34)
                }
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 10).fill(StudioTheme.card(scheme)))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(record.folderName)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))

                        if record.isRestored {
                            Text("Restored")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(StudioTheme.liveGreen)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(StudioTheme.liveGreen.opacity(0.12)))
                        } else if !validation.isWritable {
                            Text(validation.statusBadge)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(StudioTheme.dangerRed)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(StudioTheme.dangerRed.opacity(0.12)))
                        } else {
                            Text("Backed Up")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(StudioTheme.amberDeep)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(StudioTheme.amberWash(scheme)))
                        }
                    }

                    Text(record.displayPath)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    HStack(spacing: 6) {
                        Text("Applied \"\(record.appliedIconTitle)\"")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        Text("·").foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text("Original: \(record.hadCustomIcon ? "Custom Icon" : "macOS Default")")
                            .font(.system(size: 11))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text("·").foregroundStyle(StudioTheme.inkTertiary(scheme))
                        Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 11))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                }

                Spacer()

                Button {
                    _ = appState.restoreBackupRecord(record)
                } label: {
                    Label(record.isRestored ? "Restore Again" : "Restore", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                .disabled(!validation.isWritable)
            }
        }
    }
}
