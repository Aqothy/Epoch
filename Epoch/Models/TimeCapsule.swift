import CoreLocation
import Foundation
import SwiftData
import UIKit

struct CapsulePolaroidMemory: Identifiable {
    let id: Int
    let image: UIImage
    let caption: String
}

struct CapsuleVideoMemory: Identifiable {
    let id: Int
    let url: URL
}

@Model
class TimeCapsule {
    var id: UUID
    var title: String
    var creationDate: Date
    var modifiedDate: Date = Date()
    var unlockDate: Date
    var isDraft: Bool = false
    var isOpened: Bool

    var capsuleDescription: String
    var textNotes: [String]
    var eventTitle: String?
    var eventSummary: String?
    var linkedLocationName: String?
    var latitude: Double?
    var longitude: Double?
    var isCustomLocation: Bool = false

    var polaroidData: [Data]
    var polaroidCaptions: [String]
    var stickerData: [Data]
    var coverImageData: Data?
    var coverDraftData: Data?
    var audioFileNames: [String]
    var videoFileNames: [String]

    /// Public-database record name when this capsule has an active share link.
    var sharedRecordName: String? = nil

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var hasBurialLocation: Bool {
        coordinate != nil
    }

    var displayTitle: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? "Untitled capsule" : trimmedTitle
    }

    var isDateUnlocked: Bool {
        unlockDate <= Date()
    }

    var isSealed: Bool {
        !isDraft && !isOpened && !isDateUnlocked
    }

    var coverImage: UIImage? {
        guard let coverImageData else { return nil }
        return UIImage(data: coverImageData)
    }

    var polaroidMemories: [CapsulePolaroidMemory] {
        polaroidData.enumerated().compactMap { index, data in
            guard let image = UIImage(data: data) else { return nil }
            return CapsulePolaroidMemory(
                id: index,
                image: image,
                caption: polaroidCaptions.indices.contains(index) ? polaroidCaptions[index] : ""
            )
        }
    }

    var videoMemories: [CapsuleVideoMemory] {
        resolvedVideoURLs.enumerated().map { index, url in
            CapsuleVideoMemory(id: index, url: url)
        }
    }

    var resolvedAudioURLs: [URL] {
        CapsuleMediaStorage.resolveURLs(fileNames: audioFileNames, kind: .audio)
    }

    var resolvedVideoURLs: [URL] {
        CapsuleMediaStorage.resolveURLs(fileNames: videoFileNames, kind: .video)
    }

    var locationSummary: String? {
        if let linkedLocationName,
            !linkedLocationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            return linkedLocationName
        }

        guard let coordinate else { return nil }
        return Self.formattedCoordinates(for: coordinate)
    }

    init(
        id: UUID = UUID(),
        title: String,
        creationDate: Date = Date(),
        modifiedDate: Date = Date(),
        unlockDate: Date,
        isDraft: Bool = false,
        isOpened: Bool = false,
        capsuleDescription: String = "",
        textNotes: [String] = [],
        eventTitle: String? = nil,
        eventSummary: String? = nil,
        linkedLocationName: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        isCustomLocation: Bool = false,
        polaroidData: [Data] = [],
        polaroidCaptions: [String] = [],
        stickerData: [Data] = [],
        coverImageData: Data? = nil,
        coverDraftData: Data? = nil,
        audioFileNames: [String] = [],
        videoFileNames: [String] = []
    ) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.modifiedDate = modifiedDate
        self.unlockDate = unlockDate
        self.isDraft = isDraft
        self.isOpened = isOpened
        self.capsuleDescription = capsuleDescription
        self.textNotes = textNotes
        self.eventTitle = eventTitle
        self.eventSummary = eventSummary
        self.linkedLocationName = linkedLocationName
        self.latitude = latitude
        self.longitude = longitude
        self.isCustomLocation = isCustomLocation
        self.polaroidData = polaroidData
        self.polaroidCaptions = polaroidCaptions
        self.stickerData = stickerData
        self.coverImageData = coverImageData
        self.coverDraftData = coverDraftData
        self.audioFileNames = audioFileNames
        self.videoFileNames = videoFileNames
    }

    static func formattedCoordinates(for coordinate: CLLocationCoordinate2D) -> String {
        let latitude = coordinate.latitude.formatted(
            .number.grouping(.never).precision(.fractionLength(4))
        )
        let longitude = coordinate.longitude.formatted(
            .number.grouping(.never).precision(.fractionLength(4))
        )
        return "\(latitude)°, \(longitude)°"
    }
}
