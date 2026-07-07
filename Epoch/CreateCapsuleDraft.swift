import CoreLocation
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
    var isCustomLocation = false
    var recordedAudioURLs: [URL] = []
    var polaroids: [ProcessedVisualAsset] = []
    var stickers: [ProcessedVisualAsset] = []
    var videoMemories: [DraftVideoMemory] = []
    var visionBoard = VisionBoardDraft()

    init() {}

    @MainActor
    init(capsule: TimeCapsule) {
        title = capsule.title
        capsuleDescription = capsule.capsuleDescription
        unlockDate = max(
            capsule.unlockDate, Calendar.autoupdatingCurrent.startOfDay(for: Date()))
        notes = capsule.textNotes.map { CapsuleNoteDraft(text: $0) }
        if notes.isEmpty {
            notes = [CapsuleNoteDraft()]
        }
        selectedEventTitle = capsule.eventTitle
        selectedEventSummary = capsule.eventSummary
        linkedLocationName = capsule.linkedLocationName
        latitude = capsule.latitude
        longitude = capsule.longitude
        isCustomLocation = capsule.isCustomLocation
        recordedAudioURLs = capsule.resolvedAudioURLs
        polaroids = capsule.polaroidData.enumerated().compactMap { index, data in
            ProcessedVisualAsset(
                data: data,
                caption: capsule.polaroidCaptions.indices.contains(index)
                    ? capsule.polaroidCaptions[index] : ""
            )
        }
        stickers = capsule.stickerData.compactMap { ProcessedVisualAsset(data: $0) }

        if let coverDraftData = capsule.coverDraftData,
            var restoredVisionBoard = VisionBoardDraft(persistedEditorData: coverDraftData)
        {
            restoredVisionBoard.coverImageData = restoredVisionBoard.coverImageData ?? capsule.coverImageData
            visionBoard = restoredVisionBoard
        } else if let coverImageData = capsule.coverImageData {
            visionBoard.coverImageData = coverImageData
            visionBoard.baseAsset = ProcessedVisualAsset(data: coverImageData)
        }
    }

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

    var hasUserContent: Bool {
        !trimmedTitle.isEmpty
            || !trimmedDescription.isEmpty
            || !textNotes.isEmpty
            || selectedEventTitle != nil
            || selectedEventSummary != nil
            || (isCustomLocation && hasCapturedBurialLocation)
            || !recordedAudioURLs.isEmpty
            || !polaroids.isEmpty
            || !stickers.isEmpty
            || !videoMemories.isEmpty
            || visionBoard.hasContent
            || !Calendar.autoupdatingCurrent.isDate(unlockDate, inSameDayAs: Date())
    }

    var coordinate: CLLocationCoordinate2D? {
        get {
            guard let latitude, let longitude else { return nil }
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
        set {
            latitude = newValue?.latitude
            longitude = newValue?.longitude
        }
    }

    var hasCapturedBurialLocation: Bool {
        coordinate != nil
    }

    var burialLocationSummary: String? {
        if let linkedLocationName,
            !linkedLocationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            return linkedLocationName
        }

        guard let coordinate else { return nil }
        return TimeCapsule.formattedCoordinates(for: coordinate)
    }

    mutating func applyBurialLocation(_ location: CapsuleBurialLocation?) {
        linkedLocationName = location?.displayName
        coordinate = location?.coordinate
        isCustomLocation = false
    }

    mutating func applyCustomBurialLocation(_ location: CapsuleBurialLocation) {
        linkedLocationName = location.displayName
        coordinate = location.coordinate
        isCustomLocation = true
    }

    mutating func clearBurialLocation() {
        linkedLocationName = nil
        coordinate = nil
        isCustomLocation = false
    }

    var capsule: TimeCapsule {
        makeCapsule(isDraft: false)
    }

    func makeCapsule(isDraft: Bool) -> TimeCapsule {
        TimeCapsule(
            title: trimmedTitle,
            modifiedDate: Date(),
            unlockDate: unlockDate,
            isDraft: isDraft,
            capsuleDescription: trimmedDescription,
            textNotes: textNotes,
            eventTitle: selectedEventTitle,
            eventSummary: selectedEventSummary,
            linkedLocationName: linkedLocationName,
            latitude: latitude,
            longitude: longitude,
            isCustomLocation: isCustomLocation,
            polaroidData: polaroids.map(\.data),
            polaroidCaptions: polaroids.map {
                $0.caption.trimmingCharacters(in: .whitespacesAndNewlines)
            },
            stickerData: stickers.map(\.data),
            coverImageData: visionBoard.coverImageData,
            coverDraftData: visionBoard.persistedEditorData,
            audioFileNames: recordedAudioURLs.map { $0.lastPathComponent },
            videoFileNames: videoMemories.map(\.storageFileName)
        )
    }

    func apply(to capsule: TimeCapsule, isDraft: Bool) {
        capsule.title = trimmedTitle
        capsule.modifiedDate = Date()
        capsule.unlockDate = unlockDate
        capsule.isDraft = isDraft
        capsule.isOpened = false
        capsule.capsuleDescription = trimmedDescription
        capsule.textNotes = textNotes
        capsule.eventTitle = selectedEventTitle
        capsule.eventSummary = selectedEventSummary
        capsule.linkedLocationName = linkedLocationName
        capsule.latitude = latitude
        capsule.longitude = longitude
        capsule.isCustomLocation = isCustomLocation
        capsule.polaroidData = polaroids.map(\.data)
        capsule.polaroidCaptions = polaroids.map {
            $0.caption.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        capsule.stickerData = stickers.map(\.data)
        capsule.coverImageData = visionBoard.coverImageData
        capsule.coverDraftData = visionBoard.persistedEditorData
        capsule.audioFileNames = recordedAudioURLs.map { $0.lastPathComponent }
        capsule.videoFileNames = videoMemories.map(\.storageFileName)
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
