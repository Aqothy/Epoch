import CloudKit

/// Maps a `TimeCapsule` to and from the public-database `SharedCapsule` record.
///
/// Media preparation is delegated to `CapsuleShareMediaProcessor` so image,
/// video, and filesystem work never blocks the main actor.
enum CapsuleShareCodec {
    static let recordType = "SharedCapsule"

    nonisolated enum Field {
        static let title = "title"
        static let capsuleDescription = "capsuleDescription"
        static let textNotes = "textNotes"
        static let eventTitle = "eventTitle"
        static let eventSummary = "eventSummary"
        static let linkedLocationName = "linkedLocationName"
        static let latitude = "latitude"
        static let longitude = "longitude"
        static let creationDate = "capsuleCreationDate"
        static let unlockDate = "unlockDate"
        static let polaroidCaptions = "polaroidCaptions"
        static let polaroids = "polaroids"
        static let stickers = "stickers"
        static let cover = "cover"
        static let audio = "audio"
        static let video = "video"
    }

    /// Copies the main-actor model into a sendable value before media work is
    /// handed to the background processor.
    static func makeRecord(
        for capsule: TimeCapsule,
        recordName: String,
        includesLocation: Bool
    ) async throws -> (record: CKRecord, stagingDirectory: URL) {
        let input = CapsuleShareMediaProcessor.EncodingInput(
            title: capsule.title,
            capsuleDescription: capsule.capsuleDescription,
            textNotes: capsule.textNotes,
            eventTitle: capsule.eventTitle,
            eventSummary: capsule.eventSummary,
            linkedLocationName: includesLocation ? capsule.linkedLocationName : nil,
            latitude: includesLocation ? capsule.latitude : nil,
            longitude: includesLocation ? capsule.longitude : nil,
            creationDate: capsule.creationDate,
            unlockDate: capsule.unlockDate,
            polaroidData: capsule.polaroidData,
            polaroidCaptions: capsule.polaroidCaptions,
            stickerData: capsule.stickerData,
            coverImageData: capsule.coverImageData,
            audioURLs: capsule.resolvedAudioURLs,
            videoURLs: capsule.resolvedVideoURLs
        )
        return try await CapsuleShareMediaProcessor.shared.makeRecord(
            from: input,
            recordName: recordName,
            recordType: recordType
        )
    }

    /// Rebuilds a capsule for display only. The returned capsule must not be
    /// inserted into a model context.
    static func capsule(from record: CKRecord) async throws -> TimeCapsule {
        guard record.recordType == recordType else { throw CapsuleShareError.invalidRecord }

        let media = try await CapsuleShareMediaProcessor.shared.decodeMedia(
            polaroidURLs: assetURLs(from: record[Field.polaroids]),
            stickerURLs: assetURLs(from: record[Field.stickers]),
            coverURLs: assetURLs(from: record[Field.cover]),
            audioURLs: assetURLs(from: record[Field.audio]),
            videoURLs: assetURLs(from: record[Field.video])
        )

        return TimeCapsule(
            title: record[Field.title] as? String ?? "",
            creationDate: record[Field.creationDate] as? Date ?? Date(),
            unlockDate: record[Field.unlockDate] as? Date ?? Date(),
            isOpened: false,
            capsuleDescription: record[Field.capsuleDescription] as? String ?? "",
            textNotes: record[Field.textNotes] as? [String] ?? [],
            eventTitle: record[Field.eventTitle] as? String,
            eventSummary: record[Field.eventSummary] as? String,
            linkedLocationName: record[Field.linkedLocationName] as? String,
            latitude: record[Field.latitude] as? Double,
            longitude: record[Field.longitude] as? Double,
            polaroidData: media.polaroidData,
            polaroidCaptions: record[Field.polaroidCaptions] as? [String] ?? [],
            stickerData: media.stickerData,
            coverImageData: media.coverImageData,
            audioFileNames: media.audioFileNames,
            videoFileNames: media.videoFileNames
        )
    }

    static func removePersistedMedia(for capsule: TimeCapsule) {
        (capsule.resolvedAudioURLs + capsule.resolvedVideoURLs).forEach {
            CapsuleMediaStorage.deleteFile(at: $0)
        }
    }

    private static func assetURLs(from fieldValue: Any?) -> [URL] {
        if let assets = fieldValue as? [CKAsset] {
            return assets.compactMap(\.fileURL)
        }
        if let asset = fieldValue as? CKAsset, let fileURL = asset.fileURL {
            return [fileURL]
        }
        return []
    }
}
