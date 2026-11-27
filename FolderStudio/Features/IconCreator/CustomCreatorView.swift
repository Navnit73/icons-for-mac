import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct CustomCreatorView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var selectedLayerID: UUID? = nil
    @State private var showCheckerboard: Bool = true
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
                    offsetY: 14,
                    imageRelativePath: existing.relativePath,
                    imageOriginalFilename: existing.originalFilename,
                    maskShape: .roundedSquare
                )
            } else {
                let urls = appState.permissionManager.pickImageFiles(allowsMultiple: false)
                let imported = appState.importUserImages(from: urls)
                guard let first = imported.first else { return }
                newLayer = IconLayer(
                    name: first.originalFilename,
                    kind: .image,
                    offsetY: 14,
                    imageRelativePath: first.relativePath,
                    imageOriginalFilename: first.originalFilename,
                    maskShape: .roundedSquare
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

    public var body: some View {
        VStack(spacing: 0) {
            // Top Studio Toolbar
            HStack(spacing: 10) {
                TextField("Design Name", text: $appState.activeCreatorDocument.name)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 210)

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
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(StudioTheme.card(scheme)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(StudioTheme.hairline(scheme), lineWidth: 1))

                Button {
                    recordSnapshotBeforeMutation()
                    appState.activeCreatorDocument = IconDocument(
                        name: "Untitled Folder",
                        sourceKind: .customCreator,
                        layers: [.defaultBackground(), .defaultFolder(style: .classic, primary: .deepIndigo)]
                    )
                    appState.activeEditingDesignID = nil
                    selectedLayerID = appState.activeCreatorDocument.layers.last?.id
                } label: {
                    Label("New Blank", systemImage: "doc")
                }
                .buttonStyle(SubtleOutlineButtonStyle(compact: true))

                Spacer()

                Button {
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
                } label: {
                    Label("Export PNG", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SubtleOutlineButtonStyle(compact: true))

                Button {
                    var doc = appState.activeCreatorDocument
                    doc.updatedAt = Date()
                    if let saved = appState.saveDesign(doc, existingDesignID: appState.activeEditingDesignID) {
                        appState.activeEditingDesignID = saved.designID
                    }
                } label: {
                    Label(appState.activeEditingDesignID == nil ? "Save Project" : "Update Project", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(BlackPillButtonStyle(compact: true))

                Button {
                    let img = appState.imageService.renderDocument(appState.activeCreatorDocument, pixelDimension: 512, useCache: false)
                    appState.pickAndApplyIcon(
                        image: img,
                        title: appState.activeCreatorDocument.name,
                        source: .customCreator,
                        referenceID: appState.activeCreatorDocument.id.uuidString
                    )
                } label: {
                    Label("Apply to Folder…", systemImage: "folder.badge.gearshape")
                }
                .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(StudioTheme.elevatedCard(scheme))

            Divider()

            // 3-Column Studio Workspace: Layers | 512px Canvas | Inspector
            HSplitView {
                // LEFT: Layer Stack Manager
                VStack(spacing: 0) {
                    HStack {
                        Text("Layers (\(appState.activeCreatorDocument.layers.count))")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Spacer()
                        Text("Top → Back")
                            .font(.system(size: 10.5))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                    Divider()

                    ScrollView {
                        VStack(spacing: 6) {
                            // Display front-most layer at top of list
                            let layers = appState.activeCreatorDocument.layers
                            ForEach(layers.indices.reversed(), id: \.self) { idx in
                                let layer = layers[idx]
                                let isSelected = activeLayerIndex == idx
                                LayerListRow(
                                    layer: layer,
                                    isSelected: isSelected,
                                    canMoveUp: idx < layers.count - 1,
                                    canMoveDown: idx > 0,
                                    onSelect: { selectedLayerID = layer.id },
                                    onToggleVisibility: {
                                        recordSnapshotBeforeMutation()
                                        appState.activeCreatorDocument.layers[idx].isVisible.toggle()
                                    },
                                    onMoveUp: {
                                        guard idx < layers.count - 1 else { return }
                                        recordSnapshotBeforeMutation()
                                        appState.activeCreatorDocument.layers.swapAt(idx, idx + 1)
                                    },
                                    onMoveDown: {
                                        guard idx > 0 else { return }
                                        recordSnapshotBeforeMutation()
                                        appState.activeCreatorDocument.layers.swapAt(idx, idx - 1)
                                    },
                                    onDuplicate: {
                                        recordSnapshotBeforeMutation()
                                        var copy = layer
                                        copy.id = UUID()
                                        copy.name = "\(layer.name) Copy"
                                        copy.offsetX += 16
                                        copy.offsetY += 16
                                        appState.activeCreatorDocument.layers.insert(copy, at: idx + 1)
                                        selectedLayerID = copy.id
                                    },
                                    onDelete: {
                                        guard layers.count > 1 else { return }
                                        recordSnapshotBeforeMutation()
                                        appState.activeCreatorDocument.layers.remove(at: idx)
                                        selectedLayerID = appState.activeCreatorDocument.layers.last?.id
                                    }
                                )
                            }
                        }
                        .padding(10)
                    }
                }
                .frame(minWidth: 205, idealWidth: 225, maxWidth: 260)
                .background(StudioTheme.sidebar(scheme))

                // CENTER: 512 x 512 Interactive Canvas
                VStack(spacing: 16) {
                    Spacer(minLength: 8)

                    VStack(spacing: 10) {
                        ZStack {
                            LiveDocumentPreviewView(
                                document: appState.activeCreatorDocument,
                                imageService: appState.imageService,
                                pixelDimension: 512,
                                showCheckerboard: showCheckerboard
                            )
                            .frame(width: 360, height: 360)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(StudioTheme.hairline(scheme), lineWidth: 1.2)
                            )
                            .shadow(color: Color.black.opacity(0.08), radius: 18, x: 0, y: 8)
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        guard let idx = activeLayerIndex,
                                              !appState.activeCreatorDocument.layers[idx].isLocked,
                                              appState.activeCreatorDocument.layers[idx].kind != .background else { return }
                                        if dragStartOffset == nil {
                                            recordSnapshotBeforeMutation()
                                            dragStartOffset = CGSize(
                                                width: appState.activeCreatorDocument.layers[idx].offsetX,
                                                height: appState.activeCreatorDocument.layers[idx].offsetY
                                            )
                                        }
                                        let ratio = 512.0 / 360.0
                                        let base = dragStartOffset ?? .zero
                                        appState.activeCreatorDocument.layers[idx].offsetX = max(-220, min(220, base.width + value.translation.width * ratio))
                                        appState.activeCreatorDocument.layers[idx].offsetY = max(-220, min(220, base.height + value.translation.height * ratio))
                                    }
                                    .onEnded { _ in
                                        dragStartOffset = nil
                                    }
                            )
                        }

                        HStack(spacing: 14) {
                            Text("512 × 512 px · Square · Drag canvas to position selected layer")
                                .font(.system(size: 11))
                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                            Toggle("Transparency Grid", isOn: $showCheckerboard)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 11))
                        }
                    }

                    // Finder Multi-Scale Preview Strip (128 / 64 / 32)
                    StudioCard(padding: 12, elevated: true) {
                        HStack(spacing: 22) {
                            Text("Live Finder Scale")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            ForEach([64, 42, 24], id: \.self) { pt in
                                VStack(spacing: 4) {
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

                    Spacer(minLength: 8)
                }
                .padding(16)
                .frame(minWidth: 400, maxWidth: .infinity)
                .background(StudioTheme.canvas(scheme))

                // RIGHT: Layer Property Inspector
                ScrollView {
                    if let idx = activeLayerIndex {
                        layerInspector(index: idx)
                            .padding(16)
                    } else {
                        Text("Select a layer to customize.")
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            .padding(20)
                    }
                }
                .frame(minWidth: 295, idealWidth: 325, maxWidth: 365)
                .background(StudioTheme.sidebar(scheme))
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

                LabeledSliderRow(title: "Offset X", value: layerBinding.offsetX, range: -200...200, unit: "px")
                LabeledSliderRow(title: "Offset Y", value: layerBinding.offsetY, range: -200...200, unit: "px")
                LabeledSliderRow(title: "Scale", value: layerBinding.scale, range: 0.2...2.2, format: "%.2fx")
                LabeledSliderRow(title: "Rotation", value: layerBinding.rotation, range: -180...180, unit: "°")
                LabeledSliderRow(title: "Opacity", value: layerBinding.opacity, range: 0.05...1.0, format: "%.2f")
                LabeledSliderRow(title: "Blur", value: layerBinding.blurRadius, range: 0...18, unit: "px")
            }

            Divider()

            // Visual Effects (Drop Shadow, Inner Shadow, Border, Glow)
            VStack(alignment: .leading, spacing: 10) {
                Text("Effects")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(StudioTheme.inkSecondary(scheme))

                Toggle("Drop Shadow", isOn: layerBinding.dropShadow.enabled)
                    .font(.system(size: 12, weight: .medium))
                if layer.dropShadow.enabled {
                    LabeledSliderRow(title: "Shadow Radius", value: layerBinding.dropShadow.radius, range: 2...34, unit: "px")
                    LabeledSliderRow(title: "Shadow Y", value: layerBinding.dropShadow.offsetY, range: -20...28, unit: "px")
                    LabeledSliderRow(title: "Shadow Opacity", value: layerBinding.dropShadow.opacity, range: 0.05...0.85, format: "%.2f")
                }

                Toggle("Inner Shadow", isOn: layerBinding.innerShadow.enabled)
                    .font(.system(size: 12, weight: .medium))
                if layer.innerShadow.enabled {
                    LabeledSliderRow(title: "Inner Depth", value: layerBinding.innerShadow.radius, range: 2...24, unit: "px")
                }

                Toggle("Border", isOn: layerBinding.border.enabled)
                    .font(.system(size: 12, weight: .medium))
                if layer.border.enabled {
                    HStack {
                        Slider(value: layerBinding.border.width, in: 1...20).tint(StudioTheme.deepIndigo)
                        ColorPicker("", selection: Binding(
                            get: { layer.border.color.swiftUIColor },
                            set: { layerBinding.border.color.wrappedValue = CodableColor(swiftUIColor: $0) }
                        ), supportsOpacity: false).labelsHidden()
                    }
                }

                Toggle("Outer Glow", isOn: layerBinding.glow.enabled)
                    .font(.system(size: 12, weight: .medium))
                if layer.glow.enabled {
                    HStack {
                        Slider(value: layerBinding.glow.radius, in: 4...36).tint(StudioTheme.warmAmber)
                        ColorPicker("", selection: Binding(
                            get: { layer.glow.color.swiftUIColor },
                            set: { layerBinding.glow.color.wrappedValue = CodableColor(swiftUIColor: $0) }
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
                Text("Lucide (ISC)").tag("lucide")
                Text("Tabler (MIT)").tag("tabler")
                Text("Phosphor (MIT)").tag("phosphor")
            }
            .pickerStyle(.segmented)

            TextField("Filter icons…", text: $svgSearchQuery)
                .textFieldStyle(.roundedBorder)

            let assets = appState.svgService.availableBundledAssets(collection: svgSelectedCollection)
                .filter { svgSearchQuery.isEmpty || $0.localizedCaseInsensitiveContains(svgSearchQuery) }

            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                    ForEach(assets.prefix(50), id: \.self) { assetName in
                        let selected = b.svgCollection.wrappedValue == svgSelectedCollection && b.svgAssetName.wrappedValue == assetName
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
                                tintColor: selected ? .deepIndigo : .richBlack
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
        VStack(alignment: .leading, spacing: 8) {
            Text("Image Layer")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioTheme.inkSecondary(scheme))
            Button {
                let urls = appState.permissionManager.pickImageFiles(allowsMultiple: false)
                let imported = appState.importUserImages(from: urls)
                if let first = imported.first {
                    b.imageRelativePath.wrappedValue = first.relativePath
                    b.imageOriginalFilename.wrappedValue = first.originalFilename
                    b.name.wrappedValue = first.originalFilename
                }
            } label: {
                Label("Choose Image…", systemImage: "photo")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SubtleOutlineButtonStyle(compact: true))

            Toggle("Remove Background", isOn: b.removeBackground)
                .font(.system(size: 12))
            Picker("Mask", selection: b.maskShape) {
                ForEach(ImageMaskShape.allCases) { m in Text(m.rawValue).tag(m) }
            }
            .pickerStyle(.menu)
            LabeledSliderRow(title: "Zoom", value: b.imageCropZoom, range: 0.4...2.4, format: "%.2fx")
            LabeledSliderRow(title: "Brightness", value: b.brightness, range: -0.4...0.4, format: "%+.2f")
            LabeledSliderRow(title: "Contrast", value: b.contrast, range: 0.5...1.8, format: "%.2f")
            LabeledSliderRow(title: "Saturation", value: b.saturation, range: 0.0...2.0, format: "%.2f")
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
            Picker("Alignment", selection: b.textAlignment) {
                ForEach(TextAlignOption.allCases) { a in Text(a.rawValue).tag(a) }
            }
            .pickerStyle(.segmented)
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
            TextField("Badge Text (e.g. PRO, 2026, V2)", text: b.badgeText)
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
                    VStack(alignment: .leading, spacing: 1) {
                        Text(layer.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            .lineLimit(1)
                        Text(layer.kind.rawValue)
                            .font(.system(size: 9.5))
                            .foregroundStyle(StudioTheme.inkTertiary(scheme))
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            HStack(spacing: 3) {
                Button(action: onMoveUp) { Image(systemName: "chevron.up").font(.system(size: 9.5)) }
                    .buttonStyle(.plain).disabled(!canMoveUp)
                Button(action: onMoveDown) { Image(systemName: "chevron.down").font(.system(size: 9.5)) }
                    .buttonStyle(.plain).disabled(!canMoveDown)
                Button(action: onDuplicate) { Image(systemName: "plus.square.on.square").font(.system(size: 10)) }
                    .buttonStyle(.plain).help("Duplicate Layer")
                Button(action: onDelete) { Image(systemName: "trash").font(.system(size: 10)).foregroundStyle(StudioTheme.dangerRed) }
                    .buttonStyle(.plain).help("Remove Layer")
            }
            .foregroundStyle(StudioTheme.inkSecondary(scheme))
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
