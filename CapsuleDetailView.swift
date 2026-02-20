import AVFoundation
import SwiftData
import SwiftUI
import UIKit

struct CapsuleDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.modelContext) private var modelContext

    let capsule: TimeCapsule

    @State private var audioPlayer: AVAudioPlayer?
    @State private var activeAudioURL: URL?
    @State private var isPlaybackPaused = false
    @State private var isRevealed: Bool
    private let polaroidImages: [UIImage]
    private let stickerImages: [UIImage]
    private let coverImage: UIImage?

    init(capsule: TimeCapsule) {
        self.capsule = capsule
        _isRevealed = State(initialValue: capsule.isOpened)
        polaroidImages = capsule.polaroidData.compactMap(UIImage.init(data:))
        stickerImages = capsule.stickerData.compactMap(UIImage.init(data:))
        coverImage = capsule.coverImageData.flatMap(UIImage.init(data:))
    }

    private var isDateUnlocked: Bool {
        capsule.unlockDate <= Date()
    }

    var body: some View {
        Group {
            if isRevealed {
                revealBody
            } else {
                sealedBody
            }
        }
        .navigationTitle(capsule.title)
        .navigationBarTitleDisplayMode(.inline)
        .background(CapsuleBackdrop().ignoresSafeArea())
        .onDisappear {
            stopPlayback()
        }
    }

    private var sealedBody: some View {
        ScrollView {
            VStack(spacing: 24) {
                CapsuleSealHero(
                    capsule: capsule,
                    coverImage: coverImage,
                    isDateUnlocked: isDateUnlocked
                )

                CapsuleSectionCard("Unsealing", systemImage: "lock.fill") {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(
                            isDateUnlocked
                                ? "The unlock date has arrived. Open the capsule when you're ready."
                                : "This capsule stays sealed until \(capsule.unlockDate.formatted(date: .complete, time: .omitted))."
                        )
                        .font(.body)

                        if isDateUnlocked {
                            CapsulePrimaryButton(title: "Open Capsule") {
                                revealCapsule()
                            }
                        } else {
                            CapsulePrimaryButton(
                                title: "Developer Override (Open Now)",
                                action: { revealCapsule(forceOpen: true) }
                            )

                            Text(
                                "Burial location remains part of the story, but it never blocks opening."
                            )
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        }
                    }
                }

                CapsuleSectionCard("Inside This Capsule", systemImage: "shippingbox") {
                    VStack(alignment: .leading, spacing: 10) {
                        CapsuleInventoryRow(
                            label: "Notes",
                            count: capsule.textNotes.count,
                            singular: "note"
                        )
                        CapsuleInventoryRow(
                            label: "Polaroids",
                            count: polaroidImages.count,
                            singular: "photo"
                        )
                        CapsuleInventoryRow(
                            label: "Voice Memos",
                            count: capsule.audioPaths.count,
                            singular: "recording"
                        )
                        CapsuleInventoryRow(
                            label: "Cover",
                            count: coverImage == nil ? 0 : 1,
                            singular: "vision board"
                        )

                        if capsule.isLocationLocked, let locationSummary = capsule.locationSummary {
                            Label(locationSummary, systemImage: "location.fill")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private var revealBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CapsuleRevealHero(
                    capsule: capsule,
                    coverImage: coverImage,
                    stickerImages: stickerImages
                )

                if !capsule.audioPaths.isEmpty {
                    CapsuleSectionCard("Voice Memos", systemImage: "waveform") {
                        VStack(spacing: 12) {
                            ForEach(Array(capsule.audioPaths.enumerated()), id: \.element) {
                                index, url in
                                VoiceMemoRow(
                                    index: index,
                                    url: url,
                                    isPlaying: activeAudioURL == url && audioPlayer?.isPlaying == true,
                                    isPaused: activeAudioURL == url && isPlaybackPaused,
                                    onTogglePlayback: {
                                        togglePlayback(for: url)
                                    },
                                    onRestartPlayback: {
                                        restartPlayback(for: url)
                                    }
                                )
                            }
                        }
                    }
                }

                if !capsule.textNotes.isEmpty {
                    CapsuleSectionCard("Notes", systemImage: "note.text") {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(capsule.textNotes.enumerated()), id: \.offset) {
                                index, note in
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
                            HStack(alignment: .top, spacing: 18) {
                                ForEach(Array(polaroidImages.enumerated()), id: \.offset) {
                                    index, image in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 220)
                                            .shadow(
                                                color: .black.opacity(0.12),
                                                radius: 18,
                                                y: 10
                                            )

                                        Text("Polaroid \(index + 1)")
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel("Polaroid \(index + 1)")
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func revealCapsule(forceOpen: Bool = false) {
        guard forceOpen || isDateUnlocked else { return }
        guard !isRevealed else { return }

        capsule.isOpened = true
        try? modelContext.save()

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        if accessibilityReduceMotion {
            isRevealed = true
        } else {
            withAnimation(.spring(response: 0.58, dampingFraction: 0.86)) {
                isRevealed = true
            }
        }
    }

    private func togglePlayback(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            stopPlayback()
            return
        }

        if activeAudioURL == url, let audioPlayer {
            if audioPlayer.isPlaying {
                audioPlayer.pause()
                isPlaybackPaused = true
            } else {
                audioPlayer.play()
                isPlaybackPaused = false
            }
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)

            audioPlayer?.stop()
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()

            audioPlayer = player
            activeAudioURL = url
            isPlaybackPaused = false
        } catch {
            stopPlayback()
        }
    }

    private func restartPlayback(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            stopPlayback()
            return
        }

        if activeAudioURL == url, let audioPlayer {
            audioPlayer.currentTime = 0
            audioPlayer.play()
            isPlaybackPaused = false
            return
        }

        togglePlayback(for: url)
    }

    private func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        activeAudioURL = nil
        isPlaybackPaused = false

        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
            // Ignore playback teardown failures when leaving the screen.
        }
    }
}

private struct CapsuleSealHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?
    let isDateUnlocked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let coverImage {
                Image(uiImage: coverImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }

            HStack {
                Label(
                    isDateUnlocked ? "Ready To Open" : "Sealed",
                    systemImage: isDateUnlocked ? "lock.open.fill" : "lock.fill"
                )
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())

                Spacer()
            }

            Image(systemName: "shippingbox.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.orange)

            Text(capsule.title)
                .font(.system(size: 34, weight: .bold, design: .rounded))

            Text(
                isDateUnlocked
                    ? "Everything inside is ready to be unsealed."
                    : "A future version of you is still waiting on this moment."
            )
            .font(.body)
            .foregroundStyle(.secondary)

            CapsuleMetaGrid(capsule: capsule)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.orange.opacity(0.28),
                            Color.yellow.opacity(0.14),
                            Color.white.opacity(0.72),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }
}

private struct CapsuleRevealHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?
    let stickerImages: [UIImage]

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.orange.opacity(0.24),
                            Color.yellow.opacity(0.1),
                            Color.white.opacity(0.8),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if coverImage == nil {
                StickerScatterLayer(stickerImages: stickerImages)
            }

            VStack(alignment: .leading, spacing: 18) {
                if let coverImage {
                    Image(uiImage: coverImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                Label("Opened", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())

                VStack(alignment: .leading, spacing: 8) {
                    Text(capsule.title)
                        .font(.system(size: 34, weight: .bold, design: .rounded))

                    Text("Your capsule is open. Voice memos stay manual, photos stay tactile, and the burial context remains part of the story.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                CapsuleMetaGrid(capsule: capsule)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, minHeight: 290, alignment: .topLeading)
        .shadow(color: .orange.opacity(0.12), radius: 22, y: 12)
    }
}

private struct CapsuleMetaGrid: View {
    let capsule: TimeCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CapsuleMetaRow(
                label: "Created",
                value: capsule.creationDate.formatted(date: .abbreviated, time: .shortened)
            )
            CapsuleMetaRow(
                label: "Unlocks",
                value: capsule.unlockDate.formatted(date: .complete, time: .omitted)
            )

            if let locationSummary = capsule.locationSummary, capsule.isLocationLocked {
                CapsuleMetaRow(label: "Buried At", value: locationSummary)
            }

            if let eventTitle = capsule.eventTitle {
                CapsuleMetaRow(label: "Event", value: eventTitle)
            }
        }
    }
}

private struct CapsuleInventoryRow: View {
    let label: String
    let count: Int
    let singular: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(count) \(count == 1 ? singular : "\(singular)s")")
                .fontWeight(.medium)
        }
        .font(.footnote)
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
                .frame(width: 62, alignment: .leading)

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
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.9))
        )
    }
}

