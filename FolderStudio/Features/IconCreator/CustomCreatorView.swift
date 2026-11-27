import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct CustomCreatorView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var selectedLayerID: UUID? = nil
    @State private var showCheckerboard: Bool = true
    @State private var showLayersPane: Bool = true
    @State private var showInspectorPane: Bool = true
    @State private var undoHistory: [IconDocument] = []
    @State private var redoHistory: [IconDocument] = []
    @State private var svgSearchQuery: String = ""
    @State private var svgSelectedCollection: String = "lucide"
    @State private var dragStartOffset: CGSize? = nil

    private let availableFonts = [
        "SF Pro Rounded",
        "SF Mono",
        "Helvetica Neue",
        "Avenir Next",
        "Futura",
        "Georgia",
        "Baskerville",
        "Menlo"
    ]

    public init(appState: AppState) {
        self.appState = appState
    }

    private var activeLayerIndex: Int? {
        if let id = selectedLayerID,
           let idx = appState.activeCreatorDocument.layers.firstIndex(where: { $0.id == id }) {
            return idx
        }
        return appState.activeCreatorDocument.layers.indices.last
    }

    private func recordSnapshotBeforeMutation() {
        undoHistory.append(appState.activeCreatorDocument)
        if undoHistory.count > 40 { undoHistory.removeFirst() }
        redoHistory.removeAll()
    }

    private func performUndo() {
        guard let prev = undoHistory.popLast() else { return }
        redoHistory.append(appState.activeCreatorDocument)
        appState.activeCreatorDocument = prev
    }

    private func performRedo() {
        guard let next = redoHistory.popLast() else { return }
        undoHistory.append(appState.activeCreatorDocument)
        appState.activeCreatorDocument = next
    }

    private func addLayer(_ kind: IconLayerKind) {
        recordSnapshotBeforeMutation()
        var newLayer: IconLayer
        switch kind {
        case .background:
            newLayer = IconLayer(
                name: "Background",
                kind: .background,
                background: BackgroundConfig(fillKind: .linearGradient, primaryColor: .pureWhite, secondaryColor: CodableColor(hex: "#E8E6FF"))
            )
            appState.activeCreatorDocument.layers.insert(newLayer, at: 0)
            selectedLayerID = newLayer.id
            return
        case .folder:
            newLayer = .defaultFolder(style: .threeD, primary: .deepIndigo)
        case .svgIcon:
            newLayer = IconLayer(
                name: "SVG Icon",
                kind: .svgIcon,
                offsetY: 28,
                scale: 0.85,
                svgCollection: "lucide",
                svgAssetName: "rocket",
                svgTintColor: .pureWhite
            )
        case .emoji:
            newLayer = IconLayer(
                name: "Emoji",
                kind: .emoji,
                offsetY: 28,
                scale: 0.85,
                emojiCharacter: "🚀",
                emojiProvider: appState.preferredEmojiProvider
            )
        case .image:
            if let existing = appState.uploadedImages.first {
                newLayer = IconLayer(
                    name: existing.originalFilename,
                    kind: .image,
                    offsetY: 0,
                    dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 18, offsetX: 0, offsetY: 10, opacity: 0.24),
                    imageRelativePath: existing.relativePath,
                    imageOriginalFilename: existing.originalFilename,
                    maskShape: .fullFolder
                )
            } else {
                let urls = appState.permissionManager.pickImageFiles(allowsMultiple: false)
                let imported = appState.importUserImages(from: urls)
                guard let first = imported.first else { return }
                newLayer = IconLayer(
                    name: first.originalFilename,
                    kind: .image,
                    offsetY: 0,
                    dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 18, offsetX: 0, offsetY: 10, opacity: 0.24),
                    imageRelativePath: first.relativePath,
                    imageOriginalFilename: first.originalFilename,
                    maskShape: .fullFolder
                )
            }
        case .text:
            newLayer = IconLayer(
                name: "Text",
                kind: .text,
                offsetY: 32,
                text: "STUDIO",
                fontFamily: "SF Pro Rounded",
                fontSize: 72,
                fontWeight: .heavy,
                textColor: .pureWhite
            )
        case .shape:
            newLayer = IconLayer(
                name: "Illustration",
                kind: .shape,
                offsetY: 28,
                scale: 0.72,
                shapeKind: .star,
                shapeFillColor: .warmAmber
            )
        case .badge:
            newLayer = IconLayer(
                name: "Badge",
                kind: .badge,
                offsetX: 118,
                offsetY: 112,
                dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 10, offsetX: 0, offsetY: 4, opacity: 0.24),
                badgeText: "NEW",
                badgeBackgroundColor: .warmAmber,
                badgeTextColor: .richBlack
            )
        }
        appState.activeCreatorDocument.layers.append(newLayer)
        selectedLayerID = newLayer.id
    }

    @ViewBuilder
    private var addLayerMenu: some View {
        Menu {
            ForEach(IconLayerKind.allCases) { kind in
                Button {
                    addLayer(kind)
                } label: {
                    Label("Add \(kind.rawValue)", systemImage: kind.systemImage)
                }
            }
        } label: {
            Label("Add Layer", systemImage: "plus.square.on.square")
                .font(.system(size: 12, weight: .medium))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 8).fill(StudioTheme.card(scheme)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(StudioTheme.hairline(scheme), lineWidth: 1))
    }

    @ViewBuilder
    private var undoRedoButtons: some View {
        HStack(spacing: 4) {
            Button {
                performUndo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            .disabled(undoHistory.isEmpty)
            .keyboardShortcut("z", modifiers: [.command])
            .help("Undo (⌘Z)")

            Button {
                performRedo()
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            .disabled(redoHistory.isEmpty)
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .help("Redo (⇧⌘Z)")
        }
    }

    @ViewBuilder
    private var paneToggleButtons: some View {
        HStack(spacing: 4) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { showLayersPane.toggle() }
            } label: {
                Image(systemName: "sidebar.left")
                    .foregroundStyle(showLayersPane ? StudioTheme.deepIndigo : StudioTheme.inkTertiary(scheme))
            }
            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            .help(showLayersPane ? "Hide Layers Panel" : "Show Layers Panel")

            Button {
                withAnimation(.easeOut(duration: 0.15)) { showInspectorPane.toggle() }
            } label: {
                Image(systemName: "sidebar.right")
                    .foregroundStyle(showInspectorPane ? StudioTheme.deepIndigo : StudioTheme.inkTertiary(scheme))
            }
            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            .help(showInspectorPane ? "Hide Inspector Panel" : "Show Inspector Panel")
        }
    }

    private func exportCurrentPNG() {
        if let dest = appState.permissionManager.pickExportDestination(
            defaultName: "\(appState.activeCreatorDocument.name).png",
            contentType: .png
        ) {
            let img = appState.imageService.renderDocument(appState.activeCreatorDocument, pixelDimension: 512, useCache: false)
            if let png = FolderIconService.encodeHighResPNG(from: img, dimension: 512) {
                try? png.write(to: dest)
                appState.showBanner(.success, title: "Exported \(dest.lastPathComponent)")
            }
        }
    }

    private func saveCurrentProject() {
        var doc = appState.activeCreatorDocument
        doc.updatedAt = Date()
        if let saved = appState.saveDesign(doc, existingDesignID: appState.activeEditingDesignID) {
            appState.activeEditingDesignID = saved.designID
        }
    }

    private func applyCurrentToFolder() {
        let img = appState.imageService.renderDocument(appState.activeCreatorDocument, pixelDimension: 512, useCache: false)
        appState.pickAndApplyIcon(
            image: img,
            title: appState.activeCreatorDocument.name,
            source: .customCreator,
            referenceID: appState.activeCreatorDocument.id.uuidString
        )
    }

    private func resetToNewBlank() {
        recordSnapshotBeforeMutation()
        appState.activeCreatorDocument = IconDocument(
            name: "Untitled Folder",
            sourceKind: .customCreator,
            layers: [.defaultBackground(), .defaultFolder(style: .classic, primary: .deepIndigo)]
        )
        appState.activeEditingDesignID = nil
        selectedLayerID = appState.activeCreatorDocument.layers.last?.id
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Responsive Top Studio Toolbar — adapts seamlessly to wide or narrow windows without clipping!
            ViewThatFits(in: .horizontal) {
                // Wide Single-Row Layout
                HStack(spacing: 8) {
                    TextField("Design Name", text: $appState.activeCreatorDocument.name)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 130, idealWidth: 175, maxWidth: 210)

                    undoRedoButtons
                    addLayerMenu

                    Button(action: resetToNewBlank) {
                        Label("New", systemImage: "doc")
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))

                    Spacer(minLength: 8)

                    paneToggleButtons

                    Button(action: exportCurrentPNG) {
                        Label("Export PNG", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))

                    Button(action: saveCurrentProject) {
                        Label(appState.activeEditingDesignID == nil ? "Save" : "Update", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(BlackPillButtonStyle(compact: true))

                    Button(action: applyCurrentToFolder) {
                        Label("Apply to Folder…", systemImage: "folder.badge.gearshape")
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                }
                .fixedSize(horizontal: false, vertical: true)

                // Compact Two-Row Layout for Small Windows
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        TextField("Design Name", text: $appState.activeCreatorDocument.name)
                            .textFieldStyle(.roundedBorder)
                            .frame(minWidth: 110, maxWidth: .infinity)

                        undoRedoButtons
                        paneToggleButtons
                    }

                    HStack(spacing: 6) {
                        addLayerMenu

                        Button(action: resetToNewBlank) {
                            Image(systemName: "doc")
                        }
                        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        .help("New Blank")

                        Spacer(minLength: 4)

                        Button(action: exportCurrentPNG) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        .help("Export PNG")

                        Button(action: saveCurrentProject) {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(BlackPillButtonStyle(compact: true))

                        Button(action: applyCurrentToFolder) {
                            Label("Apply…", systemImage: "folder.badge.gearshape")
                        }
                        .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(StudioTheme.elevatedCard(scheme))

            Divider()

            // Responsive 3-Column Studio Workspace using deterministic widths (prevents macOS HSplitView pane crushing!)
            GeometryReader { outerGeo in
                let totalW = outerGeo.size.width
                let isCompact = totalW < 760
                let layersW: CGFloat = showLayersPane ? (isCompact ? 172 : 206) : 0
                let inspectorW: CGFloat = showInspectorPane ? (isCompact ? 248 : 292) : 0
                let centerW = max(210, totalW - layersW - inspectorW - (showLayersPane ? 1 : 0) - (showInspectorPane ? 1 : 0))
                let canvasDim = max(160, min(340, min(centerW - 36, outerGeo.size.height - 150)))

                HStack(spacing: 0) {
                    // LEFT: Layer Stack Manager
                    if showLayersPane {
                        VStack(spacing: 0) {
                            HStack {
                                Text("Layers (\(appState.activeCreatorDocument.layers.count))")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                    .lineLimit(1)
                                Spacer()
                                Text("Top → Back")
                                    .font(.system(size: 10))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)

                            Divider()

                            ScrollView {
                                VStack(spacing: 6) {
                                    // Display front-most layer at top of list with stable UUID identity (never index identity!)
                                    let layers = appState.activeCreatorDocument.layers
                                    ForEach(Array(layers.enumerated().reversed()), id: \.element.id) { idx, layer in
                                        let isSelected = activeLayerIndex == idx
                                        LayerListRow(
                                            layer: layer,
                                            isSelected: isSelected,
                                            canMoveUp: idx < layers.count - 1,
                                            canMoveDown: idx > 0,
                                            onSelect: { selectedLayerID = layer.id },
                                            onToggleVisibility: {
                                                guard let cur = appState.activeCreatorDocument.layers.firstIndex(where: { $0.id == layer.id }) else { return }
                                                recordSnapshotBeforeMutation()
                                                appState.activeCreatorDocument.layers[cur].isVisible.toggle()
                                            },
                                            onMoveUp: {
                                                guard let cur = appState.activeCreatorDocument.layers.firstIndex(where: { $0.id == layer.id }),
                                                      cur < appState.activeCreatorDocument.layers.count - 1 else { return }
                                                recordSnapshotBeforeMutation()
                                                appState.activeCreatorDocument.layers.swapAt(cur, cur + 1)
                                            },
                                            onMoveDown: {
                                                guard let cur = appState.activeCreatorDocument.layers.firstIndex(where: { $0.id == layer.id }),
                                                      cur > 0 else { return }
                                                recordSnapshotBeforeMutation()
                                                appState.activeCreatorDocument.layers.swapAt(cur, cur - 1)
                                            },
                                            onDuplicate: {
                                                guard let cur = appState.activeCreatorDocument.layers.firstIndex(where: { $0.id == layer.id }) else { return }
                                                recordSnapshotBeforeMutation()
                                                var copy = appState.activeCreatorDocument.layers[cur]
                                                copy.id = UUID()
                                                copy.name = "\(copy.name) Copy"
                                                copy.offsetX += 16
                                                copy.offsetY += 16
                                                appState.activeCreatorDocument.layers.insert(copy, at: cur + 1)
                                                selectedLayerID = copy.id
                                            },
                                            onDelete: {
                                                guard appState.activeCreatorDocument.layers.count > 1,
                                                      let cur = appState.activeCreatorDocument.layers.firstIndex(where: { $0.id == layer.id }) else { return }
                                                recordSnapshotBeforeMutation()
                                                appState.activeCreatorDocument.layers.remove(at: cur)
                                                selectedLayerID = appState.activeCreatorDocument.layers.last?.id
                                            }
                                        )
                                    }
                                }
                                .padding(8)
                            }
                        }
                        .frame(width: layersW)
                        .frame(maxHeight: .infinity)
                        .background(StudioTheme.sidebar(scheme))

                        Divider()
                    }

                    // CENTER: Fluid 512 x 512 Interactive Canvas
                    ScrollView {
                        VStack(spacing: 12) {
                            Spacer(minLength: 4)

                            VStack(spacing: 8) {
                                LiveDocumentPreviewView(
                                    document: appState.activeCreatorDocument,
                                    imageService: appState.imageService,
                                    pixelDimension: 512,
                                    showCheckerboard: showCheckerboard
                                )
                                .frame(width: canvasDim, height: canvasDim)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(StudioTheme.hairline(scheme), lineWidth: 1.2)
                                )
                                .shadow(color: Color.black.opacity(0.08), radius: 14, x: 0, y: 6)
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            guard let idx = activeLayerIndex,
                                                  !appState.activeCreatorDocument.layers[idx].isLocked,
                                                  appState.activeCreatorDocument.layers[idx].kind != .background else { return }
                                            let layer = appState.activeCreatorDocument.layers[idx]
                                            let panPhotoInsideFolder = (layer.kind == .image && (layer.maskShape == .fullFolder || layer.maskShape == .folderFitted))
                                            if dragStartOffset == nil {
                                                recordSnapshotBeforeMutation()
                                                dragStartOffset = CGSize(
                                                    width: panPhotoInsideFolder ? layer.imageCropOffsetX : layer.offsetX,
                                                    height: panPhotoInsideFolder ? layer.imageCropOffsetY : layer.offsetY
                                                )
                                            }
                                            let ratio = 512.0 / max(canvasDim, 1)
                                            let base = dragStartOffset ?? .zero
                                            let nextX = max(-220, min(220, base.width + value.translation.width * ratio))
                                            let nextY = max(-220, min(220, base.height + value.translation.height * ratio))
                                            if panPhotoInsideFolder {
                                                appState.activeCreatorDocument.layers[idx].imageCropOffsetX = nextX
                                                appState.activeCreatorDocument.layers[idx].imageCropOffsetY = nextY
                                            } else {
                                                appState.activeCreatorDocument.layers[idx].offsetX = nextX
                                                appState.activeCreatorDocument.layers[idx].offsetY = nextY
                                            }
                                        }
                                        .onEnded { _ in
                                            dragStartOffset = nil
                                        }
                                )

                                ViewThatFits(in: .horizontal) {
                                    HStack(spacing: 12) {
                                        Text("512 × 512 px · Drag canvas to position layer")
                                            .font(.system(size: 11))
                                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                            .lineLimit(1)
                                        Toggle("Transparency Grid", isOn: $showCheckerboard)
                                            .toggleStyle(.checkbox)
                                            .font(.system(size: 11))
                                    }
                                    VStack(spacing: 4) {
                                        Text("512 × 512 px · Drag to position")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                        Toggle("Transparency Grid", isOn: $showCheckerboard)
                                            .toggleStyle(.checkbox)
                                            .font(.system(size: 10.5))
                                    }
                                }
                            }

                            // Finder Multi-Scale Preview Strip (56 / 38 / 22)
                            StudioCard(padding: 10, elevated: true) {
                                HStack(spacing: 12) {
                                    if centerW > 300 {
                                        Text("Finder Scale")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                            .lineLimit(1)
                                    }
                                    ForEach([52, 36, 22], id: \.self) { pt in
                                        VStack(spacing: 3) {
                                            LiveDocumentPreviewView(
                                                document: appState.activeCreatorDocument,
                                                imageService: appState.imageService,
                                                pixelDimension: 128,
                                                showCheckerboard: false
                                            )
                                            .frame(width: CGFloat(pt), height: CGFloat(pt))
                                            Text("\(pt)pt")
                                                .font(.system(size: 9.5, design: .monospaced))
                                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                        }
                                    }
                                }
                            }

                            Spacer(minLength: 4)
                        }
                        .padding(12)
                        .frame(minWidth: centerW, minHeight: outerGeo.size.height)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(StudioTheme.canvas(scheme))

                    // RIGHT: Layer Property Inspector
                    if showInspectorPane {
                        Divider()

                        ScrollView {
                            if let idx = activeLayerIndex {
                                layerInspector(index: idx)
                                    .padding(14)
                                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                            } else {
                                Text("Select a layer to customize.")
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                    .padding(20)
                            }
                        }
                        .frame(width: inspectorW)
                        .frame(maxHeight: .infinity)
                        .background(StudioTheme.sidebar(scheme))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func layerInspector(index idx: Int) -> some View {
        let layerBinding = $appState.activeCreatorDocument.layers[idx]
        let layer = appState.activeCreatorDocument.layers[idx]

        VStack(alignment: .leading, spacing: 14) {
            // Layer Header
            HStack {
                Image(systemName: layer.kind.systemImage)
                    .foregroundStyle(StudioTheme.deepIndigo)
                TextField("Layer Name", text: layerBinding.name)
                    .textFieldStyle(.roundedBorder)
                Button {
                    layerBinding.isLocked.wrappedValue.toggle()
                } label: {
                    Image(systemName: layer.isLocked ? "lock.fill" : "lock.open")
                        .foregroundStyle(layer.isLocked ? StudioTheme.warmAmber : StudioTheme.inkTertiary(scheme))
                }
                .buttonStyle(.plain)
                .help("Lock / Unlock Layer")
            }

            Divider()

            // Kind-Specific Controls
            switch layer.kind {
            case .background:
                backgroundControls(layerBinding)
            case .folder:
                folderControls(layerBinding)
            case .svgIcon:
                svgControls(layerBinding)
            case .emoji:
                emojiControls(layerBinding)
            case .image:
                imageControls(layerBinding)
            case .text:
                textControls(layerBinding)
            case .shape:
                shapeControls(layerBinding)
            case .badge:
                badgeControls(layerBinding)
            }

            Divider()

            // Transform Controls
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Transform & Opacity")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    Spacer()
                    Button("Center") {
                        recordSnapshotBeforeMutation()
                        appState.activeCreatorDocument.layers[idx].offsetX = 0
                        appState.activeCreatorDocument.layers[idx].offsetY = 0
                        appState.activeCreatorDocument.layers[idx].scale = 1.0
                        appState.activeCreatorDocument.layers[idx].rotation = 0
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(StudioTheme.deepIndigo)
                    .buttonStyle(.plain)
                }

                LabeledSliderRow(title: "Offset X", value: layerBinding.offsetX, range: -200...200, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
                LabeledSliderRow(title: "Offset Y", value: layerBinding.offsetY, range: -200...200, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
                LabeledSliderRow(title: "Scale", value: layerBinding.scale, range: 0.2...2.2, format: "%.2fx", onBeginEdit: recordSnapshotBeforeMutation)
                LabeledSliderRow(title: "Rotation", value: layerBinding.rotation, range: -180...180, unit: "°", onBeginEdit: recordSnapshotBeforeMutation)
                LabeledSliderRow(title: "Opacity", value: layerBinding.opacity, range: 0.05...1.0, format: "%.2f", onBeginEdit: recordSnapshotBeforeMutation)
                LabeledSliderRow(title: "Blur", value: layerBinding.blurRadius, range: 0...18, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
            }

            Divider()

            // Visual Effects (Drop Shadow, Inner Shadow, Border, Glow)
            VStack(alignment: .leading, spacing: 10) {
                Text("Effects")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))

                Toggle("Drop Shadow", isOn: Binding(
                    get: { layer.dropShadow.enabled },
                    set: { recordSnapshotBeforeMutation(); layerBinding.dropShadow.enabled.wrappedValue = $0 }
                ))
                    .font(.system(size: 12, weight: .medium))
                if layer.dropShadow.enabled {
                    LabeledSliderRow(title: "Shadow Radius", value: layerBinding.dropShadow.radius, range: 2...34, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
                    LabeledSliderRow(title: "Shadow Y", value: layerBinding.dropShadow.offsetY, range: -20...28, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
                    LabeledSliderRow(title: "Shadow Opacity", value: layerBinding.dropShadow.opacity, range: 0.05...0.85, format: "%.2f", onBeginEdit: recordSnapshotBeforeMutation)
                }

                Toggle("Inner Shadow", isOn: Binding(
                    get: { layer.innerShadow.enabled },
                    set: { recordSnapshotBeforeMutation(); layerBinding.innerShadow.enabled.wrappedValue = $0 }
                ))
                    .font(.system(size: 12, weight: .medium))
                if layer.innerShadow.enabled {
                    LabeledSliderRow(title: "Inner Depth", value: layerBinding.innerShadow.radius, range: 2...24, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
                }

                Toggle("Border", isOn: Binding(
                    get: { layer.border.enabled },
                    set: { recordSnapshotBeforeMutation(); layerBinding.border.enabled.wrappedValue = $0 }
                ))
                    .font(.system(size: 12, weight: .medium))
                if layer.border.enabled {
                    HStack {
                        Slider(value: layerBinding.border.width, in: 1...20) { editing in
                            if editing { recordSnapshotBeforeMutation() }
                        }.tint(StudioTheme.deepIndigo)
                        ColorPicker("", selection: Binding(
                            get: { layer.border.color.swiftUIColor },
                            set: { recordSnapshotBeforeMutation(); layerBinding.border.color.wrappedValue = CodableColor(swiftUIColor: $0) }
                        ), supportsOpacity: false).labelsHidden()
                    }
                }

                Toggle("Outer Glow", isOn: Binding(
                    get: { layer.glow.enabled },
                    set: { recordSnapshotBeforeMutation(); layerBinding.glow.enabled.wrappedValue = $0 }
                ))
                    .font(.system(size: 12, weight: .medium))
                if layer.glow.enabled {
                    HStack {
                        Slider(value: layerBinding.glow.radius, in: 4...36) { editing in
                            if editing { recordSnapshotBeforeMutation() }
                        }.tint(StudioTheme.warmAmber)
                        ColorPicker("", selection: Binding(
                            get: { layer.glow.color.swiftUIColor },
                            set: { recordSnapshotBeforeMutation(); layerBinding.glow.color.wrappedValue = CodableColor(swiftUIColor: $0) }
                        ), supportsOpacity: false).labelsHidden()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func backgroundControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Background Fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            Picker("Fill", selection: b.background.fillKind) {
                ForEach(BackgroundFillKind.allCases) { fk in
                    Text(fk.rawValue).tag(fk)
                }
            }
            .pickerStyle(.menu)

            if b.background.fillKind.wrappedValue != .transparent {
                HStack {
                    Text("Primary Color").font(.system(size: 12))
                    Spacer()
                    ColorPicker("", selection: Binding(
                        get: { b.background.primaryColor.wrappedValue.swiftUIColor },
                        set: { b.background.primaryColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                    ), supportsOpacity: false).labelsHidden()
                }
                if b.background.fillKind.wrappedValue != .solid {
                    HStack {
                        Text("Secondary Color").font(.system(size: 12))
                        Spacer()
                        ColorPicker("", selection: Binding(
                            get: { b.background.secondaryColor.wrappedValue.swiftUIColor },
                            set: { b.background.secondaryColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                        ), supportsOpacity: false).labelsHidden()
                    }
                }
                if b.background.fillKind.wrappedValue == .linearGradient {
                    LabeledSliderRow(title: "Gradient Angle", value: b.background.gradientAngle, range: 0...360, unit: "°")
                }
                if b.background.fillKind.wrappedValue == .pattern {
                    Picker("Pattern", selection: b.background.patternKind) {
                        ForEach(PatternKind.allCases) { p in Text(p.rawValue).tag(p) }
                    }
                    .pickerStyle(.menu)
                }
                LabeledSliderRow(title: "Corner Radius", value: b.background.cornerRadius, range: 0...220, unit: "px")
            }
        }
    }

    @ViewBuilder
    private func folderControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Folder Style")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            Picker("Chassis", selection: b.folderStyle) {
                ForEach(FolderChassisStyle.allCases) { st in
                    Text(st.rawValue).tag(st)
                }
            }
            .pickerStyle(.menu)

            HStack {
                Text("Primary").font(.system(size: 12))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.folderPrimaryColor.wrappedValue.swiftUIColor },
                    set: {
                        let c = CodableColor(swiftUIColor: $0)
                        b.folderPrimaryColor.wrappedValue = c
                        b.folderSecondaryColor.wrappedValue = c.darkened(by: 0.18)
                        b.folderTabColor.wrappedValue = c.lightened(by: 0.08)
                    }
                ), supportsOpacity: false).labelsHidden()
            }
            ColorSwatchRow(selectedColor: Binding(
                get: { b.folderPrimaryColor.wrappedValue },
                set: {
                    b.folderPrimaryColor.wrappedValue = $0
                    b.folderSecondaryColor.wrappedValue = $0.darkened(by: 0.18)
                    b.folderTabColor.wrappedValue = $0.lightened(by: 0.08)
                }
            ))
            HStack {
                Text("Secondary / Shade").font(.system(size: 11.5))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.folderSecondaryColor.wrappedValue.swiftUIColor },
                    set: { b.folderSecondaryColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: false).labelsHidden()
            }
            HStack {
                Text("Tab Color").font(.system(size: 11.5))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.folderTabColor.wrappedValue.swiftUIColor },
                    set: { b.folderTabColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: false).labelsHidden()
            }
        }
    }

    @ViewBuilder
    private func svgControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Open-Source SVG Emblem")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))

            Picker("Pack", selection: $svgSelectedCollection) {
                Text("Lucide").tag("lucide")
                Text("Tabler").tag("tabler")
                Text("Phosphor").tag("phosphor")
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            TextField("Filter icons…", text: $svgSearchQuery)
                .textFieldStyle(.roundedBorder)

            let assets = appState.svgService.availableBundledAssets(collection: svgSelectedCollection)
                .filter { svgSearchQuery.isEmpty || $0.localizedCaseInsensitiveContains(svgSearchQuery) }

            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                    ForEach(assets, id: \.self) { assetName in
                        let selected = b.svgCollection.wrappedValue == svgSelectedCollection && b.svgAssetName.wrappedValue == assetName
                        let previewTint: CodableColor = selected ? .deepIndigo : (scheme == .dark ? .pureWhite : .richBlack)
                        Button {
                            recordSnapshotBeforeMutation()
                            b.svgCollection.wrappedValue = svgSelectedCollection
                            b.svgAssetName.wrappedValue = assetName
                            b.svgCustomRelativePath.wrappedValue = nil
                        } label: {
                            if let img = appState.svgService.renderBundledIcon(
                                collection: svgSelectedCollection,
                                name: assetName,
                                size: CGSize(width: 28, height: 28),
                                tintColor: previewTint
                            ) {
                                Image(nsImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 20, height: 20)
                                    .padding(7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7)
                                            .fill(selected ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7)
                                            .stroke(selected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: selected ? 1.5 : 1)
                                    )
                            }
                        }
                        .buttonStyle(.plain)
                        .help(assetName)
                    }
                }
            }
            .frame(height: 140)

            HStack {
                Text("Icon Tint").font(.system(size: 12))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.svgTintColor.wrappedValue.swiftUIColor },
                    set: { b.svgTintColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: true).labelsHidden()
            }
            ColorSwatchRow(selectedColor: b.svgTintColor)
        }
    }

    @ViewBuilder
    private func emojiControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Emoji Layer")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            TextField("Emoji", text: b.emojiCharacter)
                .textFieldStyle(.roundedBorder)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(["🚀", "💻", "🔥", "⭐", "❤️", "🎨", "📷", "🎵", "💰", "🎓", "📁", "⚡", "🌈", "🎮"], id: \.self) { em in
                    Button(em) { b.emojiCharacter.wrappedValue = em }
                        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                }
            }
            Picker("Provider", selection: b.emojiProvider) {
                ForEach(EmojiProviderID.allCases) { p in Text(p.displayName).tag(p) }
            }
            .pickerStyle(.menu)
            Picker("Backdrop", selection: b.emojiBackgroundShape) {
                ForEach(EmojiBackgroundShape.allCases) { sh in Text(sh.rawValue).tag(sh) }
            }
            .pickerStyle(.menu)
            if b.emojiBackgroundShape.wrappedValue != .none {
                HStack {
                    Text("Backdrop Color").font(.system(size: 12))
                    Spacer()
                    ColorPicker("", selection: Binding(
                        get: { b.emojiBackgroundColor.wrappedValue.swiftUIColor },
                        set: { b.emojiBackgroundColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                    ), supportsOpacity: true).labelsHidden()
                }
            }
        }
    }

    @ViewBuilder
    private func imageControls(_ b: Binding<IconLayer>) -> some View {
        let isFolderCover = (b.maskShape.wrappedValue == .fullFolder || b.maskShape.wrappedValue == .folderFitted)

        VStack(alignment: .leading, spacing: 8) {
            Text("Image Layer")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            Button {
                let urls = appState.permissionManager.pickImageFiles(allowsMultiple: false)
                let imported = appState.importUserImages(from: urls)
                if let first = imported.first {
                    recordSnapshotBeforeMutation()
                    b.imageRelativePath.wrappedValue = first.relativePath
                    b.imageOriginalFilename.wrappedValue = first.originalFilename
                    b.name.wrappedValue = first.originalFilename
                }
            } label: {
                Label("Choose Image…", systemImage: "photo")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SubtleOutlineButtonStyle(compact: true))

            Text("Folder Coverage")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)],
                spacing: 5
            ) {
                ForEach(ImageMaskShape.allCases) { mode in
                    let selected = b.maskShape.wrappedValue == mode
                    Button {
                        recordSnapshotBeforeMutation()
                        b.maskShape.wrappedValue = mode
                        if mode == .fullFolder || mode == .folderFitted {
                            b.offsetX.wrappedValue = 0
                            b.offsetY.wrappedValue = 0
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(mode.shortLabel)
                                .font(.system(size: 11, weight: selected ? .semibold : .medium))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .foregroundStyle(selected ? StudioTheme.deepIndigo : StudioTheme.inkPrimary(scheme))
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(selected ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(selected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: selected ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .help(mode.coverageDescription)
                }
            }

            if b.maskShape.wrappedValue == .roundedSquare {
                LabeledSliderRow(title: "Corner Radius", value: b.maskCornerRadius, range: 0...96, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
            }

            Toggle("Remove Background", isOn: Binding(
                get: { b.removeBackground.wrappedValue },
                set: { recordSnapshotBeforeMutation(); b.removeBackground.wrappedValue = $0 }
            ))
            .font(.system(size: 12))

            if isFolderCover {
                Picker("Folder Finish", selection: Binding(
                    get: { b.imageFinishStyle.wrappedValue == .none ? .threeD : b.imageFinishStyle.wrappedValue },
                    set: { recordSnapshotBeforeMutation(); b.imageFinishStyle.wrappedValue = $0 }
                )) {
                    ForEach(FolderChassisStyle.allCases.filter { $0 != .none }) { st in
                        Text(st.shortLabel).tag(st)
                    }
                }
                .pickerStyle(.menu)

                LabeledSliderRow(
                    title: "Folder Depth",
                    value: Binding(
                        get: { b.imageFolderDepthIntensity.wrappedValue * 100 },
                        set: { b.imageFolderDepthIntensity.wrappedValue = $0 / 100 }
                    ),
                    range: 0...100,
                    unit: "%",
                    onBeginEdit: recordSnapshotBeforeMutation
                )

                if b.maskShape.wrappedValue == .fullFolder {
                    Toggle("Show Folder Tab Crease", isOn: Binding(
                        get: { b.imageShowTabCrease.wrappedValue },
                        set: { recordSnapshotBeforeMutation(); b.imageShowTabCrease.wrappedValue = $0 }
                    ))
                    .font(.system(size: 12))
                }

                LabeledSliderRow(
                    title: "Color Tint",
                    value: Binding(
                        get: { b.imageColorTintOpacity.wrappedValue * 100 },
                        set: { b.imageColorTintOpacity.wrappedValue = $0 / 100 }
                    ),
                    range: 0...80,
                    unit: "%",
                    onBeginEdit: recordSnapshotBeforeMutation
                )

                HStack {
                    Text("Tint & Base Color").font(.system(size: 12))
                    Spacer()
                    ColorPicker("", selection: Binding(
                        get: { b.imageColorTint.wrappedValue.swiftUIColor },
                        set: { recordSnapshotBeforeMutation(); b.imageColorTint.wrappedValue = CodableColor(swiftUIColor: $0) }
                    ), supportsOpacity: false).labelsHidden()
                }
            }

            LabeledSliderRow(title: "Photo Zoom", value: b.imageCropZoom, range: 0.5...3.0, format: "%.2fx", onBeginEdit: recordSnapshotBeforeMutation)
            LabeledSliderRow(title: "Photo Pan X", value: b.imageCropOffsetX, range: -220...220, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
            LabeledSliderRow(title: "Photo Pan Y", value: b.imageCropOffsetY, range: -220...220, unit: "px", onBeginEdit: recordSnapshotBeforeMutation)
            LabeledSliderRow(title: "Brightness", value: b.brightness, range: -0.4...0.4, format: "%+.2f", onBeginEdit: recordSnapshotBeforeMutation)
            LabeledSliderRow(title: "Contrast", value: b.contrast, range: 0.5...1.8, format: "%.2f", onBeginEdit: recordSnapshotBeforeMutation)
            LabeledSliderRow(title: "Saturation", value: b.saturation, range: 0.0...2.0, format: "%.2f", onBeginEdit: recordSnapshotBeforeMutation)
        }
    }

    @ViewBuilder
    private func textControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Text / Initials / Numbers")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            TextField("Text", text: b.text)
                .textFieldStyle(.roundedBorder)
            Picker("Font", selection: b.fontFamily) {
                ForEach(availableFonts, id: \.self) { f in Text(f).tag(f) }
            }
            .pickerStyle(.menu)
            LabeledSliderRow(title: "Font Size", value: b.fontSize, range: 20...180, unit: "pt")
            Picker("Weight", selection: b.fontWeight) {
                ForEach(TextWeightOption.allCases) { w in Text(w.rawValue).tag(w) }
            }
            .pickerStyle(.menu)
            VStack(alignment: .leading, spacing: 4) {
                Text("Alignment")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                Picker("", selection: b.textAlignment) {
                    ForEach(TextAlignOption.allCases) { a in Text(a.rawValue).tag(a) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            HStack {
                Text("Text Color").font(.system(size: 12))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.textColor.wrappedValue.swiftUIColor },
                    set: { b.textColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: false).labelsHidden()
            }
            ColorSwatchRow(selectedColor: b.textColor)
        }
    }

    @ViewBuilder
    private func shapeControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Geometric Illustration")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            Picker("Shape", selection: b.shapeKind) {
                ForEach(VectorShapeKind.allCases) { sh in Text(sh.rawValue).tag(sh) }
            }
            .pickerStyle(.menu)
            HStack {
                Text("Fill Color").font(.system(size: 12))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.shapeFillColor.wrappedValue.swiftUIColor },
                    set: { b.shapeFillColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: true).labelsHidden()
            }
            ColorSwatchRow(selectedColor: b.shapeFillColor)
        }
    }

    @ViewBuilder
    private func badgeControls(_ b: Binding<IconLayer>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Badge Tag")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            TextField("Badge Text (e.g. NEW, 2026, V2)", text: b.badgeText)
                .textFieldStyle(.roundedBorder)
            HStack {
                Text("Badge Fill").font(.system(size: 12))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.badgeBackgroundColor.wrappedValue.swiftUIColor },
                    set: { b.badgeBackgroundColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: false).labelsHidden()
            }
            HStack {
                Text("Badge Text").font(.system(size: 12))
                Spacer()
                ColorPicker("", selection: Binding(
                    get: { b.badgeTextColor.wrappedValue.swiftUIColor },
                    set: { b.badgeTextColor.wrappedValue = CodableColor(swiftUIColor: $0) }
                ), supportsOpacity: false).labelsHidden()
            }
        }
    }
}

