import Foundation

enum CapsuleMediaKind {
    case audio
    case video

    nonisolated var directoryName: String {
        switch self {
        case .audio:
            return "Audio"
        case .video:
            return "Video"
        }
    }

    var fallbackFileName: String {
        switch self {
        case .audio:
            return "voice-memo"
        case .video:
            return "video-memory"
        }
    }

    var defaultPathExtension: String {
        switch self {
        case .audio:
            return "m4a"
        case .video:
            return "mov"
        }
    }
}

enum CapsuleMediaStorage {
    static func deleteFile(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Deletes every stored audio and video file.
    static func removeAllFiles() {
        for kind in [CapsuleMediaKind.audio, .video] {
            try? FileManager.default.removeItem(at: directoryURL(for: kind))
        }
    }

    static func persistImportedFile(
        from sourceURL: URL,
        kind: CapsuleMediaKind,
        accessSecurityScope: Bool = false
    ) throws -> URL {
        let didAccess = accessSecurityScope
            ? sourceURL.startAccessingSecurityScopedResource() : false
        defer {
            if didAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let destinationURL = persistentURL(
            for: sourceURL.deletingPathExtension().lastPathComponent,
            pathExtension: sourceURL.pathExtension,
            kind: kind
        )
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    static func persistentURL(
        for baseName: String,
        pathExtension: String,
        kind: CapsuleMediaKind
    ) -> URL {
        let safeBaseName = sanitizedBaseName(baseName, fallback: kind.fallbackFileName)
        let safeExtension = pathExtension.isEmpty ? kind.defaultPathExtension : pathExtension
        return directoryURL(for: kind)
            .appending(path: "\(safeBaseName)-\(UUID().uuidString)")
            .appendingPathExtension(safeExtension)
    }

    static func storedFileName(for url: URL) -> String {
        url.lastPathComponent
    }

    nonisolated static func resolveURLs(fileNames: [String], kind: CapsuleMediaKind) -> [URL] {
        fileNames.map { fileName in
            resolveURL(fileName: fileName, kind: kind)
        }
    }

    nonisolated static func directoryURL(for kind: CapsuleMediaKind) -> URL {
        let directory = URL.applicationSupportDirectory
            .appending(path: "EpochMedia", directoryHint: .isDirectory)
            .appending(path: kind.directoryName, directoryHint: .isDirectory)

        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        }

        return directory
    }

    nonisolated private static func resolveURL(fileName: String, kind: CapsuleMediaKind) -> URL {
        directoryURL(for: kind).appending(path: fileName)
    }

    private static func sanitizedBaseName(_ value: String, fallback: String) -> String {
        let sanitized =
            value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacing(":", with: "-")
            .replacing("/", with: "-")
        return sanitized.isEmpty ? fallback : sanitized
    }
}
