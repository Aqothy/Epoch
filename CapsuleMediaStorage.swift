import Foundation

enum CapsuleMediaKind {
    case audio
    case video

    var directoryName: String {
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
            .appendingPathComponent("\(safeBaseName)-\(UUID().uuidString)")
            .appendingPathExtension(safeExtension)
    }

    static func storedFileName(for url: URL) -> String {
        url.lastPathComponent
    }

    static func resolveURLs(
        fileNames: [String],
        legacyURLs: [URL],
        kind: CapsuleMediaKind
    ) -> [URL] {
        let names = fileNames.isEmpty ? legacyURLs.map(\.lastPathComponent) : fileNames

        return names.enumerated().map { index, fileName in
            resolveURL(
                fileName: fileName,
                legacyURL: legacyURLs.indices.contains(index) ? legacyURLs[index] : nil,
                kind: kind
            )
        }
    }

    static func directoryURL(for kind: CapsuleMediaKind) -> URL {
        let rootDirectory =
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory

        let directory = rootDirectory
            .appendingPathComponent("EpochMedia", isDirectory: true)
            .appendingPathComponent(kind.directoryName, isDirectory: true)

        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        }

        return directory
    }

    private static func resolveURL(fileName: String, legacyURL: URL?, kind: CapsuleMediaKind) -> URL {
        let currentURL = directoryURL(for: kind).appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: currentURL.path) {
            return currentURL
        }

        if let documentsURL =
            FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(fileName),
            FileManager.default.fileExists(atPath: documentsURL.path)
        {
            return documentsURL
        }

        if let legacyURL, FileManager.default.fileExists(atPath: legacyURL.path) {
            return legacyURL
        }

        return currentURL
    }

    private static func sanitizedBaseName(_ value: String, fallback: String) -> String {
        let sanitized =
            value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        return sanitized.isEmpty ? fallback : sanitized
    }
}
