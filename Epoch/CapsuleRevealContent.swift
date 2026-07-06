import SwiftUI
import UIKit

/// The full 2D reading experience for an opened capsule: the hero card
/// (cover art, title, description, metadata) above the memory browser grid.
/// Shared by the capsule detail screen and the AR experience's pages mode so
/// the two read identically.
struct CapsuleRevealContent: View {
    let capsule: TimeCapsule
    let audioPlayback: AudioPlaybackController
    /// The hero's "Replay in AR" action. Pages mode passes nil to hide the
    /// button — its top bar already offers "Explore in AR".
    let onReplayInAR: (() -> Void)?

    private let coverImage: UIImage?

    init(
        capsule: TimeCapsule,
        audioPlayback: AudioPlaybackController,
        onReplayInAR: (() -> Void)? = nil
    ) {
        self.capsule = capsule
        self.audioPlayback = audioPlayback
        self.onReplayInAR = onReplayInAR
        coverImage = capsule.coverImageData.flatMap(UIImage.init(data:))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            CapsuleRevealHero(
                capsule: capsule,
                coverImage: coverImage,
                onReplayInAR: onReplayInAR
            )
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)

            CapsuleMemoryBrowser(capsule: capsule, audioPlayback: audioPlayback)
        }
        .frame(maxWidth: 1200)
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
    }
}

private struct CapsuleRevealHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?
    let onReplayInAR: (() -> Void)?

    @ViewBuilder
    private var coverArt: some View {
        if let coverImage {
            Image(uiImage: coverImage)
                .resizable()
                .scaledToFill()
        } else {
            EpochCoralMeshFill()
                .overlay {
                    EpochCapsuleArtwork()
                        .frame(width: 184, height: 184)
                        .shadow(color: .black.opacity(0.14), radius: 14, y: 8)
                }
        }
    }

    var body: some View {
        EpochCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                coverArt
                    .frame(maxWidth: .infinity)
                    .aspectRatio(VisionBoardDraft.coverAspectRatio, contentMode: .fit)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: EpochMetrics.card, bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0, topTrailingRadius: EpochMetrics.card,
                            style: .continuous
                        )
                    )
                    .overlay(alignment: .topLeading) {
                        EpochStatusTag(kind: .opened, onLight: false)
                            .padding(16)
                    }

                VStack(alignment: .leading, spacing: 16) {
                    Text(capsule.displayTitle)
                        .font(.epochTitle)
                        .foregroundStyle(EpochPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if !capsule.capsuleDescription.isEmpty {
                        Text(capsule.capsuleDescription)
                            .font(.epochBody)
                            .foregroundStyle(EpochPalette.cocoa)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Rectangle()
                        .fill(EpochPalette.peach.opacity(0.3))
                        .frame(height: 1)

                    CapsuleMetaGrid(capsule: capsule)

                    if let onReplayInAR {
                        Button("Replay in AR", systemImage: "arkit", action: onReplayInAR)
                            .buttonStyle(EpochPrimaryButtonStyle())
                    }
                }
                .padding(22)
            }
        }
    }
}

private struct CapsuleMetaGrid: View {
    let capsule: TimeCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CapsuleMetaRow(
                icon: "calendar",
                label: "Created",
                value: capsule.creationDate.formatted(date: .abbreviated, time: .shortened)
            )
            CapsuleMetaRow(
                icon: "lock.open.fill",
                label: "Unlocked",
                value: capsule.unlockDate.formatted(date: .complete, time: .omitted)
            )

            if let locationSummary = capsule.locationSummary {
                CapsuleMetaRow(
                    icon: "mappin.and.ellipse",
                    label: "Buried",
                    value: locationSummary
                )
            }
        }
    }
}

private struct CapsuleMetaRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.epochFootnote.weight(.bold))
                .foregroundStyle(EpochPalette.rose)
                .frame(width: 22, alignment: .center)

            Text(label)
                .font(.epochFootnote.weight(.semibold))
                .foregroundStyle(EpochPalette.cocoa)
                .frame(width: 74, alignment: .leading)

            Text(value)
                .font(.epochFootnote)
                .foregroundStyle(EpochPalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
    }
}

#Preview("Reveal content") {
    ScrollView {
        CapsuleRevealContent(
            capsule: TimeCapsule(
                title: "Summer of 2025",
                unlockDate: .now,
                isOpened: true,
                capsuleDescription: "A jar of golden afternoons.",
                textNotes: ["Remember the smell of pine trees on the ridge trail."],
                eventTitle: "Lake weekend",
                eventSummary: "Three days off the grid with the whole crew."
            ),
            audioPlayback: AudioPlaybackController(),
            onReplayInAR: {}
        )
    }
    .background(EpochMeshBackground().ignoresSafeArea())
}
