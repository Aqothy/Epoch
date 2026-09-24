import SwiftUI
import UIKit

/// Selects a representative sample of a capsule's memories for the AR burst and
/// prepares a pre-downsampled texture image for each item. Photos, notes,
/// videos, and audio are capped per type in that priority order; when anything
/// was truncated a single "+N more" card is appended. Stickers never become
/// cards — they are burst decoration only.
enum ARMemoryCurator {
    static let maxPhotoCount = 5
    static let maxNoteCount = 3
    static let maxVideoCount = 2
    static let maxAudioCount = 2

    /// Longest allowed side of any texture handed to RealityKit, in pixels.
    static let maxTextureDimension: CGFloat = 512

    static func curate(from capsule: TimeCapsule) async -> [ARPreviewItem] {
        let photos = capsule.polaroidMemories
        let notes = capsule.textNotes.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let videos = capsule.videoMemories
        let audioURLs = capsule.resolvedAudioURLs

        var items: [ARPreviewItem] = []

        for photo in photos.prefix(maxPhotoCount) {
            items.append(
                ARPreviewItem(
                    kind: .photo,
                    title: photo.caption.isEmpty ? "Photo" : photo.caption,
                    thumbnail: polaroidThumbnail(for: photo),
                    detailImage: photo.image
                )
            )
        }

        for note in notes.prefix(maxNoteCount) {
            items.append(
                ARPreviewItem(
                    kind: .note,
                    title: "Note",
                    thumbnail: noteThumbnail(for: note),
                    noteText: note
                )
            )
        }

        for video in videos.prefix(maxVideoCount) {
            let preview = await VideoMemorySupport.loadPreviewAndDuration(for: video.url)
            items.append(
                ARPreviewItem(
                    kind: .video,
                    title: "Video",
                    thumbnail: videoThumbnail(
                        frame: preview.previewImage, duration: preview.duration),
                    mediaURL: video.url
                )
            )
        }

        for (index, url) in audioURLs.prefix(maxAudioCount).enumerated() {
            items.append(
                ARPreviewItem(
                    kind: .audio,
                    title: "Voice memo \(index + 1)",
                    mediaURL: url
                )
            )
        }

        let overflowCount =
            max(0, photos.count - maxPhotoCount)
            + max(0, notes.count - maxNoteCount)
            + max(0, videos.count - maxVideoCount)
            + max(0, audioURLs.count - maxAudioCount)

        if overflowCount > 0 {
            items.append(
                ARPreviewItem(
                    kind: .more,
                    title: "+\(overflowCount) more",
                    thumbnail: moreThumbnail(count: overflowCount),
                    overflowCount: overflowCount
                )
            )
        }

        return items
    }

    // Every image produced here stays within `maxTextureDimension` on its
    // longest side.

    /// Polaroid-style composite: white frame, aspect-filled photo, and the
    /// caption strip when a caption exists. Drawing into the fixed-size canvas
    /// is also what downsamples the source photo.
    private static func polaroidThumbnail(for memory: CapsulePolaroidMemory) -> UIImage {
        let canvasSize = CGSize(width: 430, height: 512)
        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: pixelExactFormat())

        return renderer.image { context in
            UIColor(red: 0.99, green: 0.98, blue: 0.96, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: canvasSize))

            let photoRect = CGRect(x: 24, y: 24, width: 382, height: 382)
            drawAspectFill(memory.image, in: photoRect, context: context)

            let caption = memory.caption.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !caption.isEmpty else { return }

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.lineBreakMode = .byTruncatingTail

            let captionRect = CGRect(x: 24, y: 424, width: 382, height: 56)
            (caption as NSString).draw(
                in: captionRect,
                withAttributes: [
                    .font: roundedFont(size: 36, weight: .semibold),
                    .foregroundColor: UIColor(red: 0.35, green: 0.28, blue: 0.22, alpha: 1),
                    .paragraphStyle: paragraph,
                ]
            )
        }
    }

    /// Sticky-note preview (first ~4 lines + "tap to read") rendered from
    /// SwiftUI via `ImageRenderer`.
    private static func noteThumbnail(for text: String) -> UIImage? {
        let renderer = ImageRenderer(content: ARNoteCardPreview(text: text))
        renderer.scale = 1
        return renderer.uiImage
    }

    /// Video card: a preview frame under a centered play badge and a
    /// duration pill.
    private static func videoThumbnail(frame: UIImage, duration: TimeInterval) -> UIImage {
        let canvasSize = CGSize(width: 512, height: 366)
        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: pixelExactFormat())

        return renderer.image { context in
            let canvasRect = CGRect(origin: .zero, size: canvasSize)
            drawAspectFill(frame, in: canvasRect, context: context)
            // Dim the frame slightly so the white badge reads on bright shots.
            UIColor.black.withAlphaComponent(0.2).setFill()
            context.fill(canvasRect, blendMode: .normal)

            let badgeConfiguration = UIImage.SymbolConfiguration(pointSize: 92, weight: .semibold)
            if let badge = UIImage(
                systemName: "play.circle.fill", withConfiguration: badgeConfiguration)?
                .withTintColor(.white, renderingMode: .alwaysOriginal)
            {
                let badgeRect = CGRect(
                    x: canvasRect.midX - badge.size.width / 2,
                    y: canvasRect.midY - badge.size.height / 2,
                    width: badge.size.width,
                    height: badge.size.height
                )
                badge.draw(in: badgeRect)
            }

            let durationText = VideoMemorySupport.formattedDuration(duration) as NSString
            let durationFont = roundedFont(size: 30, weight: .semibold)
            let textSize = durationText.size(withAttributes: [.font: durationFont])
            let pillRect = CGRect(
                x: canvasSize.width - textSize.width - 52,
                y: canvasSize.height - textSize.height - 40,
                width: textSize.width + 32,
                height: textSize.height + 16
            )

            UIColor.black.withAlphaComponent(0.55).setFill()
            UIBezierPath(roundedRect: pillRect, cornerRadius: pillRect.height / 2).fill()

            durationText.draw(
                at: CGPoint(x: pillRect.minX + 16, y: pillRect.minY + 8),
                withAttributes: [.font: durationFont, .foregroundColor: UIColor.white]
            )
        }
    }

    /// "+N more" overflow card rendered from SwiftUI via `ImageRenderer`.
    private static func moreThumbnail(count: Int) -> UIImage? {
        let renderer = ImageRenderer(content: ARMoreCardPreview(count: count))
        renderer.scale = 1
        return renderer.uiImage
    }

    /// A renderer format pinned to scale 1 so canvas points equal texture
    /// pixels; the default screen scale would triple every texture size.
    /// The range is pinned to standard too: drawing an HDR video frame would
    /// otherwise switch the renderer to a 16-bit extended-range image, and
    /// every card texture should be plain 8-bit sRGB like the photo cards.
    private static func pixelExactFormat() -> UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return format
    }

    private static func drawAspectFill(
        _ image: UIImage,
        in rect: CGRect,
        context: UIGraphicsImageRendererContext
    ) {
        guard image.size.width > 0, image.size.height > 0 else { return }

        let scale = max(rect.width / image.size.width, rect.height / image.size.height)
        let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let drawRect = CGRect(
            x: rect.midX - drawSize.width / 2,
            y: rect.midY - drawSize.height / 2,
            width: drawSize.width,
            height: drawSize.height
        )

        context.cgContext.saveGState()
        context.cgContext.clip(to: rect)
        image.draw(in: drawRect)
        context.cgContext.restoreGState()
    }

    private static func roundedFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}
