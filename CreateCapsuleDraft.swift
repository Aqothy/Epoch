import Foundation
import UIKit

struct CreateCapsuleDraft {
    var title = ""
    var capsuleDescription = ""
    var unlockDate = Calendar.autoupdatingCurrent.startOfDay(for: Date())
    var notes: [CapsuleNoteDraft] = [CapsuleNoteDraft()]
    var selectedEventTitle: String?
    var selectedEventSummary: String?
    var linkedLocationName: String?
    var latitude: Double?
    var longitude: Double?
    var recordedAudioURLs: [URL] = []
    var polaroids: [ProcessedVisualAsset] = []
    var stickers: [ProcessedVisualAsset] = []
    var videoMemories: [DraftVideoMemory] = []
    var visionBoard = VisionBoardDraft()

    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedDescription: String {
        capsuleDescription.trimmingCharacters(in: .whitespacesAndNewlines)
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
            capsuleDescription: trimmedDescription,
            textNotes: textNotes,
            eventTitle: selectedEventTitle,
            eventSummary: selectedEventSummary,
            linkedLocationName: linkedLocationName,
            latitude: latitude,
            longitude: longitude,
            polaroidData: polaroids.map(\.data),
            polaroidCaptions: polaroids.map {
                $0.caption.trimmingCharacters(in: .whitespacesAndNewlines)
            },
            stickerData: stickers.map(\.data),
            coverImageData: visionBoard.coverImageData,
            audioFileNames: recordedAudioURLs.map(CapsuleMediaStorage.storedFileName),
            videoFileNames: videoMemories.map(\.storageFileName),
            audioPaths: recordedAudioURLs,
            videoPaths: videoMemories.map(\.url)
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
    var caption: String

    init(id: UUID = UUID(), data: Data, previewImage: UIImage, caption: String = "") {
        self.id = id
        self.data = data
        self.previewImage = previewImage
        self.caption = caption
    }

    @MainActor
    init?(id: UUID = UUID(), data: Data, caption: String = "") {
        guard let previewImage = UIImage(data: data) else { return nil }
        self.init(id: id, data: data, previewImage: previewImage, caption: caption)
    }
}

struct DraftVideoMemory: Identifiable {
    let id: UUID
    let pickerIdentifier: String?
    let url: URL
    let previewImage: UIImage
    let duration: TimeInterval

    var storageFileName: String {
        CapsuleMediaStorage.storedFileName(for: url)
    }

    var durationLabel: String {
        VideoMemorySupport.formattedDuration(duration)
    }

    init(
        id: UUID = UUID(),
        pickerIdentifier: String?,
        url: URL,
        previewImage: UIImage,
        duration: TimeInterval
    ) {
        self.id = id
        self.pickerIdentifier = pickerIdentifier
        self.url = url
        self.previewImage = previewImage
        self.duration = duration
    }

    static func load(id: UUID = UUID(), pickerIdentifier: String?, url: URL) async
        -> DraftVideoMemory
    {
        let metadata = await VideoMemorySupport.loadPreviewAndDuration(for: url)
        return DraftVideoMemory(
            id: id,
            pickerIdentifier: pickerIdentifier,
            url: url,
            previewImage: metadata.previewImage,
            duration: metadata.duration
        )
    }
}
