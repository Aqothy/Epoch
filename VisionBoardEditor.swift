import PencilKit
import PhotosUI
import SwiftUI
import UIKit

struct VisionBoardDraft {
    static let coverAspectRatio: CGFloat = 4 / 3

    var baseAsset: ProcessedVisualAsset?
    var layers: [VisionBoardLayer] = []
    var drawingData = Data()
    var coverImageData: Data?
    var canvasSize = CGSize(width: 1, height: 1)

    var hasContent: Bool {
        baseAsset != nil || !layers.isEmpty || !drawingData.isEmpty || coverImageData != nil
    }

    var coverPreviewImage: UIImage? {
        guard let coverImageData else { return nil }
        return UIImage(data: coverImageData)
    }
}

struct VisionBoardTransform {
    static let defaultCenter = CGPoint(x: 0.5, y: 0.5)

    var center = Self.defaultCenter
    var scale: CGFloat = 1
    var rotation: Angle = .zero
    var widthRatio: CGFloat = 0.3
}

struct VisionBoardLayer: Identifiable {
    struct ImageContent {
        enum Kind {
            case photo
            case sticker
        }

        var asset: ProcessedVisualAsset
        var aspectRatio: CGFloat
        var kind: Kind
    }

    struct TextContent {
        var text: String
        var color: UIColor
        var fontSizeRatio: CGFloat
    }

    enum Content {
        case image(ImageContent)
        case text(TextContent)
    }

    let id: UUID
    var transform: VisionBoardTransform
    var content: Content

    init(id: UUID = UUID(), transform: VisionBoardTransform, content: Content) {
        self.id = id
        self.transform = transform
        self.content = content
    }

    static func makePhotoLayer(from asset: ProcessedVisualAsset) -> VisionBoardLayer {
        makeImageLayer(from: asset, kind: .photo, widthRatio: 0.34)
    }

    static func makeStickerLayer(from asset: ProcessedVisualAsset) -> VisionBoardLayer {
        makeImageLayer(from: asset, kind: .sticker, widthRatio: 0.2)
    }

    static func makeTextLayer(text: String, color: UIColor) -> VisionBoardLayer {
        VisionBoardLayer(
            transform: VisionBoardTransform(widthRatio: 0.34),
            content: .text(
                TextContent(
                    text: text,
                    color: color,
                    fontSizeRatio: 0.055
                )
            )
        )
    }

    private static func makeImageLayer(
        from asset: ProcessedVisualAsset,
        kind: ImageContent.Kind,
        widthRatio: CGFloat
    ) -> VisionBoardLayer {
        let imageSize = asset.previewImage.size
        let aspectRatio = max(imageSize.width / max(imageSize.height, 1), 0.3)
        return VisionBoardLayer(
            transform: VisionBoardTransform(widthRatio: widthRatio),
            content: .image(ImageContent(asset: asset, aspectRatio: aspectRatio, kind: kind))
        )
    }
}

private struct VisionBoardTextEditorState: Identifiable {
    enum Mode {
        case add
        case edit(UUID)
    }

    let id = UUID()
    let mode: Mode
    var text: String
    var color: UIColor
}

extension VisionBoardLayer.Content {
    fileprivate var isTextLayer: Bool {
        if case .text = self {
            return true
        }
        return false
    }
}

private enum VisionBoardTextLayout {
    static let horizontalPadding: CGFloat = 16
    static let minimumFontSize: CGFloat = 18
    static let minimumFrameWidth: CGFloat = 120

    static func frameWidth(transform: VisionBoardTransform, canvasSize: CGSize) -> CGFloat {
        max(canvasSize.width * transform.widthRatio * transform.scale, minimumFrameWidth)
    }

    static func fontSize(
        textContent: VisionBoardLayer.TextContent,
        transform: VisionBoardTransform,
        canvasSize: CGSize
    ) -> CGFloat {
        max(canvasSize.width * textContent.fontSizeRatio * transform.scale, minimumFontSize)
    }

    static func contentWidth(for frameWidth: CGFloat) -> CGFloat {
        max(frameWidth - (horizontalPadding * 2), 1)
    }

    static func swiftUIFont(size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }

    static func uiFont(size: CGFloat) -> UIFont {
        let baseFont = UIFont.systemFont(ofSize: size, weight: .black)
        let roundedDescriptor =
            baseFont.fontDescriptor.withDesign(.rounded) ?? baseFont.fontDescriptor
        return UIFont(descriptor: roundedDescriptor, size: size)
    }
}

struct VisionBoardEditorView: View {
    @Environment(\.dismiss) private var dismiss

    private let onSave: (VisionBoardDraft) -> Void

