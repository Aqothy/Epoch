import CloudKit
import Foundation

enum CapsuleShareError: LocalizedError {
    case notSignedIntoICloud
    case shareNotFound
    case invalidRecord
    case invalidShareLink
    case mediaPreparationFailed

    var errorDescription: String? {
        switch self {
        case .notSignedIntoICloud:
            return "Sign in to iCloud in Settings to share capsules."
        case .shareNotFound:
            return "This shared capsule is no longer available."
        case .invalidRecord, .invalidShareLink:
            return "This capsule link isn't valid."
        case .mediaPreparationFailed:
            return "A memory in this capsule couldn't be prepared for sharing."
        }
    }
}

/// Publishes capsule snapshots to the CloudKit public database and fetches
/// them back. The full app is the only writer; the App Clip may only read
/// (App Clips can't write to the public database).
enum CapsuleShareService {
    static let containerIdentifier = "iCloud.com.anthonyqiu.epochapp"
    static let clipBundleIdentifier = "com.anthonyqiu.epochapp.Clip"

    private static var database: CKDatabase {
        CKContainer(identifier: containerIdentifier).publicCloudDatabase
    }

    static func shareURL(recordName: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "appclip.apple.com"
        components.path = "/id"
        components.queryItems = [
            URLQueryItem(name: "p", value: clipBundleIdentifier),
            URLQueryItem(name: "c", value: recordName),
        ]
        guard let url = components.url else {
            preconditionFailure("Static share link components can always form a URL.")
        }
        return url
    }

    /// The record name from an invocation/share URL, or nil if the URL isn't
    /// a capsule share link.
    static func recordName(fromInvocationURL url: URL) -> String? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            return nil
        }
        return components.queryItems?.first { $0.name == "c" }?.value
    }

    /// Whether a publish failure was the user cancelling rather than a real error.
    static func isCancellation(_ error: any Error) -> Bool {
        if error is CancellationError { return true }
        return (error as? CKError)?.code == .operationCancelled
    }

    /// CloudKit's own descriptions are written for developers, so the failures
    /// people can act on get plain-language messages.
    static func userMessage(for error: any Error) -> String {
        guard let cloudError = error as? CKError else { return error.localizedDescription }
        switch cloudError.code {
        case .networkUnavailable, .networkFailure:
            return String(localized: "Check your internet connection and try again.")
        case .notAuthenticated:
            return userMessage(for: CapsuleShareError.notSignedIntoICloud)
        case .quotaExceeded, .limitExceeded:
            return String(localized: "This capsule is too large to share.")
        default:
            return String(localized: "iCloud is having trouble right now. Please try again later.")
        }
    }

    /// Fraction of overall progress spent preparing media before upload begins.
    private static let mediaPreparationShare = 0.2

    /// Uploads a snapshot of the capsule and returns the record name to store
    /// on the local model. Progress runs 0…1 across media preparation and the
    /// CloudKit upload.
    static func publish(
        _ capsule: TimeCapsule,
        includesLocation: Bool,
        onProgress: @escaping @MainActor (Double) -> Void
    ) async throws -> String {
        let status = try await CKContainer(identifier: containerIdentifier).accountStatus()
        guard status == .available else { throw CapsuleShareError.notSignedIntoICloud }

        try Task.checkCancellation()
        onProgress(0.02)
        let recordName = capsule.sharedRecordName ?? UUID().uuidString
        let (record, staging) = try await CapsuleShareCodec.makeRecord(
            for: capsule,
            recordName: recordName,
            includesLocation: includesLocation
        )
        defer { try? FileManager.default.removeItem(at: staging) }

        onProgress(mediaPreparationShare)
        try await save(record) { uploadFraction in
            onProgress(mediaPreparationShare + (1 - mediaPreparationShare) * uploadFraction)
        }
        onProgress(1)
        return recordName
    }

    private static func save(
        _ record: CKRecord,
        onUploadProgress: @escaping @MainActor (Double) -> Void
    ) async throws {
        let operation = CKModifyRecordsOperation(recordsToSave: [record])
        operation.savePolicy = .allKeys
        operation.perRecordProgressBlock = { _, fraction in
            Task { @MainActor in
                onUploadProgress(fraction)
            }
        }

        let capturedDatabase = database
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation {
                (continuation: CheckedContinuation<Void, any Error>) in
                // The operation-level result can report success even when the
                // record itself failed to save; per-record results are the truth.
                // CloudKit invokes these callbacks serially, so the unsafe
                // capture is not racy.
                nonisolated(unsafe) var recordSaveError: (any Error)?
                operation.perRecordSaveBlock = { _, result in
                    if case .failure(let error) = result {
                        recordSaveError = error
                    }
                }
                operation.modifyRecordsResultBlock = { result in
                    switch result {
                    case .success:
                        if let recordSaveError {
                            continuation.resume(throwing: recordSaveError)
                        } else {
                            continuation.resume()
                        }
                    case .failure(let error):
                        continuation.resume(throwing: error)
                    }
                }
                capturedDatabase.add(operation)
            }
        } onCancel: {
            // CloudKit finishes a cancelled operation with `.operationCancelled`,
            // which resumes the continuation above.
            operation.cancel()
        }
    }

    static func revoke(recordName: String) async throws {
        do {
            _ = try await database.deleteRecord(withID: CKRecord.ID(recordName: recordName))
        } catch let error as CKError where error.code == .unknownItem {
            // Already gone — revoking is idempotent.
        }
    }

    /// Fetches a shared capsule and rebuilds it for display. Works without an
    /// iCloud account (public database reads are anonymous).
    static func fetchCapsule(recordName: String) async throws -> TimeCapsule {
        let record: CKRecord
        do {
            record = try await database.record(for: CKRecord.ID(recordName: recordName))
        } catch let error as CKError where error.code == .unknownItem {
            throw CapsuleShareError.shareNotFound
        }
        return try await CapsuleShareCodec.capsule(from: record)
    }
}
