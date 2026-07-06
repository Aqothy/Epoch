import UIKit

/// One curated memory prepared for display in the AR burst: a pre-downsampled
/// thumbnail for the card texture plus the payload needed by the detail overlay.
struct ARPreviewItem: Identifiable {
    let id: UUID
    let kind: ARPreviewKind
    let title: String
    let thumbnail: UIImage?
    let detailImage: UIImage?
    let noteText: String?
    let mediaURL: URL?
    let overflowCount: Int?

    init(
        id: UUID = UUID(),
        kind: ARPreviewKind,
        title: String,
        thumbnail: UIImage? = nil,
        detailImage: UIImage? = nil,
        noteText: String? = nil,
        mediaURL: URL? = nil,
        overflowCount: Int? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.thumbnail = thumbnail
        self.detailImage = detailImage
        self.noteText = noteText
        self.mediaURL = mediaURL
        self.overflowCount = overflowCount
    }

    /// The RealityKit entity name for this item, used to map tapped entities
    /// back to their preview item.
    var entityName: String {
        "\(kind.rawValue)-\(id.uuidString)"
    }
}