private struct CapsulePrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.orange)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the capsule contents")
    }
}

private struct VoiceMemoRow: View {
    let index: Int
    let url: URL
    let isPlaying: Bool
    let isPaused: Bool
    let onTogglePlayback: () -> Void
    let onRestartPlayback: () -> Void

    private var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private var title: String {
        "Voice Memo \(index + 1)"
    }

    private var subtitle: String {
        if !isAvailable {
            return "File unavailable on this device"
        }
        if isPlaying {
            return "Playing"
        }
        if isPaused {
            return "Paused"
        }
        return "Tap play to listen"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button(action: onTogglePlayback) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.body.weight(.bold))
                        .frame(width: 38, height: 38)
                        .background(
                            isAvailable ? Color.orange.opacity(0.18) : Color.gray.opacity(0.12)
                        )
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!isAvailable)
                .accessibilityLabel(isPlaying ? "Pause \(title)" : "Play \(title)")

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Restart") {
                    onRestartPlayback()
                }
                .font(.footnote.weight(.semibold))
                .disabled(!isAvailable)
                .accessibilityLabel("Restart \(title)")
            }

            Text(url.deletingPathExtension().lastPathComponent)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct StickerScatterLayer: View {
    let stickerImages: [UIImage]

    private let placements: [(offset: CGSize, rotation: Angle)] = [
        (CGSize(width: 120, height: -48), .degrees(16)),
        (CGSize(width: 222, height: 26), .degrees(-14)),
        (CGSize(width: 38, height: 158), .degrees(-8)),
        (CGSize(width: 236, height: 168), .degrees(12)),
    ]

    var body: some View {
        ZStack {
            ForEach(Array(stickerImages.prefix(4).enumerated()), id: \.offset) { index, image in
                let placement = placements[index % placements.count]
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 84, height: 84)
                    .padding(8)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .rotationEffect(placement.rotation)
                    .offset(placement.offset)
                    .shadow(color: .black.opacity(0.1), radius: 12, y: 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct CapsuleBackdrop: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(uiColor: .systemGroupedBackground),
                Color.orange.opacity(0.05),
                Color.yellow.opacity(0.04),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
