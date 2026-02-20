import Foundation
import UIKit

struct CreateCapsuleDraft {
    var title = ""
    var unlockDate = Calendar.autoupdatingCurrent.startOfDay(for: Date())
    var notes: [CapsuleNoteDraft] = [CapsuleNoteDraft()]
    var selectedEventTitle: String?
    var selectedEventSummary: String?
    var isLocationLocked = false
    var linkedLocationName: String?
    var latitude: Double?
    var longitude: Double?
    var recordedAudioURLs: [URL] = []
    var polaroids: [ProcessedVisualAsset] = []
    var stickers: [ProcessedVisualAsset] = []
    var visionBoard = VisionBoardDraft()

    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var textNotes: [String] {
        notes
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var hasCapturedBurialLocation: Bool {
        latitude != nil && longitude != nil
    }

    var burialLocationSummary: String? {
        if let linkedLocationName,
            !linkedLocationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            return linkedLocationName
        }

        guard let latitude, let longitude else { return nil }
        return String(format: "%.4f°, %.4f°", latitude, longitude)
    }

    mutating func applyBurialLocation(_ location: CapsuleBurialLocation?) {
        linkedLocationName = location?.displayName
        latitude = location?.latitude
        longitude = location?.longitude
    }

    mutating func clearBurialLocation() {
        linkedLocationName = nil
        latitude = nil
        longitude = nil
    }

    var capsule: TimeCapsule {
        TimeCapsule(
            title: trimmedTitle,
            unlockDate: unlockDate,
            textNotes: textNotes,
            eventTitle: selectedEventTitle,
            eventSummary: selectedEventSummary,
            linkedLocationName: isLocationLocked ? linkedLocationName : nil,
            latitude: isLocationLocked ? latitude : nil,
            longitude: isLocationLocked ? longitude : nil,
            isLocationLocked: isLocationLocked && hasCapturedBurialLocation,
            polaroidData: polaroids.map(\.data),
            stickerData: stickers.map(\.data),
            coverImageData: visionBoard.coverImageData,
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

    @MainActor
    init?(id: UUID = UUID(), data: Data) {
        guard let previewImage = UIImage(data: data) else { return nil }
        self.init(id: id, data: data, previewImage: previewImage)
    }
}
