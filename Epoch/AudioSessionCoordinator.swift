import AVFoundation

/// Configures the shared `AVAudioSession` off the main actor.
///
/// Setting the category and (de)activating the session block while the audio
/// server responds, which can hitch the UI when done on the main thread.
/// Requests run one at a time in the order they were made, so a deactivation
/// issued when playback stops can never land after a newer activation.
enum AudioSessionCoordinator {
    nonisolated enum Purpose: Sendable {
        case playback
        case recording
    }

    /// The most recently queued session change; each new one waits for it.
    private static var lastRequest: Task<Void, Never>?

    static func activate(for purpose: Purpose) async throws {
        let previous = lastRequest
        let activation = Task {
            await previous?.value
            try await applyActivation(for: purpose)
        }
        lastRequest = Task { _ = await activation.result }
        try await activation.value
    }

    static func deactivate() {
        let previous = lastRequest
        lastRequest = Task {
            await previous?.value
            await applyDeactivation()
        }
    }

    @concurrent
    private nonisolated static func applyActivation(for purpose: Purpose) async throws {
        let session = AVAudioSession.sharedInstance()
        switch purpose {
        case .playback:
            try session.setCategory(.playback, mode: .spokenAudio)
        case .recording:
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        }
        try session.setActive(true)
    }

    @concurrent
    private nonisolated static func applyDeactivation() async {
        // Failure only means the session was already inactive.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
