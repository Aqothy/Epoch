import SwiftUI
import UIKit

/// Decoded covers; the system evicts them under memory pressure.
private let coverCache = NSCache<NSString, UIImage>()

/// A capsule's cover, downsampled off the main actor and cached so scrolling
/// lists never decode full-size images while rendering.
struct CapsuleCoverThumbnail<Placeholder: View>: View {
    let capsule: TimeCapsule
    var maxPixelSize = 960
    @ViewBuilder let placeholder: Placeholder

    @State private var image: UIImage?

    private var cacheKey: NSString {
        "\(capsule.id)-\(capsule.modifiedDate.timeIntervalSinceReferenceDate)-\(maxPixelSize)" as NSString
    }

    var body: some View {
        Group {
            if let image = image ?? coverCache.object(forKey: cacheKey) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .task(id: cacheKey) {
            let key = cacheKey
            if let cached = coverCache.object(forKey: key) {
                image = cached
            } else if let data = capsule.coverImageData,
                let thumbnail = await VisualMemoryProcessor.shared.makeThumbnail(
                    from: data, maxPixelSize: maxPixelSize)
            {
                coverCache.setObject(thumbnail, forKey: key)
                image = thumbnail
            } else {
                image = nil
            }
        }
    }
}
