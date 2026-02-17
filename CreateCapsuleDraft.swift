import Foundation
import UIKit

struct CreateCapsuleDraft {
    var title = ""
    var unlockDate = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    var notes: [CapsuleNoteDraft] = [CapsuleNoteDraft()]
    var selectedEventTitle: String?
    var selectedEventSummary: String?
    var recordedAudioURLs: [URL] = []
    var polaroids: [ProcessedVisualAsset] = []
    var stickers: [ProcessedVisualAsset] = []

    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var textNotes: [String] {
        notes
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var capsule: TimeCapsule {
        TimeCapsule(
            title: trimmedTitle,
            unlockDate: unlockDate,
            textNotes: textNotes,
            eventTitle: selectedEventTitle,
            eventSummary: selectedEventSummary,
            polaroidData: polaroids.map(\.data),
            stickerData: stickers.map(\.data),
            audioPaths: recordedAudioURLs
        )
    }
}

struct CapsuleNoteDraft: Identifiable, Hashable {
    let id: UUID
    var text: String

    init(id: UUID = UUID(), text: String = "") {
        self.id = id
        self.text = text
    }
}

struct ProcessedVisualAsset: Identifiable {
    let id: UUID
    let data: Data
    let previewImage: UIImage

    init(id: UUID = UUID(), data: Data, previewImage: UIImage) {
        self.id = id
        self.data = data
        self.previewImage = previewImage
    }
}