private struct LayerListRow: View {
    @Environment(\.colorScheme) private var scheme
    let layer: IconLayer
    let isSelected: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onSelect: () -> Void
    let onToggleVisibility: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Button(action: onToggleVisibility) {
                    Image(systemName: layer.isVisible ? "eye" : "eye.slash")
                        .font(.system(size: 11))
                        .foregroundStyle(layer.isVisible ? StudioTheme.inkSecondary(scheme) : StudioTheme.inkTertiary(scheme))
                }
                .buttonStyle(.plain)

                Button(action: onSelect) {
                    HStack(spacing: 6) {
                        Image(systemName: layer.kind.systemImage)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isSelected ? StudioTheme.deepIndigo : StudioTheme.inkSecondary(scheme))
                        Text(layer.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                Text(layer.kind.rawValue)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 5) {
                    Button(action: onMoveUp) { Image(systemName: "chevron.up").font(.system(size: 9.5, weight: .semibold)) }
                        .buttonStyle(.plain).disabled(!canMoveUp).help("Move Layer Forward")
                    Button(action: onMoveDown) { Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .semibold)) }
                        .buttonStyle(.plain).disabled(!canMoveDown).help("Move Layer Backward")
                    Button(action: onDuplicate) { Image(systemName: "plus.square.on.square").font(.system(size: 10)) }
                        .buttonStyle(.plain).help("Duplicate Layer")
                    Button(action: onDelete) { Image(systemName: "trash").font(.system(size: 10)).foregroundStyle(StudioTheme.dangerRed) }
                        .buttonStyle(.plain).help("Remove Layer")
                }
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isSelected ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(isSelected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: isSelected ? 1.5 : 1)
        )
    }
}
