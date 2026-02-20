import PhotosUI
import SwiftUI
import UIKit

enum VisualAssetLoadStyle {
    case original
    case polaroid
    case sticker
}

enum VisualAssetLoader {
    @MainActor
    static func loadAsset(from item: PhotosPickerItem, style: VisualAssetLoadStyle)
        async -> ProcessedVisualAsset?
    {
        guard let sourceData = try? await item.loadTransferable(type: Data.self) else { return nil }

        let processedData: Data?
        switch style {
        case .original:
            processedData = sourceData
        case .polaroid:
            processedData = await VisualMemoryProcessor.shared.makePolaroidData(from: sourceData)
        case .sticker:
            processedData = await VisualMemoryProcessor.shared.makeStickerData(from: sourceData)
        }

        guard let processedData, let previewImage = UIImage(data: processedData) else { return nil }
        return ProcessedVisualAsset(data: processedData, previewImage: previewImage)
    }
}

enum VisualPickerLabelStyle {
    case row
    case chip
}

struct VisualPickerLabel: View {
    let title: String
    let systemImage: String
    var style: VisualPickerLabelStyle = .row

    var body: some View {
        switch style {
        case .row:
            Label(title, systemImage: systemImage)
        case .chip:
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.orange.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
