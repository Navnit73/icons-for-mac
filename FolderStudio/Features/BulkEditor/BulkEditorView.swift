import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct BulkFolderAssignment: Identifiable {
    public let id = UUID()
    public let url: URL
    public var assignedIconID: String
    public var validation: FolderValidationReport
    public var appliedStatus: String? = nil
}

public struct BulkEditorView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    enum AssignmentMode: String, CaseIterable, Identifiable {
        case individual = "Assign Individually"
        case sameForAll = "Same Icon for All"
        var id: String { rawValue }
    }

    @State private var assignments: [BulkFolderAssignment] = []
    @State private var mode: AssignmentMode = .individual
    @State private var sharedIconID: String = "3d-indigo-studio"
    @State private var customRules: [BulkMappingRule] = Array(IconCatalogService.defaultBulkRules.prefix(12))
    @State private var newRuleKeyword: String = ""
    @State private var newRuleIconID: String = "dev-code"
    @State private var presetName: String = ""
    @State private var isDropTargeted: Bool = false
    @State private var isReviewSheetPresented: Bool = false
    @State private var isApplying: Bool = false
    @State private var applyProgress: Double = 0

    public init(appState: AppState) {
        self.appState = appState
    }

    private func addFolders(_ urls: [URL]) {
        for raw in urls {
            let url = raw.standardizedFileURL
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else { continue }
            guard !assignments.contains(where: { $0.url.path == url.path }) else { continue }
            _ = appState.permissionManager.bookmarkStorage.createBookmark(for: url)
            let report = appState.permissionManager.validateFolder(at: url)
            let suggested = appState.iconCatalog.suggestIcon(forFolderName: url.lastPathComponent, customRules: customRules)
            assignments.append(BulkFolderAssignment(
                url: url,
                assignedIconID: mode == .sameForAll ? sharedIconID : suggested.id,
                validation: report
            ))
        }
    }

    private func runAutoSuggest() {
        mode = .individual
        for idx in assignments.indices {
            let name = assignments[idx].url.lastPathComponent
            let suggested = appState.iconCatalog.suggestIcon(forFolderName: name, customRules: customRules)
            assignments[idx].assignedIconID = suggested.id
        }
        appState.showBanner(.info, title: "Auto-suggested icons for \(assignments.count) folders based on folder names")
    }

    private func executeBulkApply() {
        guard appState.requireProFeature(.bulkCustomization) else { return }
        isApplying = true
        applyProgress = 0
        var okCount = 0
        var failCount = 0
        let total = max(assignments.count, 1)

        for idx in assignments.indices {
            let item = assignments[idx]
            let iconID = (mode == .sameForAll) ? sharedIconID : item.assignedIconID
            guard item.validation.isWritable,
                  let icon = appState.iconCatalog.icon(withID: iconID) else {
                assignments[idx].appliedStatus = item.validation.error?.localizedDescription ?? "Skipped"
                failCount += 1
                applyProgress = Double(idx + 1) / Double(total)
                continue
            }
            let rendered = appState.imageService.renderLibraryIcon(icon, pixelDimension: 512)
            let ok = appState.applyIcon(
                image: rendered,
                to: item.url,
                title: icon.title,
                source: .bulk,
                referenceID: icon.id,
                silent: true
            )
            if ok {
                assignments[idx].appliedStatus = "Applied ✓"
                okCount += 1
            } else {
                assignments[idx].appliedStatus = "Failed"
                failCount += 1
            }
            applyProgress = Double(idx + 1) / Double(total)
        }

        isApplying = false
        isReviewSheetPresented = false
        appState.showBanner(
            failCount == 0 ? .success : .info,
            title: "Bulk customization complete: \(okCount) updated\(failCount > 0 ? ", \(failCount) skipped" : "")",
            detail: appState.autoBackupEnabled ? "All original folder icons backed up safely." : nil,
            canUndo: okCount > 0
        )
    }

    public var body: some View {
        HSplitView {
            // Left / Center: Bulk Folder Queue & Assignments
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text("Bulk Folder Customization")
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                if !appState.licenseManager.isPro {
                                    AmberProBadge(text: "PRO")
                                }
                            }
                            Text("Customize dozens of Mac folders at once with smart folder-name auto-mapping and pre-apply review.")
                                .font(.system(size: 12))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        }
                        Spacer()

                        Button {
                            let picked = appState.permissionManager.pickFolders(allowsMultiple: true, title: "Select Folders for Bulk Customization", prompt: "Add Folders")
                            addFolders(picked)
                        } label: {
                            Label("Select Folders…", systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(PrimaryIndigoButtonStyle())
                    }

                    HStack(spacing: 10) {
                        Picker("Mode", selection: $mode) {
                            ForEach(AssignmentMode.allCases) { m in Text(m.rawValue).tag(m) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 280)

                        if mode == .sameForAll {
                            Picker("Shared Icon", selection: $sharedIconID) {
                                ForEach(appState.iconCatalog.allIcons.prefix(80)) { ic in
                                    Text("\(ic.collection.rawValue) — \(ic.title)").tag(ic.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(width: 230)
                        } else {
                            Button {
                                runAutoSuggest()
                            } label: {
                                Label("Auto-Suggest by Name", systemImage: "wand.and.stars")
                            }
                            .buttonStyle(BlackPillButtonStyle(compact: true))
                            .disabled(assignments.isEmpty)
                        }

                        Spacer()

                        if !assignments.isEmpty {
                            Button("Clear Queue") { assignments.removeAll() }
                                .buttonStyle(SubtleOutlineButtonStyle(compact: true))

                            Button {
                                isReviewSheetPresented = true
                            } label: {
                                Label("Review & Apply (\(assignments.count))", systemImage: "checkmark.circle.fill")
                            }
                            .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                        }
                    }
                }
                .padding(18)

                Divider()

                if assignments.isEmpty {
                    VStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(StudioTheme.indigoWash(scheme))
                            .frame(width: 64, height: 64)
                            .overlay(
                                Image(systemName: "square.stack.3d.up.fill")
                                    .font(.system(size: 28))
                                    .foregroundStyle(StudioTheme.deepIndigo)
                            )
                        Text("Drag & Drop Multiple Folders Here")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Text("Examples: Projects → Developer, Photos → Camera, Documents → Document, Music → Music, Finance → Money, Downloads → Download.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 440)
                        Button {
                            let picked = appState.permissionManager.pickFolders(allowsMultiple: true, title: "Select Multiple Folders", prompt: "Add to Queue")
                            addFolders(picked)
                        } label: {
                            Label("Select Multiple Folders…", systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(PrimaryIndigoButtonStyle())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(24)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(isDropTargeted ? StudioTheme.indigoWash(scheme) : StudioTheme.card(scheme))
                            .padding(18)
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach($assignments) { $row in
                                let effectiveIconID = (mode == .sameForAll) ? sharedIconID : row.assignedIconID
                                let assignedIcon = appState.iconCatalog.icon(withID: effectiveIconID)
                                StudioCard(padding: 11, elevated: true) {
                                    HStack(spacing: 12) {
                                        // Current Icon -> Arrow -> Target Icon
                                        Image(nsImage: appState.folderIconService.currentIcon(for: row.url, size: CGSize(width: 48, height: 48)))
                                            .resizable().aspectRatio(contentMode: .fit)
                                            .frame(width: 34, height: 34)
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                        if let assignedIcon {
                                            AsyncLibraryIconView(item: assignedIcon, imageService: appState.imageService, size: 40)
                                        }

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text(row.url.lastPathComponent)
                                                    .font(.system(size: 13, weight: .bold))
                                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                                Text(row.validation.statusBadge)
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundStyle(row.validation.isWritable ? StudioTheme.liveGreen : StudioTheme.dangerRed)
                                                if let status = row.appliedStatus {
                                                    Text(status)
                                                        .font(.system(size: 10.5, weight: .bold))
                                                        .foregroundStyle(StudioTheme.deepIndigo)
                                                }
                                            }
                                            Text((row.url.path as NSString).abbreviatingWithTildeInPath)
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }

                                        Spacer()

                                        if mode == .individual {
                                            Picker("", selection: $row.assignedIconID) {
                                                ForEach(appState.iconCatalog.allIcons.prefix(120)) { ic in
                                                    Text("\(ic.collection.rawValue): \(ic.title)").tag(ic.id)
                                                }
                                            }
                                            .pickerStyle(.menu)
                                            .frame(width: 205)
                                        }

                                        Button {
                                            assignments.removeAll { $0.id == row.id }
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(18)
                    }
                }
            }
            .frame(minWidth: 520, maxWidth: .infinity)
            .background(StudioTheme.canvas(scheme))
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                handleFolderDrop(providers: providers)
            }

            // Right Panel: Auto-Mapping Rules & Saved Presets
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Name-to-Icon Rules")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("When a folder name contains a keyword below, Auto-Suggest assigns the mapped icon automatically.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))

                    // Add New Rule
                    VStack(spacing: 6) {
                        TextField("Keyword (e.g. clients, invoices)", text: $newRuleKeyword)
                            .textFieldStyle(.roundedBorder)
                        Picker("Icon", selection: $newRuleIconID) {
                            ForEach(appState.iconCatalog.allIcons.prefix(100)) { ic in
                                Text("\(ic.collection.rawValue): \(ic.title)").tag(ic.id)
                            }
                        }
                        .pickerStyle(.menu)
                        Button {
                            let kw = newRuleKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !kw.isEmpty else { return }
                            customRules.insert(BulkMappingRule(keyword: kw, iconID: newRuleIconID), at: 0)
                            newRuleKeyword = ""
                        } label: {
                            Label("Add Rule", systemImage: "plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                    }

                    VStack(spacing: 5) {
                        ForEach(customRules) { rule in
                            HStack {
                                Text("\"\(rule.keyword)\"")
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(StudioTheme.deepIndigo)
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 9))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                Text(appState.iconCatalog.icon(withID: rule.iconID)?.title ?? rule.iconID)
                                    .font(.system(size: 11.5))
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    customRules.removeAll { $0.id == rule.id }
                                } label: {
                                    Image(systemName: "minus.circle")
                                        .font(.system(size: 11))
                                        .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(StudioTheme.elevatedCard(scheme)))
                        }
                    }

                    Divider()

                    // Save & Load Bulk Presets
                    Text("Saved Bulk Presets (\(appState.bulkPresets.count))")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))

                    HStack(spacing: 6) {
                        TextField("Preset name…", text: $presetName)
                            .textFieldStyle(.roundedBorder)
                        Button("Save") {
                            let trimmed = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            appState.saveBulkPreset(name: trimmed, rules: customRules)
                            presetName = ""
                        }
                        .buttonStyle(BlackPillButtonStyle(compact: true))
                    }

                    ForEach(appState.bulkPresets, id: \.presetID) { preset in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(preset.name).font(.system(size: 12, weight: .semibold))
                                Text("\(preset.decodedRules().count) mapping rules")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                            }
                            Spacer()
                            Button("Load") {
                                customRules = preset.decodedRules()
                                runAutoSuggest()
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                            Button {
                                appState.deleteBulkPreset(preset)
                            } label: {
                                Image(systemName: "trash").font(.system(size: 11)).foregroundStyle(StudioTheme.dangerRed)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 9).fill(StudioTheme.elevatedCard(scheme)))
                    }
                }
                .padding(16)
            }
            .frame(minWidth: 270, idealWidth: 300, maxWidth: 340)
            .background(StudioTheme.sidebar(scheme))
        }
        .sheet(isPresented: $isReviewSheetPresented) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Review Bulk Customization (\(assignments.count) Folders)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text("Verify every folder assignment below. Original folder icons will be backed up automatically before applying.")
                    .font(.system(size: 12))
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))

                List(assignments) { item in
                    let iconID = (mode == .sameForAll) ? sharedIconID : item.assignedIconID
                    let icon = appState.iconCatalog.icon(withID: iconID)
                    HStack(spacing: 10) {
                        if let icon {
                            AsyncLibraryIconView(item: icon, imageService: appState.imageService, size: 32)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.url.lastPathComponent).font(.system(size: 13, weight: .semibold))
                            Text(item.url.path).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text(icon?.title ?? iconID).font(.system(size: 11.5, weight: .medium)).foregroundStyle(StudioTheme.deepIndigo)
                        Text(item.validation.statusBadge)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(item.validation.isWritable ? StudioTheme.liveGreen : StudioTheme.dangerRed)
                    }
                }
                .frame(height: 290)

                if isApplying {
                    ProgressView(value: applyProgress)
                        .tint(StudioTheme.deepIndigo)
                }

                HStack {
                    Spacer()
                    Button("Cancel") { isReviewSheetPresented = false }
                        .buttonStyle(SubtleOutlineButtonStyle())
                    Button("Apply to \(assignments.filter(\.validation.isWritable).count) Writable Folders") {
                        executeBulkApply()
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle())
                    .disabled(isApplying || assignments.filter(\.validation.isWritable).isEmpty)
                }
            }
            .padding(22)
            .frame(width: 600)
        }
    }

    private func handleFolderDrop(providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let url: URL?
                    if let data = item as? Data {
                        url = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let direct = item as? URL {
                        url = direct
                    } else {
                        url = nil
                    }
                    guard let folderURL = url else { return }
                    Task { @MainActor in
                        addFolders([folderURL])
                    }
                }
            }
        }
        return handled
    }
}
