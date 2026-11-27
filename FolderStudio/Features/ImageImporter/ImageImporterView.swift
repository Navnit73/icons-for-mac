import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct ImageImporterView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var selectedRecord: UploadedImageRecord? = nil
    @State private var isDropTargeted: Bool = false
    @State private var dragStartCropOffset: CGSize? = nil

    // Non-destructive edit state (never mutates original image file)
    @State private var designName: String = "My Photo Folder"
    @State private var folderStyle: FolderChassisStyle = .threeD
    @State private var folderColor: CodableColor = .deepIndigo
    @State private var showRoundedBackdrop: Bool = false
    @State private var backdropColor: CodableColor = .pureWhite

    @State private var removeBackground: Bool = false
    @State private var maskShape: ImageMaskShape = .fullFolder
    @State private var cornerRadius: Double = 36
    @State private var cropZoom: Double = 1.0
    @State private var cropOffsetX: Double = 0
    @State private var cropOffsetY: Double = 0
    @State private var rotation: Double = 0
    @State private var brightness: Double = 0
    @State private var contrast: Double = 1.0
    @State private var saturation: Double = 1.0

    @State private var folderDepthIntensity: Double = 0.55
    @State private var showTabCrease: Bool = true
    @State private var colorTintOpacity: Double = 0.0

    @State private var borderEnabled: Bool = false
    @State private var borderWidth: Double = 5
    @State private var borderColor: CodableColor = .pureWhite
    @State private var shadowEnabled: Bool = true
    @State private var shadowRadius: Double = 18

    @State private var overlayText: String = ""
    @State private var overlayTextColor: CodableColor = .pureWhite
    @State private var overlayEmoji: String = ""

    public init(appState: AppState) {
        self.appState = appState
    }

    private var activeRecord: UploadedImageRecord? {
        selectedRecord ?? appState.uploadedImages.first
    }

    private var isFolderCoverMode: Bool {
        maskShape == .fullFolder || maskShape == .folderFitted
    }

    private var activeFinishStyle: FolderChassisStyle {
        folderStyle == .none ? .threeD : folderStyle
    }

    private func buildDocument(for record: UploadedImageRecord) -> IconDocument {
        var layers: [IconLayer] = []
        layers.append(IconLayer(
            name: "Backdrop",
            kind: .background,
            background: BackgroundConfig(
                fillKind: showRoundedBackdrop ? .solid : .transparent,
                primaryColor: backdropColor,
                cornerRadius: 92
            )
        ))

        // In Full Folder mode the image layer itself renders the complete macOS folder silhouette (tab + body),
        // avoiding any edge color bleed or duplicate shadows. In Front Pocket and inset modes, render Folder Base behind it.
        if maskShape != .fullFolder && folderStyle != .none {
            layers.append(IconLayer(
                name: "Folder Base",
                kind: .folder,
                dropShadow: ShadowEffect(enabled: shadowEnabled, color: .richBlack, radius: shadowRadius, offsetX: 0, offsetY: 10, opacity: 0.24),
                folderStyle: folderStyle,
                folderPrimaryColor: folderColor,
                folderSecondaryColor: folderColor.darkened(by: 0.18),
                folderTabColor: folderColor.lightened(by: 0.08)
            ))
        }

        let imageCastsOuterShadow = shadowEnabled && (maskShape != .folderFitted || folderStyle == .none)
        let imageVerticalOffset: Double = (isFolderCoverMode || folderStyle == .none) ? 0 : 12

        layers.append(IconLayer(
            name: record.originalFilename,
            kind: .image,
            offsetX: 0,
            offsetY: imageVerticalOffset,
            scale: 1.0,
            rotation: rotation,
            dropShadow: ShadowEffect(
                enabled: imageCastsOuterShadow,
                color: .richBlack,
                radius: shadowRadius,
                offsetX: 0,
                offsetY: maskShape == .fullFolder ? 10 : 6,
                opacity: 0.24
            ),
            border: BorderEffect(enabled: borderEnabled, color: borderColor, width: borderWidth),
            imageRelativePath: record.relativePath,
            imageOriginalFilename: record.originalFilename,
            removeBackground: removeBackground,
            imageCropOffsetX: cropOffsetX,
            imageCropOffsetY: cropOffsetY,
            imageCropZoom: cropZoom,
            brightness: brightness,
            contrast: contrast,
            saturation: saturation,
            maskShape: maskShape,
            maskCornerRadius: cornerRadius,
            imageFolderDepthIntensity: folderDepthIntensity,
            imageColorTintOpacity: colorTintOpacity,
            imageColorTint: folderColor,
            imageShowTabCrease: showTabCrease,
            imageFinishStyle: activeFinishStyle
        ))

        let trimmedEmoji = overlayEmoji.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedEmoji.isEmpty {
            layers.append(IconLayer(
                name: "Emoji Overlay",
                kind: .emoji,
                offsetX: 142,
                offsetY: -46,
                scale: 0.42,
                dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 10, offsetX: 0, offsetY: 4, opacity: 0.28),
                emojiCharacter: trimmedEmoji,
                emojiProvider: appState.preferredEmojiProvider,
                emojiBackgroundShape: .circle,
                emojiBackgroundColor: .pureWhite
            ))
        }

        let trimmedText = overlayText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedText.isEmpty {
            layers.append(IconLayer(
                name: "Text Overlay",
                kind: .text,
                offsetX: 0,
                offsetY: 158,
                scale: 1.0,
                dropShadow: ShadowEffect(enabled: true, color: .richBlack, radius: 6, offsetX: 0, offsetY: 2, opacity: 0.35),
                text: trimmedText,
                fontFamily: "SF Pro Rounded",
                fontSize: 44,
                fontWeight: .heavy,
                textColor: overlayTextColor,
                textAlignment: .center
            ))
        }

        let title = designName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (record.originalFilename as NSString).deletingPathExtension
            : designName
        return IconDocument(name: title, sourceKind: .uploadedImage, layers: layers)
    }

    public var body: some View {
        GeometryReader { geo in
            let inspectorW: CGFloat = geo.size.width < 760 ? 258 : 315
            HStack(spacing: 0) {
                // Left + Center: Upload Dropzone, Live Canvas, and Uploaded Library Strip
                VStack(spacing: 0) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("My Images")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        Text("Turn PNG, JPG, HEIC, WEBP, SVG, or TIFF images into crisp macOS folder icons non-destructively.")
                            .font(.system(size: 12))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
                    }
                    Spacer()
                    Button {
                        let urls = appState.permissionManager.pickImageFiles(allowsMultiple: true)
                        let imported = appState.importUserImages(from: urls)
                        if let first = imported.first {
                            selectedRecord = first
                            designName = (first.originalFilename as NSString).deletingPathExtension
                        }
                    } label: {
                        Label("Import Image…", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(PrimaryIndigoButtonStyle())
                }
                .padding(18)

                Divider()

                // Live Preview / Drop Zone Stage
                VStack(spacing: 14) {
                    if let record = activeRecord {
                        let doc = buildDocument(for: record)
                        let stageDim: CGFloat = min(280, max(200, geo.size.height - 260))
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(StudioTheme.card(scheme))
                            LiveDocumentPreviewView(
                                document: doc,
                                imageService: appState.imageService,
                                pixelDimension: 512,
                                showCheckerboard: false
                            )
                            .frame(width: stageDim, height: stageDim)
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        if dragStartCropOffset == nil {
                                            dragStartCropOffset = CGSize(width: cropOffsetX, height: cropOffsetY)
                                        }
                                        let base = dragStartCropOffset ?? .zero
                                        let ratio = 512.0 / max(stageDim, 1)
                                        cropOffsetX = max(-220, min(220, base.width + value.translation.width * ratio))
                                        cropOffsetY = max(-220, min(220, base.height + value.translation.height * ratio))
                                    }
                                    .onEnded { _ in
                                        dragStartCropOffset = nil
                                    }
                            )
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 240, maxHeight: 360)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(isDropTargeted ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: isDropTargeted ? 2.5 : 1)
                        )
                        .overlay(alignment: .bottomLeading) {
                            HStack(spacing: 8) {
                                Text(record.originalFilename)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text("\(record.pixelWidth)×\(record.pixelHeight) · \(record.fileExtension.uppercased())")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                    .lineLimit(1)
                                Text("Drag to pan")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(StudioTheme.deepIndigo)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(StudioTheme.elevatedCard(scheme).opacity(0.95)))
                            .padding(12)
                        }
                    } else {
                        // Empty Drag & Drop Onboarding Zone
                        VStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(StudioTheme.indigoWash(scheme))
                                .frame(width: 64, height: 64)
                                .overlay(
                                    Image(systemName: "photo.badge.plus")
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundStyle(StudioTheme.deepIndigo)
                                )
                            Text("Drop an Image Here")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(StudioTheme.inkPrimary(scheme))
                            Text("Supports PNG, JPG, JPEG, HEIC, WEBP, SVG, and TIFF. Originals are always preserved untouched.")
                                .font(.system(size: 12.5))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 380)
                            Button {
                                let urls = appState.permissionManager.pickImageFiles(allowsMultiple: true)
                                let imported = appState.importUserImages(from: urls)
                                if let first = imported.first {
                                    selectedRecord = first
                                    designName = (first.originalFilename as NSString).deletingPathExtension
                                }
                            } label: {
                                Label("Browse Mac for Images…", systemImage: "folder")
                            }
                            .buttonStyle(PrimaryIndigoButtonStyle())
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 300, maxHeight: 360)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(isDropTargeted ? StudioTheme.indigoWash(scheme) : StudioTheme.card(scheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(
                                    isDropTargeted ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme),
                                    style: StrokeStyle(lineWidth: isDropTargeted ? 2.5 : 1.5, dash: [8, 6])
                                )
                        )
                    }

                    // Uploaded Images Gallery Strip
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Uploaded Originals (\(appState.uploadedImages.count))")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            Spacer()
                            Text("Non-destructive library")
                                .font(.system(size: 11))
                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                        }

                        if appState.uploadedImages.isEmpty {
                            Text("Imported images appear here so you can reuse them across multiple folder designs.")
                                .font(.system(size: 12))
                                .foregroundStyle(StudioTheme.inkTertiary(scheme))
                                .padding(.vertical, 10)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(appState.uploadedImages, id: \.imageID) { rec in
                                        UploadedImageThumbCard(
                                            record: rec,
                                            imageService: appState.imageService,
                                            isSelected: activeRecord?.imageID == rec.imageID,
                                            onSelect: {
                                                selectedRecord = rec
                                                designName = (rec.originalFilename as NSString).deletingPathExtension
                                            },
                                            onDelete: {
                                                if selectedRecord?.imageID == rec.imageID { selectedRecord = nil }
                                                appState.deleteUploadedImage(rec)
                                            }
                                        )
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
                .padding(18)
                .frame(maxHeight: .infinity, alignment: .top)
            }
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .background(StudioTheme.canvas(scheme))
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleImageDrop(providers: providers)
                }

                Divider()

                // Right: Full Non-Destructive Adjustment Inspector
                ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let record = activeRecord {
                        let doc = buildDocument(for: record)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Design Name")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            TextField("Design Name", text: $designName)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(spacing: 8) {
                            Button {
                                let img = appState.imageService.renderDocument(doc, pixelDimension: 512, useCache: false)
                                appState.pickAndApplyIcon(image: img, title: doc.name, source: .uploadedImage, referenceID: record.imageID.uuidString)
                            } label: {
                                Label("Apply to Folder…", systemImage: "folder.badge.gearshape")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryIndigoButtonStyle())

                            HStack(spacing: 8) {
                                Button {
                                    _ = appState.saveDesign(doc)
                                } label: {
                                    Label("Save", systemImage: "square.and.arrow.down")
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(BlackPillButtonStyle(compact: true))

                                Button {
                                    appState.openDocumentInCreator(doc)
                                } label: {
                                    Label("Editor", systemImage: "slider.horizontal.3")
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                            }
                        }

                        Divider()

                        // Folder Coverage & Masking
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Folder Coverage")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                Spacer()
                                Text(maskShape.rawValue)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(StudioTheme.deepIndigo)
                            }

                            LazyVGrid(
                                columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)],
                                spacing: 6
                            ) {
                                ForEach(ImageMaskShape.allCases) { mode in
                                    let isSelected = maskShape == mode
                                    Button {
                                        maskShape = mode
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: mode.systemImage)
                                                .font(.system(size: 11, weight: .semibold))
                                            Text(mode.shortLabel)
                                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                                                .lineLimit(1)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .foregroundStyle(isSelected ? StudioTheme.deepIndigo : StudioTheme.inkPrimary(scheme))
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(isSelected ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(isSelected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: isSelected ? 1.5 : 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .help(mode.coverageDescription)
                                }
                            }

                            if maskShape == .roundedSquare {
                                LabeledSliderRow(title: "Corner Radius", value: $cornerRadius, range: 0...96, unit: "px")
                            }

                            Toggle("Auto-Remove Background", isOn: $removeBackground)
                                .toggleStyle(.switch)
                                .tint(StudioTheme.deepIndigo)
                                .font(.system(size: 12.5, weight: .medium))
                        }

                        Divider()

                        // Crop, Zoom & Rotate
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Crop, Zoom & Rotate")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                Spacer()
                                Button("Reset") {
                                    cropZoom = 1.0; cropOffsetX = 0; cropOffsetY = 0; rotation = 0
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(StudioTheme.deepIndigo)
                                .buttonStyle(.plain)
                            }

                            LabeledSliderRow(title: "Zoom", value: $cropZoom, range: 0.5...3.0, format: "%.2fx")
                            LabeledSliderRow(title: "Position X", value: $cropOffsetX, range: -220...220, unit: "px")
                            LabeledSliderRow(title: "Position Y", value: $cropOffsetY, range: -220...220, unit: "px")
                            LabeledSliderRow(title: "Rotate", value: $rotation, range: -180...180, unit: "°")

                            HStack(spacing: 8) {
                                Button("-90°") { rotation = normalizeDegrees(rotation - 90) }
                                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                                Button("+90°") { rotation = normalizeDegrees(rotation + 90) }
                                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                                Spacer()
                            }

                            if isFolderCoverMode {
                                Text("Photo rotates & pans inside the upright folder shape.")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                            }
                        }

                        Divider()

                        // Core Image Color Controls
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Color Adjustments")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                Spacer()
                                Button("Reset") {
                                    brightness = 0; contrast = 1.0; saturation = 1.0
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(StudioTheme.deepIndigo)
                                .buttonStyle(.plain)
                            }
                            LabeledSliderRow(title: "Brightness", value: $brightness, range: -0.4...0.4, format: "%+.2f")
                            LabeledSliderRow(title: "Contrast", value: $contrast, range: 0.5...1.8, format: "%.2f")
                            LabeledSliderRow(title: "Saturation", value: $saturation, range: 0.0...2.0, format: "%.2f")
                        }

                        Divider()

                        // Folder Style, Depth Realism, Tint, Backdrop, Border & Shadow
                        VStack(alignment: .leading, spacing: 8) {
                            Text(isFolderCoverMode ? "Folder Finish & Shading" : "Folder & Frame")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))

                            if maskShape == .fullFolder {
                                Picker("Finish Style", selection: Binding(
                                    get: { activeFinishStyle },
                                    set: { folderStyle = $0 }
                                )) {
                                    ForEach(FolderChassisStyle.allCases.filter { $0 != .none }) { st in
                                        Text(st.shortLabel).tag(st)
                                    }
                                }
                                .pickerStyle(.menu)
                            } else {
                                Picker("Folder Style", selection: $folderStyle) {
                                    ForEach(FolderChassisStyle.allCases) { st in
                                        Text(st.shortLabel).tag(st)
                                    }
                                }
                                .pickerStyle(.menu)
                            }

                            if isFolderCoverMode {
                                LabeledSliderRow(
                                    title: "Folder Depth & Lighting",
                                    value: Binding(
                                        get: { folderDepthIntensity * 100 },
                                        set: { folderDepthIntensity = $0 / 100 }
                                    ),
                                    range: 0...100,
                                    unit: "%"
                                )

                                if maskShape == .fullFolder {
                                    Toggle("Show Folder Tab Crease", isOn: $showTabCrease)
                                        .font(.system(size: 12))
                                }

                                LabeledSliderRow(
                                    title: "Color Tint Wash",
                                    value: Binding(
                                        get: { colorTintOpacity * 100 },
                                        set: { colorTintOpacity = $0 / 100 }
                                    ),
                                    range: 0...80,
                                    unit: "%"
                                )
                            }

                            if maskShape == .fullFolder || folderStyle != .none {
                                HStack {
                                    Text(
                                        maskShape == .fullFolder
                                            ? "Tint & Base Color"
                                            : (maskShape == .folderFitted ? "Tab & Tint Color" : "Folder Color")
                                    )
                                    .font(.system(size: 12))
                                    Spacer()
                                    ColorPicker("", selection: Binding(
                                        get: { folderColor.swiftUIColor },
                                        set: { folderColor = CodableColor(swiftUIColor: $0) }
                                    ), supportsOpacity: false).labelsHidden()
                                }
                                ColorSwatchRow(selectedColor: $folderColor)
                            }

                            Toggle("Rounded Background Card", isOn: $showRoundedBackdrop)
                                .font(.system(size: 12))
                            if showRoundedBackdrop {
                                HStack {
                                    Text("Background Color").font(.system(size: 12))
                                    Spacer()
                                    ColorPicker("", selection: Binding(
                                        get: { backdropColor.swiftUIColor },
                                        set: { backdropColor = CodableColor(swiftUIColor: $0) }
                                    ), supportsOpacity: false).labelsHidden()
                                }
                            }

                            Toggle(maskShape == .fullFolder ? "Folder Outline Border" : "Image Border", isOn: $borderEnabled)
                                .font(.system(size: 12))
                            if borderEnabled {
                                HStack {
                                    Slider(value: $borderWidth, in: 1...16).tint(StudioTheme.deepIndigo)
                                    ColorPicker("", selection: Binding(
                                        get: { borderColor.swiftUIColor },
                                        set: { borderColor = CodableColor(swiftUIColor: $0) }
                                    ), supportsOpacity: false).labelsHidden()
                                }
                            }

                            Toggle("Drop Shadow", isOn: $shadowEnabled)
                                .font(.system(size: 12))
                            if shadowEnabled {
                                Slider(value: $shadowRadius, in: 4...28).tint(StudioTheme.deepIndigo)
                            }
                        }

                        Divider()

                        // Text & Emoji Overlays
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Text & Emoji Overlays")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            HStack {
                                TextField("Optional label text…", text: $overlayText)
                                    .textFieldStyle(.roundedBorder)
                                ColorPicker("", selection: Binding(
                                    get: { overlayTextColor.swiftUIColor },
                                    set: { overlayTextColor = CodableColor(swiftUIColor: $0) }
                                ), supportsOpacity: false).labelsHidden()
                            }
                            HStack {
                                TextField("Corner emoji (e.g. ✨)", text: $overlayEmoji)
                                    .textFieldStyle(.roundedBorder)
                                ForEach(["✨", "❤️", "⭐", "📷"], id: \.self) { em in
                                    Button(em) { overlayEmoji = (overlayEmoji == em ? "" : em) }
                                        .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                                }
                            }
                        }
                    } else {
                        Text("Import an image to unlock non-destructive background removal, cropping, color grading, masking, and overlays.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(StudioTheme.inkSecondary(scheme))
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

    private func normalizeDegrees(_ deg: Double) -> Double {
        var d = deg.truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    private func handleImageDrop(providers: [NSItemProvider]) -> Bool {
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
                    guard let fileURL = url else { return }
                    Task { @MainActor in
                        let imported = appState.importUserImages(from: [fileURL])
                        if let first = imported.first {
                            selectedRecord = first
                            designName = (first.originalFilename as NSString).deletingPathExtension
                        }
                    }
                }
            }
        }
        return handled
    }
}

