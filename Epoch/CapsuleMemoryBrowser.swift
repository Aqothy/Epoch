import SwiftUI
import UIKit

/// Everything inside an opened capsule, laid out as a single scrolling column
/// of sections: photos and videos in a grid, notes in full, voice memos with
/// inline playback, then the anchored event and stickers.
struct CapsuleMemoryBrowser: View {
    let sections: CapsuleMemorySections
    let audioPlayback: AudioPlaybackController

    @State private var expandedCard: CapsuleMemoryCard?
    @Namespace private var browserSpace

    var body: some View {
        if !sections.isEmpty {
            VStack(alignment: .leading, spacing: 32) {
                MemoryBrowserHeader(count: sections.totalCount)

                if !sections.media.isEmpty {
                    MemorySection(title: "Photos & videos") {
                        MemoryMediaGrid(
                            cards: sections.media,
                            namespace: browserSpace,
                            onExpand: expand
                        )
                    }
                }

                if !sections.notes.isEmpty {
                    MemorySection(title: "Notes") {
                        MemoryNotesList(cards: sections.notes)
                    }
                }

                if !sections.voices.isEmpty {
                    MemorySection(title: "Voice memos") {
                        MemoryVoiceList(cards: sections.voices, audioPlayback: audioPlayback)
                    }
                }

                if case .event(let title, let summary, let date) = sections.event {
                    MemorySection(title: "Anchored to") {
                        MemoryEventCard(title: title, summary: summary, date: date)
                    }
                }

                if case .stickers(let images) = sections.stickers {
                    MemorySection(title: "Stickers & scraps") {
                        MemoryStickerCard(images: images)
                    }
                }
            }
            .sheet(item: $expandedCard) { card in
                MemoryDetailSheet(card: card)
                    .navigationTransition(.zoom(sourceID: card.id, in: browserSpace))
            }
        }
    }

    private func expand(_ card: CapsuleMemoryCard) {
        EpochHaptics.tap()
        expandedCard = card
    }
}

private struct MemoryBrowserHeader: View {
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            EpochEyebrow("Inside this capsule")

            Text("^[\(count) memories](inflect: true)")
                .font(.epochSectionTitle)
                .foregroundStyle(EpochPalette.ink)
        }
    }
}

private struct MemoryNotesList: View {
    let cards: [CapsuleMemoryCard]

    var body: some View {
        VStack(spacing: 16) {
            ForEach(cards) { card in
                if case .note(let index, let text) = card {
                    MemoryNoteCard(index: index, text: text)
                }
            }
        }
    }
}

private struct MemoryVoiceList: View {
    let cards: [CapsuleMemoryCard]
    let audioPlayback: AudioPlaybackController

    var body: some View {
        VStack(spacing: 12) {
            ForEach(cards) { card in
                if case .voice(let index, let url) = card {
                    MemoryVoiceRow(index: index, url: url, audioPlayback: audioPlayback)
                }
            }
        }
    }
}

private struct MemorySection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.epochHeadline)
                .foregroundStyle(EpochPalette.cocoa)

            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

private struct MemoryMediaGrid: View {
    let cards: [CapsuleMemoryCard]
    let namespace: Namespace.ID
    let onExpand: (CapsuleMemoryCard) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 16, alignment: .top)
    ]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
            ForEach(cards) { card in
                Button {
                    onExpand(card)
                } label: {
                    switch card {
                    case .photo(let memory):
                        MemoryPhotoTile(memory: memory)
                    case .video(let memory):
                        MemoryVideoTile(memory: memory)
                    default:
                        EmptyView()
                    }
                }
                .buttonStyle(MemoryTilePressStyle())
                .matchedTransitionSource(id: card.id, in: namespace)
                .accessibilityLabel(Text(card.summaryLabel))
                .accessibilityHint("Opens full size")
            }
        }
    }
}

private struct MemoryTilePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(
                .spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

private struct MemoryPhotoTile: View {
    let memory: CapsulePolaroidMemory

    private var trimmedCaption: String? {
        let trimmed = memory.caption.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        VStack(spacing: 10) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Image(uiImage: memory.image)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(.rect(cornerRadius: 10))

            Text(trimmedCaption ?? " ")
                .font(.system(.footnote, design: .serif).italic())
                .foregroundStyle(EpochPalette.ink)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .polaroidChrome()
    }
}

private struct MemoryVideoTile: View {
    let memory: CapsuleVideoMemory

    @State private var previewImage: UIImage?
    @State private var durationLabel = ""

    var body: some View {
        VStack(spacing: 10) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        EpochCoralMeshFill()
                    }
                }
                .clipShape(.rect(cornerRadius: 10))
                .overlay {
                    Image(systemName: "play.fill")
                        .font(.headline)
                        .foregroundStyle(EpochPalette.rose)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.92), in: .circle)
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
                }

            HStack {
                Text("Video")
                    .font(.system(.footnote, design: .serif).italic())
                    .foregroundStyle(EpochPalette.ink)

                Spacer()

                Text(durationLabel)
                    .font(.epochCaption)
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .lineLimit(2, reservesSpace: true)
        }
        .polaroidChrome()
        .task(id: memory.url) {
            let loaded = await VideoMemorySupport.loadPreviewAndDuration(for: memory.url)
            previewImage = loaded.previewImage
            durationLabel = VideoMemorySupport.formattedDuration(loaded.duration)
        }
    }
}

