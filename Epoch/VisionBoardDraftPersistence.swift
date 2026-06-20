import Foundation
import SwiftUI
import UIKit

extension VisionBoardDraft {
    var persistedEditorData: Data? {
        guard hasContent else { return nil }
        return try? JSONEncoder().encode(PersistedVisionBoardDraft(self))
    }

    @MainActor
    init?(persistedEditorData data: Data) {
        guard let persistedDraft = try? JSONDecoder().decode(
            PersistedVisionBoardDraft.self,
            from: data
        ) else {
            return nil
        }
        self = persistedDraft.makeDraft()
    }
}

private struct PersistedVisionBoardDraft: Codable {
    var baseAsset: PersistedVisualAsset?
    var layers: [PersistedVisionBoardLayer]
    var drawingData: Data
    var coverImageData: Data?

    @MainActor
    init(_ draft: VisionBoardDraft) {
        if let baseAsset = draft.baseAsset {
            self.baseAsset = PersistedVisualAsset(baseAsset)
        } else {
            self.baseAsset = nil
        }

        var persistedLayers: [PersistedVisionBoardLayer] = []
        persistedLayers.reserveCapacity(draft.layers.count)
        for layer in draft.layers {
            persistedLayers.append(PersistedVisionBoardLayer(layer))
        }
        layers = persistedLayers
        drawingData = draft.drawingData
        coverImageData = draft.coverImageData
    }

    @MainActor
    func makeDraft() -> VisionBoardDraft {
        VisionBoardDraft(
            baseAsset: baseAsset?.makeAsset(),
            layers: layers.compactMap { $0.makeLayer() },
            drawingData: drawingData,
            coverImageData: coverImageData
        )
    }
}

private struct PersistedVisualAsset: Codable {
    var id: UUID
    var data: Data

    init(_ asset: ProcessedVisualAsset) {
        id = asset.id
        data = asset.data
    }

    @MainActor
    func makeAsset() -> ProcessedVisualAsset? {
        ProcessedVisualAsset(id: id, data: data)
    }
}

private struct PersistedVisionBoardLayer: Codable {
    var id: UUID
    var transform: PersistedVisionBoardTransform
    var content: PersistedVisionBoardLayerContent

    init(_ layer: VisionBoardLayer) {
        id = layer.id
        transform = PersistedVisionBoardTransform(layer.transform)
        content = PersistedVisionBoardLayerContent(layer.content)
    }

    @MainActor
    func makeLayer() -> VisionBoardLayer? {
        switch content {
        case .image(let imageContent):
            guard let asset = imageContent.asset.makeAsset() else { return nil }
            return VisionBoardLayer(
                id: id,
                transform: transform.visionBoardTransform,
                content: .image(
                    VisionBoardLayer.ImageContent(
                        asset: asset,
                        aspectRatio: imageContent.aspectRatio,
                        kind: imageContent.kind.visionBoardKind
                    )
                )
            )
        case .text(let textContent):
            return VisionBoardLayer(
                id: id,
                transform: transform.visionBoardTransform,
                content: .text(
                    VisionBoardLayer.TextContent(
                        text: textContent.text,
                        color: textContent.color.uiColor,
                        fontSizeRatio: textContent.fontSizeRatio
                    )
                )
            )
        }
    }
}

private enum PersistedVisionBoardLayerContent: Codable {
    private enum CodingKeys: String, CodingKey {
        case kind
        case image
        case text
    }

    private enum Kind: String, Codable {
        case image
        case text
    }

    case image(PersistedVisionBoardImageContent)
    case text(PersistedVisionBoardTextContent)

    init(_ content: VisionBoardLayer.Content) {
        switch content {
        case .image(let imageContent):
            self = .image(PersistedVisionBoardImageContent(imageContent))
        case .text(let textContent):
            self = .text(PersistedVisionBoardTextContent(textContent))
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(Kind.self, forKey: .kind)

        switch kind {
        case .image:
            self = .image(try container.decode(PersistedVisionBoardImageContent.self, forKey: .image))
        case .text:
            self = .text(try container.decode(PersistedVisionBoardTextContent.self, forKey: .text))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .image(let imageContent):
            try container.encode(Kind.image, forKey: .kind)
            try container.encode(imageContent, forKey: .image)
        case .text(let textContent):
            try container.encode(Kind.text, forKey: .kind)
            try container.encode(textContent, forKey: .text)
        }
    }
}

private struct PersistedVisionBoardImageContent: Codable {
    var asset: PersistedVisualAsset
    var aspectRatio: CGFloat
    var kind: PersistedVisionBoardImageKind

    init(_ content: VisionBoardLayer.ImageContent) {
        asset = PersistedVisualAsset(content.asset)
        aspectRatio = content.aspectRatio
        kind = PersistedVisionBoardImageKind(content.kind)
    }
}

private enum PersistedVisionBoardImageKind: String, Codable {
    case photo
    case sticker

    init(_ kind: VisionBoardLayer.ImageContent.Kind) {
        switch kind {
        case .photo:
            self = .photo
        case .sticker:
            self = .sticker
        }
    }

    var visionBoardKind: VisionBoardLayer.ImageContent.Kind {
        switch self {
        case .photo:
            .photo
        case .sticker:
            .sticker
        }
    }
}

private struct PersistedVisionBoardTextContent: Codable {
    var text: String
    var color: PersistedVisionBoardColor
    var fontSizeRatio: CGFloat

    init(_ content: VisionBoardLayer.TextContent) {
        text = content.text
        color = PersistedVisionBoardColor(content.color)
        fontSizeRatio = content.fontSizeRatio
    }
}

private struct PersistedVisionBoardColor: Codable {
    var red: CGFloat
    var green: CGFloat
    var blue: CGFloat
    var alpha: CGFloat

    init(_ color: UIColor) {
        var red: CGFloat = 1
        var green: CGFloat = 1
        var blue: CGFloat = 1
        var alpha: CGFloat = 1
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: alpha)
    }
}

private struct PersistedVisionBoardTransform: Codable {
    var centerX: CGFloat
    var centerY: CGFloat
    var scale: CGFloat
    var rotationRadians: Double
    var widthRatio: CGFloat

    init(_ transform: VisionBoardTransform) {
        centerX = transform.center.x
        centerY = transform.center.y
        scale = transform.scale
        rotationRadians = transform.rotation.radians
        widthRatio = transform.widthRatio
    }

    var visionBoardTransform: VisionBoardTransform {
        VisionBoardTransform(
            center: CGPoint(x: centerX, y: centerY),
            scale: scale,
            rotation: Angle(radians: rotationRadians),
            widthRatio: widthRatio
        )
    }
}