private struct UploadedImageThumbCard: View {
    @Environment(\.colorScheme) private var scheme
    let record: UploadedImageRecord
    let imageService: ImageProcessingService
    let isSelected: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void
    @State private var thumb: NSImage?

    var body: some View {
        Button(action: onSelect) {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 5) {
                    Group {
                        if let thumb {
                            Image(nsImage: thumb)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Color.gray.opacity(0.15)
                        }
                    }
                    .frame(width: 72, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Text(record.originalFilename)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                        .lineLimit(1)
                        .frame(width: 74)
                }
                .padding(7)

                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                        .background(Circle().fill(StudioTheme.elevatedCard(scheme)))
                }
                .buttonStyle(.plain)
                .padding(4)
            }
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? StudioTheme.indigoWash(scheme) : StudioTheme.elevatedCard(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(isSelected ? StudioTheme.deepIndigo : StudioTheme.hairline(scheme), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .task(id: record.relativePath) {
            let svc = imageService
            let path = record.relativePath
            thumb = await Task.detached(priority: .userInitiated) {
                svc.loadThumbnail(relativePath: path, dimension: 160)
            }.value
        }
    }
}

public struct LabeledSliderRow: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let unit: String
    let format: String?
    let onBeginEdit: (() -> Void)?

    public init(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        unit: String = "",
        format: String? = nil,
        onBeginEdit: (() -> Void)? = nil
    ) {
        self.title = title
        self._value = value
        self.range = range
        self.unit = unit
        self.format = format
        self.onBeginEdit = onBeginEdit
    }

    public var body: some View {
        VStack(spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(StudioTheme.inkPrimary(scheme))
                Spacer()
                Text(formattedValue)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
            }
            Slider(value: $value, in: range) { editing in
                if editing { onBeginEdit?() }
            }
            .tint(StudioTheme.deepIndigo)
        }
    }

    private var formattedValue: String {
        if let format {
            return String(format: format, value)
        }
        return "\(Int(round(value)))\(unit)"
    }
}
