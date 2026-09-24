import SwiftUI
import UIKit

/// Shared by the capsule detail screen and the AR experience's pages mode so
/// the two read identically: the hero card, then every memory in a single
/// scrolling column. Callers wrap this in a `ScrollView`.
struct CapsuleRevealContent: View {
    let capsule: TimeCapsule
    let audioPlayback: AudioPlaybackController
    /// The hero's "Replay in AR" action. Pages mode passes nil to hide the
    /// button — its top bar already offers "Explore in AR".
    var onReplayInAR: (() -> Void)? = nil

    // Decoding the cover and building the memory sections touch every stored
    // image blob, so both run once in `.task` instead of on every body
    // evaluation.
    @State private var coverImage: UIImage?
    @State private var sections = CapsuleMemorySections()

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            CapsuleRevealHero(
                capsule: capsule,
                coverImage: coverImage,
                onReplayInAR: onReplayInAR
            )

            CapsuleMemoryBrowser(sections: sections, audioPlayback: audioPlayback)
        }
        .frame(maxWidth: 720)
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .task {
            coverImage = capsule.coverImageData.flatMap(UIImage.init(data:))
            sections = CapsuleMemorySections(cards: CapsuleMemoryCard.cards(for: capsule))
        }
    }
}

private struct CapsuleRevealHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?
    let onReplayInAR: (() -> Void)?

    private var journeyLine: String {
        let sealed = capsule.creationDate.formatted(.dateTime.month(.wide).year())
        let waitDays = max(
            Calendar.autoupdatingCurrent.dateComponents(
                [.day], from: capsule.creationDate, to: capsule.unlockDate
            ).day ?? 0, 0)

        if waitDays > 0 {
            return "Sealed \(sealed) · waited \(waitDays) days for you"
        }
        return "Sealed \(sealed)"
    }

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 20) {
                if let coverImage {
                    CapsuleRevealCover(coverImage: coverImage)
                }

                VStack(alignment: .leading, spacing: 10) {
                    EpochEyebrow(journeyLine, tint: EpochPalette.rose)

                    Text(capsule.displayTitle)
                        .font(.epochDisplay(.title))
                        .foregroundStyle(EpochPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if !capsule.capsuleDescription.isEmpty {
                        Text(capsule.capsuleDescription)
                            .font(.epochWhisper)
                            .foregroundStyle(EpochPalette.cocoa)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Rectangle()
                    .fill(EpochPalette.peach.opacity(0.4))
                    .frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    CapsuleMetaRow(
                        label: "Sealed",
                        value: capsule.creationDate.formatted(date: .long, time: .omitted)
                    )
                    CapsuleMetaRow(
                        label: "Returned",
                        value: capsule.unlockDate.formatted(date: .long, time: .omitted)
                    )
                    if let locationSummary = capsule.locationSummary {
                        CapsuleMetaRow(label: "Planted", value: locationSummary)
                    }
                }

                if let onReplayInAR {
                    Button("Replay in AR", systemImage: "arkit", action: onReplayInAR)
                        .buttonStyle(EpochPrimaryButtonStyle())
                }
            }
        }
    }
}

private struct CapsuleRevealCover: View {
    let coverImage: UIImage

    var body: some View {
        Image(uiImage: coverImage)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .aspectRatio(EpochMetrics.coverAspectRatio, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous)
                    .strokeBorder(EpochPalette.peach.opacity(0.35), lineWidth: 1)
            }
    }
}

private struct CapsuleMetaRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .textCase(.uppercase)
                .font(.epochEyebrow)
                .tracking(1.8)
                .foregroundStyle(EpochPalette.cocoa)
                .fixedSize()
                .frame(width: 92, alignment: .leading)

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