private struct MemoryNoteCard: View {
    let index: Int
    let text: String

    private var tint: Color {
        index.isMultiple(of: 2) ? EpochPalette.cream : EpochPalette.peach.opacity(0.8)
    }

    var body: some View {
        StickyNoteCard(tint: tint) {
            Text(text)
                .font(.system(.title3, design: .serif))
                .foregroundStyle(EpochPalette.ink)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

private struct MemoryVoiceRow: View {
    let index: Int
    let url: URL
    let audioPlayback: AudioPlaybackController

    private var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private var isActive: Bool {
        audioPlayback.activeURL == url
    }

    private var isPlaying: Bool {
        isActive && audioPlayback.isPlaying
    }

    private var subtitle: LocalizedStringResource {
        if !isAvailable { return "File unavailable on this device" }
        if isPlaying { return "Playing…" }
        if isActive && audioPlayback.isPaused { return "Paused" }
        return "Exactly how it sounded back then"
    }

    var body: some View {
        HStack(spacing: 16) {
            Button {
                EpochHaptics.tap()
                audioPlayback.togglePlayback(for: url)
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background { EpochCoralMeshFill().clipShape(.circle) }
                    .shadow(color: EpochPalette.rose.opacity(0.3), radius: 10, y: 6)
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)
            .accessibilityLabel(isPlaying ? "Pause voice memo" : "Play voice memo")

            VStack(alignment: .leading, spacing: 3) {
                Text("Voice memo \(index + 1)")
                    .font(.epochHeadline)
                    .foregroundStyle(EpochPalette.ink)

                Text(subtitle)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
            }

            Spacer(minLength: 0)

            if isActive && isAvailable {
                Button("Play again", systemImage: "arrow.counterclockwise") {
                    EpochHaptics.tap()
                    audioPlayback.restartPlayback(for: url)
                }
                .labelStyle(.iconOnly)
                .font(.headline)
                .foregroundStyle(EpochPalette.rose)
                .buttonStyle(EpochPlainButtonStyle())
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(EpochCardSurface(cornerRadius: EpochMetrics.tile))
    }
}

private struct MemoryEventCard: View {
    let title: String
    let summary: String?
    let date: Date

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(spacing: 2) {
                Text(date, format: .dateTime.day())
                    .font(.epochDisplay(.title))
                    .foregroundStyle(EpochPalette.ink)

                Text(date, format: .dateTime.month(.abbreviated))
                    .textCase(.uppercase)
                    .font(.epochEyebrow)
                    .tracking(2)
                    .foregroundStyle(EpochPalette.rose)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 18)
            .background(EpochPalette.cream, in: .rect(cornerRadius: EpochMetrics.tile))

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if let summary, summary != title {
                    Text(summary)
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(EpochMetrics.inset)
        .background(EpochCardSurface(cornerRadius: EpochMetrics.card))
    }
}

private struct MemoryStickerCard: View {
    let images: [UIImage]

    private let columns = [GridItem(.adaptive(minimum: 70, maximum: 96), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            // Sticker images are distinct objects, so the image itself is a
            // stable identity; the index only drives the alternating tilt.
            ForEach(Array(images.enumerated()), id: \.element) { index, image in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(index.isMultiple(of: 2) ? -6 : 6))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(EpochMetrics.inset)
        .background(EpochCardSurface(cornerRadius: EpochMetrics.card))
    }
}

/// Full-size view of a photo or video, opened from the media grid.
private struct MemoryDetailSheet: View {
    let card: CapsuleMemoryCard

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    VStack {
                        switch card {
                        case .photo(let memory):
                            MemoryPhotoDetail(memory: memory)
                        case .video(let memory):
                            EpochVideoPlayer(url: memory.url)
                        default:
                            EmptyView()
                        }
                    }
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                    .padding(20)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct MemoryPhotoDetail: View {
    let memory: CapsulePolaroidMemory

    private var trimmedCaption: String? {
        let trimmed = memory.caption.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(uiImage: memory.image)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 12))

            if let trimmedCaption {
                Text(trimmedCaption)
                    .font(.system(.body, design: .serif).italic())
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
            }
        }
        .polaroidChrome(focused: true)
    }
}

#Preview("Memory browser") {
    ScrollView {
        CapsuleMemoryBrowser(
            sections: CapsuleMemorySections(
                cards: CapsuleMemoryCard.cards(
                    for: TimeCapsule(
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
                    )
                )
            ),
            audioPlayback: AudioPlaybackController()
        )
        .padding(24)
    }
    .background(EpochMeshBackground().ignoresSafeArea())
}