    @State private var board: VisionBoardDraft
    @State private var selectedLayerID: UUID?
    @State private var basePhotoItem: PhotosPickerItem?
    @State private var overlayPhotoItems: [PhotosPickerItem] = []
    @State private var stickerItem: PhotosPickerItem?
    @State private var isLoadingBasePhoto = false
    @State private var isLoadingPhotos = false
    @State private var isLoadingSticker = false
    @State private var isDrawingEnabled = false
    @State private var drawingColor: UIColor = .systemYellow
    @State private var textEditorState: VisionBoardTextEditorState?

    private var isProcessingMedia: Bool {
        isLoadingBasePhoto || isLoadingPhotos || isLoadingSticker
    }

    private var progressLabel: String {
        switch (isLoadingBasePhoto, isLoadingPhotos, isLoadingSticker) {
        case (_, _, true):
            "Extracting sticker..."
        case (_, true, _):
            "Adding images..."
        default:
            "Loading base photo..."
        }
    }

    init(initialBoard: VisionBoardDraft, onSave: @escaping (VisionBoardDraft) -> Void) {
        self.onSave = onSave
        _board = State(initialValue: initialBoard)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    editorHeader

                    GeometryReader { proxy in
                        let isLandscape = proxy.size.width > proxy.size.height

                        if isLandscape {
                            landscapeLayout(width: proxy.size.width, height: proxy.size.height)
                        } else {
                            portraitLayout
                        }
                    }
                }
            }
            .overlay {
                ZStack {
                    if isProcessingMedia {
                        MediaProcessingOverlay(message: progressLabel)
                            .transition(.opacity)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $textEditorState) { state in
                VisionBoardTextEditorSheet(
                    title: state.mode.isEditing ? "Edit Text" : "Add Text",
                    initialText: state.text,
                    initialColor: state.color,
                    onSave: { text, color in
                        applyTextEdit(state: state, text: text, color: color)
                    }
                )
            }
            .onChange(of: basePhotoItem) { _, newItem in
                Task {
                    await loadBasePhoto(from: newItem)
                }
            }
            .onChange(of: overlayPhotoItems) { _, newItems in
                Task {
                    await loadOverlayPhotos(from: newItems)
                }
            }
            .onChange(of: stickerItem) { _, newItem in
                Task {
                    await loadSticker(from: newItem)
                }
            }
        }
    }

    // MARK: Layouts

    /// A slim custom top bar that replaces the navigation chrome so the canvas
    /// gets the full height of the screen.
    private var editorHeader: some View {
        ZStack {
            Text("Capsule cover")
                .font(.epochHeadline)
                .foregroundStyle(EpochPalette.ink)

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .font(.epochBody)
                .foregroundStyle(EpochPalette.ink)

                Spacer()

                Button {
                    saveBoard()
                } label: {
                    Text("Save")
                        .font(.epochSubheadline.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(EpochPalette.rose)
                .controlSize(.regular)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    /// Landscape-first: the canvas takes the whole stage, with the tool rail
    /// sized to absorb the leftover horizontal space so the canvas can fill the
    /// available height instead of leaving big vertical gaps.
    private func landscapeLayout(width: CGFloat, height: CGFloat) -> some View {
        let pad: CGFloat = 12
        let spacing: CGFloat = 12
        let availableHeight = max(height - pad * 2, 1)
        // Width the canvas would need to be height-bound (fully use the height).
        let canvasWidthIfHeightBound = availableHeight * VisionBoardDraft.coverAspectRatio
        let slack = width - (pad * 2) - spacing - canvasWidthIfHeightBound
        let railWidth = min(max(slack, 232), 320)

        return HStack(spacing: spacing) {
            canvasStage
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            toolRail
                .frame(width: railWidth)
        }
        .padding(pad)
    }

    /// Portrait fallback: still usable, with a nudge toward the roomier
    /// landscape canvas and the tools tucked below.
    private var portraitLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                rotateNudge
                canvasStage
                controlPanelSection
            }
            .frame(maxWidth: 980)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
    }

    private var canvasStage: some View {
        VisionBoardCanvas(
            board: $board,
            selectedLayerID: $selectedLayerID,
            isDrawingEnabled: isDrawingEnabled,
            drawingColor: drawingColor
        )
        .shadow(color: EpochPalette.cocoa.opacity(0.18), radius: 22, y: 14)
    }

    private var rotateNudge: some View {
        Label("Rotate to landscape for more room to draw", systemImage: "rotate.right")
            .font(.epochFootnote.weight(.semibold))
            .foregroundStyle(EpochPalette.cocoa)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                EpochPalette.cream.opacity(0.7),
                in: RoundedRectangle(cornerRadius: EpochMetrics.control, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: EpochMetrics.control, style: .continuous)
                    .strokeBorder(EpochPalette.peach.opacity(0.4), lineWidth: 1)
            }
    }

    private var toolRail: some View {
        VisionBoardToolRail(
            board: $board,
            selectedLayerID: $selectedLayerID,
            isDrawingEnabled: $isDrawingEnabled,
            drawingColor: $drawingColor,
            basePhotoItem: $basePhotoItem,
            overlayPhotoItems: $overlayPhotoItems,
            stickerItem: $stickerItem,
            progressLabel: isProcessingMedia ? progressLabel : nil,
            onAddText: presentAddText,
            onEditSelectedText: beginEditingSelectedText,
            onDeleteSelection: deleteSelectedLayer
        )
    }

    private var controlPanelSection: some View {
        VisionBoardControlPanel(
            board: $board,
            selectedLayerID: $selectedLayerID,
            isDrawingEnabled: $isDrawingEnabled,
            drawingColor: $drawingColor,
            basePhotoItem: $basePhotoItem,
            overlayPhotoItems: $overlayPhotoItems,
            stickerItem: $stickerItem,
            onAddText: presentAddText,
            onEditSelectedText: beginEditingSelectedText,
            onDeleteSelection: deleteSelectedLayer
        )
    }

    private func presentAddText() {
        textEditorState = VisionBoardTextEditorState(
            mode: .add,
            text: "",
            color: .white
        )
    }

    @MainActor
    private func loadBasePhoto(from item: PhotosPickerItem?) async {
        guard let item else { return }
        isLoadingBasePhoto = true
        defer {
            isLoadingBasePhoto = false
            basePhotoItem = nil
        }

        guard let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .original)
        else {
            board.baseAsset = nil
            return
        }
        board.baseAsset = ProcessedVisualAsset(data: loadedAsset.data)
    }

    @MainActor
    private func loadOverlayPhotos(from items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isLoadingPhotos = true
        defer {
            isLoadingPhotos = false
            overlayPhotoItems = []
        }

        for item in items {
            guard let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .original),
                let asset = ProcessedVisualAsset(data: loadedAsset.data)
            else {
                continue
            }
            addLayer(.makePhotoLayer(from: asset))
        }
    }

    @MainActor
    private func loadSticker(from item: PhotosPickerItem?) async {
        guard let item else { return }
        isLoadingSticker = true
        defer {
            isLoadingSticker = false
            stickerItem = nil
        }

        guard let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .sticker),
            let asset = ProcessedVisualAsset(data: loadedAsset.data)
        else {
            return
        }
        addLayer(.makeStickerLayer(from: asset))
    }

    private func beginEditingSelectedText() {
        guard
            let selectedLayerID,
            let index = board.layers.firstIndex(where: { $0.id == selectedLayerID }),
            case .text(let textContent) = board.layers[index].content
        else {
            return
        }

        textEditorState = VisionBoardTextEditorState(
            mode: .edit(selectedLayerID),
            text: textContent.text,
            color: textContent.color
        )
    }

    private func applyTextEdit(
        state: VisionBoardTextEditorState,
        text: String,
        color: UIColor
    ) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        switch state.mode {
        case .add:
            addLayer(.makeTextLayer(text: trimmedText, color: color))
        case .edit(let layerID):
            guard let index = board.layers.firstIndex(where: { $0.id == layerID }) else { return }
            guard case .text(var textContent) = board.layers[index].content else { return }
            textContent.text = trimmedText
            textContent.color = color
            board.layers[index].content = .text(textContent)
            selectedLayerID = layerID
        }
    }

    private func deleteSelectedLayer() {
        guard let selectedLayerID else { return }
        board.layers.removeAll { $0.id == selectedLayerID }
        self.selectedLayerID = nil
    }

    private func saveBoard() {
        var updatedBoard = board
        updatedBoard.coverImageData = VisionBoardRenderer.makeCoverData(from: updatedBoard)
        onSave(updatedBoard)
        dismiss()
    }

    private func addLayer(_ layer: VisionBoardLayer) {
        board.layers.append(layer)
        selectedLayerID = layer.id
    }
}

