import Foundation
import SwiftData

@Model
class TimeCapsule {
    var id: UUID
    var title: String
    var creationDate: Date
    var unlockDate: Date
    var isOpened: Bool

    var textNotes: [String]?
    var linkedLocationName: String?
    var latitude: Double?
    var longitude: Double?
    var isLocationLocked: Bool

    var object3DPaths: [URL]?
    var polaroidData: [Data]?
    var stickerData: [Data]?
    var audioPaths: [URL]?

    init(
        id: UUID = UUID(),
        title: String,
        creationDate: Date = Date(),
        unlockDate: Date,
        isOpened: Bool = false,
        textNotes: [String]? = nil,
        linkedLocationName: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        isLocationLocked: Bool = false,
        object3DPaths: [URL]? = nil,
        polaroidData: [Data]? = nil,
        stickerData: [Data]? = nil,
        audioPaths: [URL]? = nil
    ) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.unlockDate = unlockDate
        self.isOpened = isOpened
        self.textNotes = textNotes
        self.linkedLocationName = linkedLocationName
        self.latitude = latitude
        self.longitude = longitude
        self.isLocationLocked = isLocationLocked
        self.object3DPaths = object3DPaths
        self.polaroidData = polaroidData
        self.stickerData = stickerData
        self.audioPaths = audioPaths
    }
}
