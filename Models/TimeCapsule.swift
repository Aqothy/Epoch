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
    var unlockDate: Date
    var isOpened: Bool

    var capsuleDescription: String
    var textNotes: [String]
    var eventTitle: String?
    var eventSummary: String?
    var linkedLocationName: String?
    var latitude: Double?
    var longitude: Double?

    var polaroidData: [Data]
    var polaroidCaptions: [String]
    var stickerData: [Data]
    var coverImageData: Data?
    var audioFileNames: [String]
    var videoFileNames: [String]
    var audioPaths: [URL]
    var videoPaths: [URL]

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var hasBurialLocation: Bool {
        coordinate != nil
    }

    var isDateUnlocked: Bool {
        unlockDate <= Date()
    }

    var isSealed: Bool {
        !isOpened && !isDateUnlocked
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
        CapsuleMediaStorage.resolveURLs(
            fileNames: audioFileNames,
            legacyURLs: audioPaths,
            kind: .audio
        )
    }

    var resolvedVideoURLs: [URL] {
        CapsuleMediaStorage.resolveURLs(
            fileNames: videoFileNames,
            legacyURLs: videoPaths,
            kind: .video
        )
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
        unlockDate: Date,
        isOpened: Bool = false,
        capsuleDescription: String = "",
        textNotes: [String] = [],
        eventTitle: String? = nil,
        eventSummary: String? = nil,
        linkedLocationName: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        polaroidData: [Data] = [],
        polaroidCaptions: [String] = [],
        stickerData: [Data] = [],
        coverImageData: Data? = nil,
        audioFileNames: [String] = [],
        videoFileNames: [String] = [],
        audioPaths: [URL] = [],
        videoPaths: [URL] = []
    ) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.unlockDate = unlockDate
        self.isOpened = isOpened
        self.capsuleDescription = capsuleDescription
        self.textNotes = textNotes
        self.eventTitle = eventTitle
        self.eventSummary = eventSummary
        self.linkedLocationName = linkedLocationName
        self.latitude = latitude
        self.longitude = longitude
        self.polaroidData = polaroidData
        self.polaroidCaptions = polaroidCaptions
        self.stickerData = stickerData
        self.coverImageData = coverImageData
        self.audioFileNames =
            audioFileNames.isEmpty ? audioPaths.map(\.lastPathComponent) : audioFileNames
        self.videoFileNames =
            videoFileNames.isEmpty ? videoPaths.map(\.lastPathComponent) : videoFileNames
        self.audioPaths = audioPaths
        self.videoPaths = videoPaths
    }

    static func formattedCoordinates(for coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.4f°, %.4f°", coordinate.latitude, coordinate.longitude)
    }
}
