import AVFoundation
import SwiftUI
import UIKit

struct CapsuleDetailView: View {
    let capsule: TimeCapsule

    @State private var audioPlayer: AVAudioPlayer?
    @State private var activeAudioURL: URL?

    private var polaroidImages: [UIImage] {
        capsule.polaroidData.compactMap(UIImage.init(data:))
    }

    private var stickerImages: [UIImage] {
        capsule.stickerData.compactMap(UIImage.init(data:))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CapsuleOverviewCard(capsule: capsule)

                if !capsule.textNotes.isEmpty {
                    CapsuleSectionCard("Notes", systemImage: "note.text") {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(capsule.textNotes.enumerated()), id: \.offset) { index, note in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Note \(index + 1)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(note)
                                        .font(.body)
                                }
                            }
                        }
                    }
                }

                if let eventTitle = capsule.eventTitle ?? capsule.eventSummary {
                    CapsuleSectionCard("Event Context", systemImage: "calendar") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(eventTitle)
                                .font(.headline)

                            if let eventSummary = capsule.eventSummary, eventSummary != eventTitle {
                                Text(eventSummary)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !polaroidImages.isEmpty {
                    CapsuleSectionCard("Polaroids", systemImage: "photo.on.rectangle") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(alignment: .top, spacing: 16) {
                                ForEach(Array(polaroidImages.enumerated()), id: \.offset) { index, image in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 220)
                                            .clipShape(RoundedRectangle(cornerRadius: 18))

                                        Text("Polaroid \(index + 1)")
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                if !stickerImages.isEmpty {
                    CapsuleSectionCard("Extracted Stickers", systemImage: "sparkles") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(Array(stickerImages.enumerated()), id: \.offset) { _, image in
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 120, height: 120)
                                        .padding(12)
                                        .background(Color.orange.opacity(0.08))
                                        .clipShape(RoundedRectangle(cornerRadius: 20))
                                }
                            }
                        }
                    }
                }

                if !capsule.audioPaths.isEmpty {
                    CapsuleSectionCard("Ambient Audio", systemImage: "waveform") {
                        VStack(spacing: 12) {
                            ForEach(capsule.audioPaths, id: \.self) { url in
                                AudioClipRow(
                                    url: url,
                                    isPlaying: activeAudioURL == url && audioPlayer?.isPlaying == true,
                                    onTogglePlayback: {
                                        togglePlayback(for: url)
                                    }
                                )
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle(capsule.title)
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(uiColor: .systemGroupedBackground))
        .onDisappear {
            stopPlayback()
        }
    }

    private func togglePlayback(for url: URL) {
        if activeAudioURL == url, audioPlayer?.isPlaying == true {
            stopPlayback()
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()

            audioPlayer = player
            activeAudioURL = url
        } catch {
            stopPlayback()
        }
    }

    private func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        activeAudioURL = nil

        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
            // Ignore playback teardown failures when leaving the screen.
        }
    }
}

private struct CapsuleOverviewCard: View {
    let capsule: TimeCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(capsule.title)
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 8) {
                CapsuleMetaRow(
                    label: "Created",
                    value: capsule.creationDate.formatted(date: .abbreviated, time: .shortened)
                )
                CapsuleMetaRow(
                    label: "Unlocks",
                    value: capsule.unlockDate.formatted(date: .complete, time: .omitted)
                )

                if capsule.isLocationLocked, let locationSummary = capsule.locationSummary {
                    CapsuleMetaRow(label: "Buried At", value: locationSummary)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.orange.opacity(0.18), Color.yellow.opacity(0.1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

private struct CapsuleMetaRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 60, alignment: .leading)

            Text(value)
                .font(.footnote)
        }
    }
}

private struct CapsuleSectionCard<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: systemImage)
                .font(.headline)

            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }
}

private struct AudioClipRow: View {
    let url: URL
    let isPlaying: Bool
    let onTogglePlayback: () -> Void

    private var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTogglePlayback) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .font(.body.weight(.bold))
                    .frame(width: 36, height: 36)
                    .background(isAvailable ? Color.orange.opacity(0.18) : Color.gray.opacity(0.12))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)

            VStack(alignment: .leading, spacing: 4) {
                Text(url.lastPathComponent)
                    .font(.subheadline.weight(.medium))
                Text(isAvailable ? "Saved with this capsule" : "File unavailable on this device")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }
}
