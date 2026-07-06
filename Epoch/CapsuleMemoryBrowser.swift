import SwiftUI
import UIKit

/// The memory-browsing content of an opened capsule: voice memos, notes, the
/// attached event, videos, photos, and stickers laid out in the adaptive
/// grid. Shared between the capsule detail screen and the AR experience's
/// pages mode so both read identically.
struct CapsuleMemoryBrowser: View {
    let capsule: TimeCapsule
    let audioPlayback: AudioPlaybackController

    private let stickerImages: [UIImage]
    private let polaroidMemories: [CapsulePolaroidMemory]
    private let videoMemories: [CapsuleVideoMemory]
    private let audioURLs: [URL]

    init(capsule: TimeCapsule, audioPlayback: AudioPlaybackController) {
        self.capsule = capsule
        self.audioPlayback = audioPlayback
        stickerImages = capsule.stickerData.compactMap(UIImage.init(data:))
        polaroidMemories = capsule.polaroidMemories
        videoMemories = capsule.videoMemories
        audioURLs = capsule.resolvedAudioURLs
    }

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 360), spacing: 20, alignment: .top)],
            alignment: .center, spacing: 20
        ) {
            if !audioURLs.isEmpty {
                EpochCard {
                    VStack(alignment: .leading, spacing: 14) {
                        EpochSectionHeader(
                            eyebrow: "Voice Memos",
                            title: "Messages from the past",
                            detail:
                                "Hit play to hear exactly how it sounded back then."
                        )

                        ForEach(audioURLs.indices, id: \.self) { index in
                            let url = audioURLs[index]
                            VoiceMemoRow(
                                index: index,
                                url: url,
                                isPlaying: audioPlayback.activeURL == url
                                    && audioPlayback.isPlaying,
                                isPaused: audioPlayback.activeURL == url
                                    && audioPlayback.isPaused,
                                onTogglePlayback: {
                                    EpochHaptics.tap()
                                    audioPlayback.togglePlayback(for: url)
                                },
                                onRestartPlayback: {
                                    EpochHaptics.tap()
                                    audioPlayback.restartPlayback(for: url)
                                }
                            )
                        }
                    }
                }
            }

            if !capsule.textNotes.isEmpty {
                EpochCard {
                    VStack(alignment: .leading, spacing: 16) {
                        EpochSectionHeader(
                            eyebrow: "Jotted Thoughts",
                            title: "Notes you left behind",
                            detail:
                                "Everything you wanted your future self to remember."
                        )

                        ForEach(capsule.textNotes.indices, id: \.self) { index in
                            let note = capsule.textNotes[index]
                            StickyNoteCard(
                                tint: index.isMultiple(of: 2)
                                    ? EpochPalette.cream : EpochPalette.peach.opacity(0.8)
                            ) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(note)
                                        .font(
                                            .system(
                                                size: 18, weight: .medium, design: .serif)
                                        )
                                        .foregroundStyle(EpochPalette.ink.opacity(0.88))
                                        .frame(
                                            maxWidth: .infinity, minHeight: 120,
                                            alignment: .topLeading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }

            if let eventTitle = capsule.eventTitle ?? capsule.eventSummary {
                CapsuleEventStoryCard(
                    title: eventTitle,
                    summary: capsule.eventSummary,
                    unlockDate: capsule.unlockDate
                )
            }

            if !videoMemories.isEmpty {
                EpochCard {
                    VStack(alignment: .leading, spacing: 16) {
                        EpochSectionHeader(
                            eyebrow: "Videos",
                            title: "Moments in motion",
                            detail: "Watch the moment again."
                        )

                        LazyVStack(spacing: 18) {
                            ForEach(videoMemories) { memory in
                                CapsuleVideoMemoryCard(memory: memory)
                            }
                        }
                    }
                }
            }

            if !polaroidMemories.isEmpty {
                EpochCard {
                    VStack(alignment: .leading, spacing: 16) {
                        EpochSectionHeader(
                            eyebrow: "Photos",
                            title: "Frozen in time",
                            detail: "Flip through the memories you saved."
                        )

                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 18) {
                                ForEach(polaroidMemories) { memory in
                                    PolaroidFrame(
                                        image: memory.image,
                                        caption: memory.caption
                                    )
                                    .frame(width: 220)
                                }
                            }
                            .padding(.vertical, 14)
                            .padding(.horizontal, 16)
                        }
                        .scrollIndicators(.hidden)
                    }
                }
            }

            if !stickerImages.isEmpty {
                EpochCard {
                    VStack(alignment: .leading, spacing: 16) {
                        EpochSectionHeader(
                            eyebrow: "Stickers & Scraps",
                            title: "Extra details",
                            detail:
                                "The stickers and scraps you added to this memory."
                        )

                        ScrollView(.horizontal) {
                            HStack(spacing: 14) {
                                ForEach(stickerImages.indices, id: \.self) { index in
                                    let image = stickerImages[index]
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 96, height: 96)
                                        .padding(10)
                                        .background(Color.white.opacity(0.84))
                                        .clipShape(.rect(cornerRadius: 22))
                                        .rotationEffect(
                                            index.isMultiple(of: 2)
                                                ? .degrees(-6) : .degrees(6)
                                        )
                                        .shadow(
                                            color: Color.black.opacity(0.08), radius: 12,
                                            y: 8)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .scrollIndicators(.hidden)
                    }
                }
            }
        }
    }
}

private struct CapsuleVideoMemoryCard: View {
    let memory: CapsuleVideoMemory

    @State private var durationLabel = ""

    var body: some View {
        EpochVideoPlayer(
            url: memory.url, durationLabel: durationLabel.isEmpty ? nil : durationLabel
        )
        .task(id: memory.url) {
            let duration = await VideoMemorySupport.loadDuration(for: memory.url)
            durationLabel = VideoMemorySupport.formattedDuration(duration)
        }
    }
}

private struct CapsuleEventStoryCard: View {
    let title: String
    let summary: String?
    let unlockDate: Date

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.clear)
                        .overlay {
                            EpochCoralMeshFill()
                                .clipShape(.rect(cornerRadius: 18))
                        }
                        .frame(width: 72, height: 88)
                        .overlay {
                            VStack(spacing: 6) {
                                Image(systemName: "sparkles.tv.fill")
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(unlockDate.formatted(.dateTime.month(.abbreviated).day()))
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                    .foregroundStyle(.white.opacity(0.92))
                            }
                        }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Attached event")
                            .font(.caption.weight(.bold))
                            .tracking(1.8)
                            .foregroundStyle(EpochPalette.rose)

                        Text(title)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(EpochPalette.ink)

                        if let summary, summary != title {
                            Text(summary)
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(EpochPalette.cocoa)
                        }
                    }

                    Spacer()
                }
                .padding(18)
                .background(EpochPalette.cream.opacity(0.82))
                .clipShape(.rect(cornerRadius: 26))
            }
        }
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
        HStack(spacing: 14) {
            Button(action: onTogglePlayback) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(isAvailable ? EpochPalette.rose : Color.gray)
                    .clipShape(.circle)
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text(subtitle)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }

            Spacer()

            Button("Restart", action: onRestartPlayback)
                .buttonStyle(EpochSecondaryButtonStyle())
                .disabled(!isAvailable)
        }
        .padding(16)
        .background(EpochPalette.cream.opacity(0.76))
        .clipShape(.rect(cornerRadius: 24))
    }
}

#Preview("Memory browser") {
    ScrollView {
        CapsuleMemoryBrowser(
            capsule: TimeCapsule(
                title: "Summer of 2025",
                unlockDate: .now,
                isOpened: true,
                capsuleDescription: "A jar of golden afternoons.",
                textNotes: [
                    "Remember the smell of pine trees on the ridge trail.",
                    "Short note to future us.",
                ],
                eventTitle: "Lake weekend",
                eventSummary: "Three days off the grid with the whole crew."
            ),
            audioPlayback: AudioPlaybackController()
        )
        .padding(16)
    }
    .background(EpochMeshBackground().ignoresSafeArea())
}
