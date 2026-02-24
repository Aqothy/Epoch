import AVFoundation
import Foundation
import Observation

@MainActor
@Observable
final class AudioPlaybackController: NSObject {
    private(set) var activeURL: URL?
    private(set) var isPaused = false
    private(set) var isPlaying = false

    private var player: AVAudioPlayer?

    func togglePlayback(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            stopPlayback()
            return
        }

        if activeURL == url, let player {
            if player.isPlaying {
                player.pause()
                isPlaying = false
                isPaused = true
            } else {
                player.play()
                isPlaying = true
                isPaused = false
            }
            return
        }

        do {
            stopPlayback()
            try configureAudioSession()

            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            player.play()

            self.player = player
            activeURL = url
            isPlaying = true
            isPaused = false
        } catch {
            stopPlayback()
        }
    }

    func restartPlayback(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            stopPlayback()
            return
        }

        if activeURL == url, let player {
            player.currentTime = 0
            player.play()
            isPlaying = true
            isPaused = false
            return
        }

        togglePlayback(for: url)
    }

    func stopPlayback() {
        player?.stop()
        player = nil
        activeURL = nil
        isPlaying = false
        isPaused = false

        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
            // Ignore teardown failures when playback is already ending.
        }
    }

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
    }
}

extension AudioPlaybackController: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.stopPlayback()
        }
    }
}