private struct VisionBoardCanvas: View {
    @Binding var board: VisionBoardDraft
    @Binding var selectedLayerID: UUID?

    let isDrawingEnabled: Bool
    let drawingColor: UIColor

    private let cornerRadius: CGFloat = 28

    var body: some View {
        GeometryReader { proxy in
            let canvasSize = proxy.size

            ZStack {
                VisionBoardCanvasBackground()

                if let baseAsset = board.baseAsset {
                    Image(uiImage: baseAsset.previewImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: canvasSize.width, height: canvasSize.height)
                        .clipped()
                }

                if !isDrawingEnabled {
                    Color.clear
                        .contentShape(.rect)
                        .accessibilityLabel("Deselect layer")
                        .gesture(
                            TapGesture()
                                .onEnded {
                                    selectedLayerID = nil
                                }
                        )
                }

                ForEach($board.layers) { $layer in
                    VisionBoardLayerView(
                        layer: $layer,
                        canvasSize: canvasSize,
                        isSelected: selectedLayerID == layer.id,
                        isInteractionEnabled: !isDrawingEnabled,
                        onSelect: {
                            selectedLayerID = layer.id
                        }
                    )
                }

                VisionBoardDrawingCanvas(
                    drawingData: $board.drawingData,
                    isDrawingEnabled: isDrawingEnabled,
                    drawingColor: drawingColor
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isDrawingEnabled ? EpochPalette.rose : Color.black.opacity(0.08),
                        lineWidth: isDrawingEnabled ? 2 : 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onAppear {
                updateCanvasSize(canvasSize)
            }
            .onChange(of: canvasSize) { _, newSize in
                updateCanvasSize(newSize)
            }
        }
        .aspectRatio(VisionBoardDraft.coverAspectRatio, contentMode: .fit)
    }

    private func updateCanvasSize(_ canvasSize: CGSize) {
        guard canvasSize.width > 0, canvasSize.height > 0 else { return }
        if board.canvasSize != canvasSize {
            board.canvasSize = canvasSize
        }
    }
}

private struct VisionBoardCanvasBackground: View {
    var body: some View {
        EpochCoralMeshFill()
    }
}

private struct VisionBoardLayerView: View {
    @Binding var layer: VisionBoardLayer

    let canvasSize: CGSize
    let isSelected: Bool
    let isInteractionEnabled: Bool
    let onSelect: () -> Void

    @State private var dragStartCenter: CGPoint?
    @State private var scaleStart: CGFloat?
    @State private var rotationStart: Angle?

    var body: some View {
        content
            .contentShape(.rect)
            .accessibilityLabel("Select layer")
            .simultaneousGesture(selectionGesture)
            .overlay {
                if isSelected && isInteractionEnabled {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            EpochPalette.rose, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                }
            }
            .rotationEffect(layer.transform.rotation)
            .position(position)
            .gesture(dragGesture)
            .simultaneousGesture(magnifyGesture)
            .simultaneousGesture(rotationGesture)
            .allowsHitTesting(isInteractionEnabled)
    }

    private var position: CGPoint {
        CGPoint(
            x: canvasSize.width * layer.transform.center.x,
            y: canvasSize.height * layer.transform.center.y
        )
    }

    @ViewBuilder
    private var content: some View {
        switch layer.content {
        case .image(let imageContent):
            let width = max(
                canvasSize.width * layer.transform.widthRatio * layer.transform.scale, 64)
            let height = width / max(imageContent.aspectRatio, 0.2)

            Image(uiImage: imageContent.asset.previewImage)
                .resizable()
                .scaledToFit()
                .frame(width: width, height: height)
                .shadow(
                    color: .black.opacity(imageContent.kind == .sticker ? 0.14 : 0.08), radius: 12,
                    y: 8)
        case .text(let textContent):
            let fontSize = VisionBoardTextLayout.fontSize(
                textContent: textContent,
                transform: layer.transform,
                canvasSize: canvasSize
            )
            let frameWidth = VisionBoardTextLayout.frameWidth(
                transform: layer.transform,
                canvasSize: canvasSize
            )

            Text(textContent.text)
                .font(VisionBoardTextLayout.swiftUIFont(size: fontSize))
                .foregroundStyle(Color(uiColor: textContent.color))
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .padding(.horizontal, VisionBoardTextLayout.horizontalPadding)
                .frame(maxWidth: frameWidth)
                .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        }
    }

    private var selectionGesture: some Gesture {
        TapGesture()
            .onEnded {
                guard isInteractionEnabled else { return }
                onSelect()
            }
    }

    private var dragGesture: some Gesture {
        DragGesture(coordinateSpace: .global)
            .onChanged { value in
                guard isInteractionEnabled else { return }
                onSelect()

                if dragStartCenter == nil {
                    dragStartCenter = layer.transform.center
                }

                let startCenter = dragStartCenter ?? layer.transform.center
                dragStartCenter = startCenter
                let proposedCenter = CGPoint(
                    x: startCenter.x + (value.translation.width / max(canvasSize.width, 1)),
                    y: startCenter.y + (value.translation.height / max(canvasSize.height, 1))
                )
                layer.transform.center = clamped(center: proposedCenter)
            }
            .onEnded { _ in
                dragStartCenter = nil
            }
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                guard isInteractionEnabled else { return }
                onSelect()

                if scaleStart == nil {
                    scaleStart = layer.transform.scale
                }

                let startingScale = scaleStart ?? layer.transform.scale
                scaleStart = startingScale
                layer.transform.scale = min(max(startingScale * value.magnification, 0.45), 3.6)
            }
            .onEnded { _ in
                scaleStart = nil
            }
    }

    private var rotationGesture: some Gesture {
        RotationGesture()
            .onChanged { value in
                guard isInteractionEnabled else { return }
                onSelect()

                if rotationStart == nil {
                    rotationStart = layer.transform.rotation
                }

                let startingRotation = rotationStart ?? layer.transform.rotation
                rotationStart = startingRotation
                layer.transform.rotation = startingRotation + value
            }
            .onEnded { _ in
                rotationStart = nil
            }
    }

    private func clamped(center: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(center.x, 0.08), 0.92),
            y: min(max(center.y, 0.08), 0.92)
        )
    }
}

