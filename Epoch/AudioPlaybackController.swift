import AVFoundation
import Foundation
import Observation

@Observable
final class AudioPlaybackController: NSObject {
    private(set) var activeURL: URL?
    private(set) var isPaused = false
    private(set) var isPlaying = false

    private var player: AVAudioPlayer?
    /// Starts playback once the audio session is active; cancelled if
    /// playback is stopped or switched before that happens.
    private var startTask: Task<Void, Never>?

    func togglePlayback(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            stopPlayback()
            return
        }

        guard activeURL == url else {
            startPlayback(for: url)
            return
        }

        // Still waiting on the session: a second tap cancels.
        guard let player else {
            stopPlayback()
            return
        }

        if player.isPlaying {
            player.pause()
            isPlaying = false
            isPaused = true
        } else {
            player.play()
            isPlaying = true
            isPaused = false
        }
    }

    func restartPlayback(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            stopPlayback()
            return
        }

        guard activeURL == url else {
            startPlayback(for: url)
            return
        }

        guard let player else { return }
        player.currentTime = 0
        player.play()
        isPlaying = true
        isPaused = false
    }

    func stopPlayback() {
        let hadPlayback = player != nil || startTask != nil
        resetPlayback()
        if hadPlayback {
            AudioSessionCoordinator.deactivate()
        }
    }

    private func startPlayback(for url: URL) {
        resetPlayback()
        activeURL = url
        isPlaying = true

        startTask = Task {
            do {
                try await AudioSessionCoordinator.activate(for: .playback)
                try Task.checkCancellation()

                let player = try await Self.makePreparedPlayer(for: url)
                try Task.checkCancellation()

                player.delegate = self
                player.play()
                self.player = player
                startTask = nil
            } catch is CancellationError {
                // Superseded by a stop or a different memo, which owns the state now.
            } catch {
                stopPlayback()
            }
        }
    }

    /// Loading and preparing a player touches the audio session too, so it
    /// happens off the main actor alongside activation.
    @concurrent
    private nonisolated static func makePreparedPlayer(for url: URL) async throws
        -> sending AVAudioPlayer
    {
        let player = try AVAudioPlayer(contentsOf: url)
        player.prepareToPlay()
        return player
    }

    private func resetPlayback() {
        startTask?.cancel()
        startTask = nil
        player?.stop()
        player = nil
        activeURL = nil
        isPlaying = false
        isPaused = false
    }
}

extension AudioPlaybackController: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { [weak self] in
            await self?.stopPlayback()
        }
    }
}
