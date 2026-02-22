import PhotosUI
import SwiftUI

enum VisualAssetLoadStyle {
    case original
    case polaroid
    case sticker
}

struct LoadedVisualAsset: Sendable {
    let data: Data
}

enum VisualAssetLoader {
    static func loadAsset(from item: PhotosPickerItem, style: VisualAssetLoadStyle)
        async -> LoadedVisualAsset?
    {
        guard let sourceData = try? await item.loadTransferable(type: Data.self) else { return nil }

        let processedData: Data?
        switch style {
        case .original:
            processedData = await VisualMemoryProcessor.shared.makePhotoData(from: sourceData)
        case .polaroid:
            processedData = await VisualMemoryProcessor.shared.makePolaroidData(from: sourceData)
        case .sticker:
            processedData = await VisualMemoryProcessor.shared.makeStickerData(from: sourceData)
        }

        guard let processedData else { return nil }
        return LoadedVisualAsset(data: processedData)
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
                .foregroundStyle(EpochPalette.ink)
                .background(EpochPalette.cream.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