private struct VisionBoardControlPanel: View {
    @Binding var board: VisionBoardDraft
    @Binding var selectedLayerID: UUID?
    @Binding var isDrawingEnabled: Bool
    @Binding var drawingColor: UIColor
    @Binding var basePhotoItem: PhotosPickerItem?
    @Binding var overlayPhotoItems: [PhotosPickerItem]
    @Binding var stickerItem: PhotosPickerItem?

    let onAddText: () -> Void
    let onEditSelectedText: () -> Void
    let onDeleteSelection: () -> Void

    private let drawingColors: [UIColor] = [
        .systemYellow,
        .systemPink,
        .systemMint,
        .systemOrange,
        .white,
        .black,
    ]

    private var selectedLayer: VisionBoardLayer? {
        guard let selectedLayerID else { return nil }
        return board.layers.first(where: { $0.id == selectedLayerID })
    }

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Editing tools")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        VisualAssetPickerButton(
                            selection: $basePhotoItem,
                            title: board.baseAsset == nil ? "Base Photo" : "Change Base",
                            systemImage: "photo.fill",
                            labelStyle: .chip,
                            onTrigger: stopDrawingIfNeeded
                        )

                        VisualAssetMultiPickerButton(
                            selection: $overlayPhotoItems,
                            title: "Add Image",
                            systemImage: "photo.on.rectangle.angled",
                            maxSelectionCount: 6,
                            labelStyle: .chip,
                            onTrigger: stopDrawingIfNeeded
                        )

                        VisualAssetPickerButton(
                            selection: $stickerItem,
                            title: "Add Sticker",
                            systemImage: "sparkles",
                            labelStyle: .chip,
                            onTrigger: stopDrawingIfNeeded
                        )

                        Button {
                            stopDrawingIfNeeded()
                            onAddText()
                        } label: {
                            VisualPickerLabel(
                                title: "Add Text",
                                systemImage: "textformat",
                                style: .chip
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            isDrawingEnabled.toggle()
                            selectedLayerID = nil
                        } label: {
                            VisualPickerLabel(
                                title: isDrawingEnabled ? "Stop Draw" : "Draw",
                                systemImage: isDrawingEnabled ? "hand.draw.fill" : "hand.draw",
                                style: .chip
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .scrollIndicators(.hidden)

                if isDrawingEnabled {
                    HStack(spacing: 10) {
                        ForEach(drawingColors, id: \.self) { color in
                            Button {
                                drawingColor = color
                            } label: {
                                Circle()
                                    .fill(Color(uiColor: color))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(
                                                drawingColor == color
                                                    ? EpochPalette.rose : Color.clear,
                                                lineWidth: 3
                                            )
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let selectedLayer {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Selected layer")
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(EpochPalette.cocoa)

                        HStack(spacing: 12) {
                            if selectedLayer.content.isTextLayer {
                                Button("Edit Text") {
                                    onEditSelectedText()
                                }
                                .buttonStyle(EpochSecondaryButtonStyle())
                            }

                            Button("Remove Layer", role: .destructive) {
                                onDeleteSelection()
                            }
                            .buttonStyle(EpochSecondaryButtonStyle())
                        }
                    }
                }

                HStack(spacing: 12) {
                    if board.baseAsset != nil {
                        Button("Remove Base") {
                            board.baseAsset = nil
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())
                    }

                    if !board.drawingData.isEmpty {
                        Button("Clear Drawing", role: .destructive) {
                            board.drawingData = Data()
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())
                    }

                    if board.hasContent {
                        Button("Clear Board", role: .destructive) {
                            board = VisionBoardDraft()
                            selectedLayerID = nil
                            isDrawingEnabled = false
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())
                    }
                }
            }
        }
    }

    private func stopDrawingIfNeeded() {
        guard isDrawingEnabled else { return }
        isDrawingEnabled = false
        selectedLayerID = nil
    }
}

/// The vertical sidebar shown beside the canvas in landscape. Same tools as the
/// portrait control panel, laid out as a scrollable column of full-width rows.
private struct VisionBoardToolRail: View {
    @Binding var board: VisionBoardDraft
    @Binding var selectedLayerID: UUID?
    @Binding var isDrawingEnabled: Bool
    @Binding var drawingColor: UIColor
    @Binding var basePhotoItem: PhotosPickerItem?
    @Binding var overlayPhotoItems: [PhotosPickerItem]
    @Binding var stickerItem: PhotosPickerItem?

    let progressLabel: String?
    let onAddText: () -> Void
    let onEditSelectedText: () -> Void
    let onDeleteSelection: () -> Void

    private let drawingColors: [UIColor] = [
        .systemYellow, .systemPink, .systemMint, .systemOrange, .white, .black,
    ]

    private var selectedLayer: VisionBoardLayer? {
        guard let selectedLayerID else { return nil }
        return board.layers.first(where: { $0.id == selectedLayerID })
    }

    private var hasCanvasActions: Bool {
        board.baseAsset != nil || !board.drawingData.isEmpty || board.hasContent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                EpochEyebrow("Cover tools")
                Spacer(minLength: 0)
                if let progressLabel {
                    ProgressView()
                        .controlSize(.small)
                        .tint(EpochPalette.rose)
                        .accessibilityLabel(progressLabel)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    addGroup
                    drawGroup
                    if let selectedLayer {
                        selectionGroup(for: selectedLayer)
                    }
                    if hasCanvasActions {
                        canvasGroup
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 18)
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(EpochCardSurface())
    }

    private var addGroup: some View {
        toolGroup("Add") {
            PhotosPicker(selection: $basePhotoItem, matching: .images) {
                RailRow(
                    icon: "photo.fill",
                    title: board.baseAsset == nil ? "Base photo" : "Change base"
                )
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture().onEnded { stopDrawingIfNeeded() })

            PhotosPicker(
                selection: $overlayPhotoItems, maxSelectionCount: 6, matching: .images
            ) {
                RailRow(icon: "photo.on.rectangle.angled", title: "Add image")
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture().onEnded { stopDrawingIfNeeded() })

            PhotosPicker(selection: $stickerItem, matching: .images) {
                RailRow(icon: "sparkles", title: "Add sticker")
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture().onEnded { stopDrawingIfNeeded() })

            Button {
                stopDrawingIfNeeded()
                onAddText()
            } label: {
                RailRow(icon: "textformat", title: "Add text")
            }
            .buttonStyle(.plain)
        }
    }

    private var drawGroup: some View {
        toolGroup("Draw") {
            Button {
                isDrawingEnabled.toggle()
                selectedLayerID = nil
            } label: {
                RailRow(
                    icon: isDrawingEnabled ? "hand.draw.fill" : "hand.draw",
                    title: isDrawingEnabled ? "Drawing on" : "Draw",
                    isActive: isDrawingEnabled
                )
            }
            .buttonStyle(.plain)

            if isDrawingEnabled {
                HStack(spacing: 10) {
                    ForEach(drawingColors, id: \.self) { color in
                        Button {
                            drawingColor = color
                        } label: {
                            Circle()
                                .fill(Color(uiColor: color))
                                .frame(width: 30, height: 30)
                                .overlay {
                                    Circle().strokeBorder(
                                        drawingColor == color
                                            ? EpochPalette.rose : Color.black.opacity(0.1),
                                        lineWidth: drawingColor == color ? 3 : 1
                                    )
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
            }
        }
    }

    private func selectionGroup(for layer: VisionBoardLayer) -> some View {
        toolGroup("Selected layer") {
            if layer.content.isTextLayer {
                Button(action: onEditSelectedText) {
                    RailRow(icon: "textformat", title: "Edit text")
                }
                .buttonStyle(.plain)
            }

            Button(role: .destructive, action: onDeleteSelection) {
                RailRow(icon: "trash", title: "Remove layer", tint: EpochPalette.rose)
            }
            .buttonStyle(.plain)
        }
    }

    private var canvasGroup: some View {
        toolGroup("Canvas") {
            if board.baseAsset != nil {
                Button {
                    board.baseAsset = nil
                } label: {
                    RailRow(icon: "photo.badge.arrow.down", title: "Remove base")
                }
                .buttonStyle(.plain)
            }

            if !board.drawingData.isEmpty {
                Button(role: .destructive) {
                    board.drawingData = Data()
                } label: {
                    RailRow(icon: "eraser", title: "Clear drawing", tint: EpochPalette.rose)
                }
                .buttonStyle(.plain)
            }

            if board.hasContent {
                Button(role: .destructive) {
                    board = VisionBoardDraft()
                    selectedLayerID = nil
                    isDrawingEnabled = false
                } label: {
                    RailRow(icon: "trash.slash", title: "Clear board", tint: EpochPalette.rose)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func toolGroup<Content: View>(
        _ title: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.epochEyebrow)
                .tracking(1.5)
                .foregroundStyle(EpochPalette.cocoa.opacity(0.7))

            content()
        }
    }

    private func stopDrawingIfNeeded() {
        guard isDrawingEnabled else { return }
        isDrawingEnabled = false
        selectedLayerID = nil
    }
}

private struct RailRow: View {
    let icon: String
    let title: String
    var tint: Color = EpochPalette.ink
    var isActive: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: EpochMetrics.control, style: .continuous)

        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isActive ? .white : EpochPalette.rose)
                .frame(width: 24, height: 24)

            Text(title)
                .font(.epochSubheadline.weight(.semibold))
                .foregroundStyle(isActive ? .white : tint)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                if isActive {
                    EpochCoralMeshFill()
                } else {
                    Color.white.opacity(0.72)
                }
            }
            .clipShape(shape)
        }
        .overlay {
            shape.strokeBorder(
                isActive ? Color.white.opacity(0.25) : EpochPalette.peach.opacity(0.4),
                lineWidth: 1
            )
        }
        .shadow(
            color: isActive ? EpochPalette.rose.opacity(0.28) : .clear,
            radius: 10, y: 6
        )
    }
}

private struct VisionBoardTextEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialText: String
    let initialColor: UIColor
    let onSave: (String, UIColor) -> Void

    @State private var text: String
    @State private var selectedColor: UIColor

    init(
        title: String,
        initialText: String,
        initialColor: UIColor,
        onSave: @escaping (String, UIColor) -> Void
    ) {
        self.title = title
        self.initialText = initialText
        self.initialColor = initialColor
        self.onSave = onSave
        _text = State(initialValue: initialText)
        _selectedColor = State(initialValue: initialColor)
    }

    private let palette: [UIColor] = [
        .white,
        .systemYellow,
        .systemPink,
        .systemMint,
        .systemOrange,
        .black,
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Text") {
                    TextField("Add a phrase", text: $text, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Color") {
                    HStack(spacing: 12) {
                        ForEach(palette, id: \.self) { color in
                            Button {
                                selectedColor = color
                            } label: {
                                Circle()
                                    .fill(Color(uiColor: color))
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(
                                                selectedColor == color ? Color.orange : Color.clear,
                                                lineWidth: 3
                                            )
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(text, selectedColor)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct VisionBoardDrawingCanvas: UIViewRepresentable {
    @Binding var drawingData: Data

    let isDrawingEnabled: Bool
    let drawingColor: UIColor

    func makeCoordinator() -> Coordinator {
        Coordinator(drawingData: $drawingData)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvasView = PKCanvasView()
        canvasView.backgroundColor = .clear
        canvasView.delegate = context.coordinator
        canvasView.drawingPolicy = .anyInput
        canvasView.isOpaque = false
        canvasView.isScrollEnabled = false
        canvasView.minimumZoomScale = 1
        canvasView.maximumZoomScale = 1
        canvasView.tool = PKInkingTool(.marker, color: drawingColor, width: 12)
        return canvasView
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        if uiView.drawing.dataRepresentation() != drawingData {
            uiView.drawing = (try? PKDrawing(data: drawingData)) ?? PKDrawing()
        }
        uiView.tool = PKInkingTool(.marker, color: drawingColor, width: 12)
        uiView.isUserInteractionEnabled = isDrawingEnabled
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        @Binding private var drawingData: Data

        init(drawingData: Binding<Data>) {
            _drawingData = drawingData
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            drawingData = canvasView.drawing.dataRepresentation()
        }
    }
}

private enum VisionBoardRenderer {
    static let outputSize = CGSize(width: 768, height: 576)

    static func makeCoverData(from board: VisionBoardDraft) -> Data? {
        guard board.hasContent else { return nil }

        let sourceSize = normalizedCanvasSize(from: board.canvasSize)
        let renderer = UIGraphicsImageRenderer(size: outputSize)
        let image = renderer.image { context in
            let scaleX = outputSize.width / sourceSize.width
            let scaleY = outputSize.height / sourceSize.height

            context.cgContext.saveGState()
            context.cgContext.scaleBy(x: scaleX, y: scaleY)

            drawBackground(in: context.cgContext, size: sourceSize)

            if let baseAsset = board.baseAsset {
                drawAspectFillImage(baseAsset.previewImage, in: context.cgContext, size: sourceSize)
            }

            for layer in board.layers {
                draw(layer: layer, in: context.cgContext, canvasSize: sourceSize)
            }

            if let drawing = try? PKDrawing(data: board.drawingData) {
                let drawingImage = drawing.image(
                    from: CGRect(origin: .zero, size: sourceSize),
                    scale: 1
                )
                drawingImage.draw(in: CGRect(origin: .zero, size: sourceSize))
            }

            context.cgContext.restoreGState()
        }

        return image.jpegData(compressionQuality: 0.74)
    }

    private static func normalizedCanvasSize(from size: CGSize) -> CGSize {
        guard size.width > 1, size.height > 1 else { return outputSize }
        return size
    }

    private static func drawBackground(in context: CGContext, size: CGSize) {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = EpochCoralGradient.uiColors.map(\.cgColor) as CFArray
        guard
            let gradient = CGGradient(
                colorsSpace: colorSpace,
                colors: colors,
                locations: EpochCoralGradient.locations
            )
        else {
            context.setFillColor(UIColor.systemBackground.cgColor)
            context.fill(CGRect(origin: .zero, size: size))
            return
        }

        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: 0),
            end: CGPoint(x: size.width, y: size.height),
            options: []
        )
    }

    private static func drawAspectFillImage(_ image: UIImage, in context: CGContext, size: CGSize) {
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return }

        let scale = max(size.width / imageSize.width, size.height / imageSize.height)
        let scaledSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let rect = CGRect(
            x: (size.width - scaledSize.width) / 2,
            y: (size.height - scaledSize.height) / 2,
            width: scaledSize.width,
            height: scaledSize.height
        )

        image.draw(in: rect)
        context.setFillColor(UIColor.black.withAlphaComponent(0.04).cgColor)
        context.fill(CGRect(origin: .zero, size: size))
    }

    private static func draw(layer: VisionBoardLayer, in context: CGContext, canvasSize: CGSize) {
        switch layer.content {
        case .image(let imageContent):
            draw(
                imageContent: imageContent, transform: layer.transform, in: context,
                canvasSize: canvasSize)
        case .text(let textContent):
            draw(
                textContent: textContent, transform: layer.transform, in: context,
                canvasSize: canvasSize)
        }
    }

    private static func draw(
        imageContent: VisionBoardLayer.ImageContent,
        transform: VisionBoardTransform,
        in context: CGContext,
        canvasSize: CGSize
    ) {
        let center = CGPoint(
            x: canvasSize.width * transform.center.x,
            y: canvasSize.height * transform.center.y
        )
        let width = max(canvasSize.width * transform.widthRatio * transform.scale, 80)
        let height = width / max(imageContent.aspectRatio, 0.2)
        let rect = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)

        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: transform.rotation.radians)

        if imageContent.kind == .sticker {
            context.setShadow(
                offset: CGSize(width: 0, height: 14), blur: 18,
                color: UIColor.black.withAlphaComponent(0.16).cgColor)
        }

        imageContent.asset.previewImage.draw(in: rect)
        context.restoreGState()
    }

    private static func draw(
        textContent: VisionBoardLayer.TextContent,
        transform: VisionBoardTransform,
        in context: CGContext,
        canvasSize: CGSize
    ) {
        let center = CGPoint(
            x: canvasSize.width * transform.center.x,
            y: canvasSize.height * transform.center.y
        )
        let frameWidth = VisionBoardTextLayout.frameWidth(
            transform: transform,
            canvasSize: canvasSize
        )
        let contentWidth = VisionBoardTextLayout.contentWidth(for: frameWidth)
        let fontSize = VisionBoardTextLayout.fontSize(
            textContent: textContent,
            transform: transform,
            canvasSize: canvasSize
        )

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.lineBreakMode = .byWordWrapping

        let attributes: [NSAttributedString.Key: Any] = [
            .font: VisionBoardTextLayout.uiFont(size: fontSize),
            .foregroundColor: textContent.color,
            .paragraphStyle: paragraphStyle,
        ]
        let attributedText = NSAttributedString(string: textContent.text, attributes: attributes)
        let textBounds = attributedText.boundingRect(
            with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )

        let textRect = CGRect(
            x: (-frameWidth / 2) + VisionBoardTextLayout.horizontalPadding,
            y: -ceil(textBounds.height) / 2,
            width: contentWidth,
            height: ceil(textBounds.height)
        )

        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: transform.rotation.radians)
        context.setShadow(
            offset: CGSize(width: 0, height: 4), blur: 8,
            color: UIColor.black.withAlphaComponent(0.18).cgColor)

        attributedText.draw(
            with: textRect,
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        context.restoreGState()
    }
}

extension VisionBoardTextEditorState.Mode {
    fileprivate var isEditing: Bool {
        if case .edit = self {
            return true
        }
        return false
    }
}

#Preview("Vision Board Editor") {
    VisionBoardEditorView(initialBoard: VisionBoardDraft()) { _ in }
        .preferredColorScheme(.light)
}
