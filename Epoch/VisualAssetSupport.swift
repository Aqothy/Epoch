import AVFoundation
import AVKit
import CoreTransferable
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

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
        case .original, .polaroid:
            processedData = await VisualMemoryProcessor.shared.makePhotoData(from: sourceData)
        case .sticker:
            processedData = await VisualMemoryProcessor.shared.makeStickerData(from: sourceData)
        }

        guard let processedData else { return nil }
        return LoadedVisualAsset(data: processedData)
    }
}

enum VisualPickerLabelStyle: Equatable {
    case row
    case chip
    case tile
}

struct PickedVideoFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { file in
            SentTransferredFile(file.url)
        } importing: { received in
            let pathExtension =
                received.file.pathExtension.isEmpty
                ? "mov" : received.file.pathExtension
            let copiedURL = URL.temporaryDirectory
                .appending(path: UUID().uuidString)
                .appendingPathExtension(pathExtension)

            if FileManager.default.fileExists(atPath: copiedURL.path) {
                try FileManager.default.removeItem(at: copiedURL)
            }

            try FileManager.default.copyItem(at: received.file, to: copiedURL)
            return Self(url: copiedURL)
        }
    }
}

enum VideoMemorySupport {
    static func loadPreviewAndDuration(for url: URL) async -> (
        previewImage: UIImage,
        duration:
            TimeInterval
    ) {
        let asset = AVURLAsset(url: url)
        let duration = await loadDuration(for: asset)
        let previewImage = await makePreviewImage(for: asset, duration: duration)
        return (previewImage, duration)
    }

    static func loadDuration(for url: URL) async -> TimeInterval {
        await loadDuration(for: AVURLAsset(url: url))
    }

    static func loadDuration(for asset: AVURLAsset) async -> TimeInterval {
        guard let duration = try? await asset.load(.duration) else { return 0 }
        let seconds = duration.seconds
        guard seconds.isFinite, !seconds.isNaN else { return 0 }
        return max(0, seconds)
    }

    // Known issue: for some device-recorded HDR (Dolby Vision) clips this
    // returns solid-black frames even though AVPlayer plays them fine.
    // Forcing SDR, `.matchSource`, an AVPlayerItemVideoOutput fallback, and
    // a BT.709 video composition were all tried and the device still
    // produced black frames, so the machinery was removed. Only the
    // create-capsule flow uses this preview; the AR video card doesn't
    // extract frames at all (deliberately a black panel + play badge).
    private static func makePreviewImage(for asset: AVURLAsset, duration: TimeInterval) async
        -> UIImage
    {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 960, height: 960)

        let sampleTime =
            duration.isFinite && duration > 0
            ? min(duration * 0.2, 3)
            : 0
        let time = CMTime(seconds: sampleTime, preferredTimescale: 600)

        guard let cgImage = try? await generator.image(at: time).image else {
            return placeholderImage()
        }

        return UIImage(cgImage: cgImage)
    }

    static func formattedDuration(_ duration: TimeInterval) -> String {
        let totalSeconds = max(Int(duration.rounded()), 0)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        let paddedSeconds = seconds.formatted(.number.precision(.integerLength(2)))
        return "\(minutes):\(paddedSeconds)"
    }

    private static func placeholderImage() -> UIImage {
        let size = CGSize(width: 960, height: 540)
        let renderer = UIGraphicsImageRenderer(size: size)
        let configuration = UIImage.SymbolConfiguration(pointSize: 132, weight: .bold)
        let symbol = UIImage(systemName: "video.fill", withConfiguration: configuration)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)

        return renderer.image { context in
            let cg = context.cgContext
            let colors = [
                UIColor(red: 0.96, green: 0.67, blue: 0.52, alpha: 1).cgColor,
                UIColor(red: 0.82, green: 0.40, blue: 0.35, alpha: 1).cgColor,
            ]
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors as CFArray,
                locations: [0, 1]
            )

            if let gradient {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }

            let iconSize = CGSize(width: 164, height: 132)
            let iconOrigin = CGPoint(
                x: (size.width - iconSize.width) / 2,
                y: (size.height - iconSize.height) / 2
            )
            symbol?.draw(in: CGRect(origin: iconOrigin, size: iconSize))
        }
    }
}

struct EpochVideoPlayer: View {
    let url: URL
    var durationLabel: String? = nil

    @State private var player: AVPlayer?
    @State private var loadedURL: URL?

    var body: some View {
        Group {
            if let player {
                VideoPlayer(player: player)
                    .clipShape(.rect(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.clear)
                    .overlay {
                        EpochCoralMeshFill()
                            .clipShape(.rect(cornerRadius: 22))
                    }
                    .overlay {
                        Image(systemName: "video.fill")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .overlay(alignment: .topTrailing) {
                        if let durationLabel {
                            Text(durationLabel)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.55))
                                .clipShape(.capsule)
                                .padding(12)
                        }
                    }
            }
        }
        .aspectRatio(16 / 10, contentMode: .fit)
        .task(id: url) {
            guard loadedURL != url else { return }
            player?.pause()
            player = AVPlayer(url: url)
            loadedURL = url
        }
        .onDisappear {
            player?.pause()
            player = nil
            loadedURL = nil
        }
    }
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
                .clipShape(.rect(cornerRadius: 14))
        case .tile:
            VStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(EpochPalette.rose)
                    .frame(height: 24)

                Text(title)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(.white.opacity(0.85), in: .rect(cornerRadius: EpochMetrics.tile))
            .overlay {
                RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous)
                    .strokeBorder(EpochPalette.peach.opacity(0.5), lineWidth: 1)
            }
        }
    }
}

struct VisualAssetPickerButton: View {
    @Binding var selection: PhotosPickerItem?

    let title: String
    let systemImage: String
    var matching: PHPickerFilter = .images
    var labelStyle: VisualPickerLabelStyle = .row
    var onTrigger: (() -> Void)? = nil

    var body: some View {
        Group {
            if labelStyle == .chip {
                picker.buttonStyle(.plain)
            } else {
                picker.buttonStyle(EpochSecondaryButtonStyle())
            }
        }
    }

    private var picker: some View {
        PhotosPicker(selection: $selection, matching: matching) {
            VisualPickerLabel(title: title, systemImage: systemImage, style: labelStyle)
        }
        .simultaneousGesture(
            TapGesture().onEnded {
                onTrigger?()
            }
        )
    }
}

struct VisualAssetMultiPickerButton: View {
    @Binding var selection: [PhotosPickerItem]

    let title: String
    let systemImage: String
    var maxSelectionCount: Int? = nil
    var matching: PHPickerFilter = .images
    var labelStyle: VisualPickerLabelStyle = .row
    var onTrigger: (() -> Void)? = nil

    var body: some View {
        Group {
            if labelStyle == .row {
                picker.buttonStyle(EpochSecondaryButtonStyle())
            } else {
                picker.buttonStyle(.plain)
            }
        }
    }

    private var picker: some View {
        PhotosPicker(
            selection: $selection,
            maxSelectionCount: maxSelectionCount,
            matching: matching
        ) {
            VisualPickerLabel(title: title, systemImage: systemImage, style: labelStyle)
        }
        .simultaneousGesture(
            TapGesture().onEnded {
                onTrigger?()
            }
        )
    }
}
