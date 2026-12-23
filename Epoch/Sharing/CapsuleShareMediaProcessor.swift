import AVFoundation
import CloudKit
import UIKit

/// Performs CPU-intensive and blocking share-media work away from the main actor.
actor CapsuleShareMediaProcessor {
    struct EncodingInput: Sendable {
        let title: String
        let capsuleDescription: String
        let textNotes: [String]
        let eventTitle: String?
        let eventSummary: String?
        let linkedLocationName: String?
        let latitude: Double?
        let longitude: Double?
        let creationDate: Date
        let unlockDate: Date
        let polaroidData: [Data]
        let polaroidCaptions: [String]
        let stickerData: [Data]
        let coverImageData: Data?
        let audioURLs: [URL]
        let videoURLs: [URL]
    }

    struct DecodedMedia: Sendable {
        let polaroidData: [Data]
        let stickerData: [Data]
        let coverImageData: Data?
        let audioFileNames: [String]
        let videoFileNames: [String]
    }

    static let shared = CapsuleShareMediaProcessor()

    private let maxImageDimension: CGFloat = 2048
    private let jpegQuality: CGFloat = 0.72

    func makeRecord(
        from input: EncodingInput,
        recordName: String,
        recordType: String
    ) async throws -> (record: CKRecord, stagingDirectory: URL) {
        let stagingDirectory = FileManager.default.temporaryDirectory
            .appending(path: "CapsuleShare-\(recordName)", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: stagingDirectory)
        try FileManager.default.createDirectory(
            at: stagingDirectory,
            withIntermediateDirectories: true
        )

        do {
            let record = CKRecord(
                recordType: recordType,
                recordID: CKRecord.ID(recordName: recordName)
            )
            record[CapsuleShareCodec.Field.title] = input.title
            record[CapsuleShareCodec.Field.capsuleDescription] = input.capsuleDescription
            record[CapsuleShareCodec.Field.eventTitle] = input.eventTitle
            record[CapsuleShareCodec.Field.eventSummary] = input.eventSummary
            record[CapsuleShareCodec.Field.linkedLocationName] = input.linkedLocationName
            record[CapsuleShareCodec.Field.latitude] = input.latitude
            record[CapsuleShareCodec.Field.longitude] = input.longitude
            record[CapsuleShareCodec.Field.creationDate] = input.creationDate
            record[CapsuleShareCodec.Field.unlockDate] = input.unlockDate

            setIfNotEmpty(input.textNotes, for: CapsuleShareCodec.Field.textNotes, on: record)
            setIfNotEmpty(
                input.polaroidCaptions,
                for: CapsuleShareCodec.Field.polaroidCaptions,
                on: record
            )
            setIfNotEmpty(
                try stageImages(input.polaroidData, name: "polaroid", in: stagingDirectory),
                for: CapsuleShareCodec.Field.polaroids,
                on: record
            )
            setIfNotEmpty(
                try stageImages(input.stickerData, name: "sticker", in: stagingDirectory),
                for: CapsuleShareCodec.Field.stickers,
                on: record
            )
            if let coverData = input.coverImageData,
                let coverAsset = try stageImages(
                    [coverData],
                    name: "cover",
                    in: stagingDirectory
                ).first
            {
                record[CapsuleShareCodec.Field.cover] = coverAsset
            }

            let audioAssets = input.audioURLs
                .filter { FileManager.default.fileExists(atPath: $0.path) }
                .map { CKAsset(fileURL: $0) }
            setIfNotEmpty(audioAssets, for: CapsuleShareCodec.Field.audio, on: record)
            setIfNotEmpty(
                try await stageVideos(input.videoURLs, in: stagingDirectory),
                for: CapsuleShareCodec.Field.video,
                on: record
            )
            return (record, stagingDirectory)
        } catch {
            try? FileManager.default.removeItem(at: stagingDirectory)
            throw error
        }
    }

    func decodeMedia(
        polaroidURLs: [URL],
        stickerURLs: [URL],
        coverURLs: [URL],
        audioURLs: [URL],
        videoURLs: [URL]
    ) throws -> DecodedMedia {
        let polaroidData = try imageDatas(at: polaroidURLs)
        let stickerData = try imageDatas(at: stickerURLs)
        let coverImageData = try imageDatas(at: coverURLs).first
        let audioFileNames = try persistedFileNames(for: audioURLs, kind: .audio)
        do {
            return try DecodedMedia(
                polaroidData: polaroidData,
                stickerData: stickerData,
                coverImageData: coverImageData,
                audioFileNames: audioFileNames,
                videoFileNames: persistedFileNames(for: videoURLs, kind: .video)
            )
        } catch {
            deletePersistedFiles(audioFileNames, kind: .audio)
            throw error
        }
    }

    private func setIfNotEmpty(
        _ values: [some CKRecordValueProtocol],
        for field: String,
        on record: CKRecord
    ) {
        guard !values.isEmpty else { return }
        record[field] = values
    }

    private func stageImages(
        _ imageDatas: [Data],
        name: String,
        in directory: URL
    ) throws -> [CKAsset] {
        try imageDatas.enumerated().compactMap { index, data in
            try Task.checkCancellation()
            guard let jpeg = downscaledJPEGData(from: data) else { return nil }
            let url = directory.appending(path: "\(name)-\(index).jpg")
            try jpeg.write(to: url)
            return CKAsset(fileURL: url)
        }
    }

    private func downscaledJPEGData(from data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let largestSide = max(image.size.width, image.size.height)
        guard largestSide > maxImageDimension else {
            return image.jpegData(compressionQuality: jpegQuality)
        }

        let scale = maxImageDimension / largestSide
        let targetSize = CGSize(
            width: (image.size.width * scale).rounded(),
            height: (image.size.height * scale).rounded()
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: jpegQuality)
    }

    private func stageVideos(_ videoURLs: [URL], in directory: URL) async throws -> [CKAsset] {
        var assets: [CKAsset] = []
        for (index, sourceURL) in videoURLs.enumerated() {
            try Task.checkCancellation()
            guard FileManager.default.fileExists(atPath: sourceURL.path) else { continue }
            let stagedURL = directory.appending(path: "video-\(index).mov")
            do {
                try await exportVideo(from: sourceURL, to: stagedURL)
                assets.append(CKAsset(fileURL: stagedURL))
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                // Transcoding is an optimization; fall back to the original
                // quality, still rewritten so location metadata is removed.
                try? FileManager.default.removeItem(at: stagedURL)
                try await exportVideo(
                    from: sourceURL, to: stagedURL, preset: AVAssetExportPresetPassthrough)
                assets.append(CKAsset(fileURL: stagedURL))
            }
        }
        return assets
    }

    private func exportVideo(
        from sourceURL: URL,
        to destinationURL: URL,
        preset: String = AVAssetExportPreset1280x720
    ) async throws {
        let asset = AVURLAsset(url: sourceURL)
        guard
            let session = AVAssetExportSession(
                asset: asset,
                presetName: preset
            )
        else {
            throw CapsuleShareError.mediaPreparationFailed
        }
        // Camera videos embed where they were filmed; recipients must not get that.
        session.metadataItemFilter = .forSharing()
        try await session.export(to: destinationURL, as: .mov)
    }

    private func imageDatas(at urls: [URL]) throws -> [Data] {
        try urls.compactMap { url in
            try Task.checkCancellation()
            return try? Data(contentsOf: url)
        }
    }

    private func persistedFileNames(
        for urls: [URL],
        kind: CapsuleMediaKind
    ) throws -> [String] {
        var fileNames: [String] = []
        do {
            for sourceURL in urls {
                try Task.checkCancellation()
                let directory = mediaDirectory(for: kind)
                let defaultPathExtension = switch kind {
                case .audio: "m4a"
                case .video: "mov"
                }
                let pathExtension = sourceURL.pathExtension.isEmpty
                    ? defaultPathExtension : sourceURL.pathExtension
                let destinationURL = directory
                    .appending(path: "shared-\(UUID().uuidString)")
                    .appendingPathExtension(pathExtension)
                try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
                fileNames.append(destinationURL.lastPathComponent)
            }
            return fileNames
        } catch {
            deletePersistedFiles(fileNames, kind: kind)
            throw error
        }
    }

    private func deletePersistedFiles(_ fileNames: [String], kind: CapsuleMediaKind) {
        let directory = mediaDirectory(for: kind)
        for fileName in fileNames {
            try? FileManager.default.removeItem(at: directory.appending(path: fileName))
        }
    }

    private func mediaDirectory(for kind: CapsuleMediaKind) -> URL {
        let directory = URL.applicationSupportDirectory
            .appending(path: "EpochMedia", directoryHint: .isDirectory)
            .appending(path: kind.directoryName, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        return directory
    }
}
