import CoreLocation
import Foundation
import SwiftData
import UIKit

@Model
class TimeCapsule {
    var id: UUID
    var title: String
    var creationDate: Date
    var unlockDate: Date
    var isOpened: Bool

    var textNotes: [String]
    var eventTitle: String?
    var eventSummary: String?
    var linkedLocationName: String?
    var latitude: Double?
    var longitude: Double?
    var isLocationLocked: Bool

    var polaroidData: [Data]
    var stickerData: [Data]
    var coverImageData: Data?
    var audioPaths: [URL]

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var hasBurialLocation: Bool {
        coordinate != nil
    }

    var coverImage: UIImage? {
        guard let coverImageData else { return nil }
        return UIImage(data: coverImageData)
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
        textNotes: [String] = [],
        eventTitle: String? = nil,
        eventSummary: String? = nil,
        linkedLocationName: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        isLocationLocked: Bool = false,
        polaroidData: [Data] = [],
        stickerData: [Data] = [],
        coverImageData: Data? = nil,
        audioPaths: [URL] = []
    ) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.unlockDate = unlockDate
        self.isOpened = isOpened
        self.textNotes = textNotes
        self.eventTitle = eventTitle
        self.eventSummary = eventSummary
        self.linkedLocationName = linkedLocationName
        self.latitude = latitude
        self.longitude = longitude
        self.isLocationLocked = isLocationLocked
        self.polaroidData = polaroidData
        self.stickerData = stickerData
        self.coverImageData = coverImageData
        self.audioPaths = audioPaths
    }

    static func formattedCoordinates(for coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.4f°, %.4f°", coordinate.latitude, coordinate.longitude)
    }
}
