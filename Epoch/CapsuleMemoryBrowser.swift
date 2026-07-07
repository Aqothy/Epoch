import SwiftUI
import UIKit

struct CapsuleMemoryBrowser: View {
    let capsule: TimeCapsule
    let audioPlayback: AudioPlaybackController

    private let cards: [CapsuleMemoryCard]

    @State private var scrolledCardID: String?
    @State private var expandedCard: CapsuleMemoryCard?

    init(capsule: TimeCapsule, audioPlayback: AudioPlaybackController) {
        self.capsule = capsule
        self.audioPlayback = audioPlayback
        cards = CapsuleMemoryCard.cards(for: capsule)
    }

    private var currentIndex: Int {
        guard let scrolledCardID,
            let index = cards.firstIndex(where: { $0.id == scrolledCardID })
        else { return 0 }
        return index
    }

    var body: some View {
        if !cards.isEmpty {
            VStack(spacing: 16) {
                EpochEyebrow("Inside this capsule")

                ScrollView(.horizontal) {
                    LazyHStack(spacing: 20) {
                        ForEach(cards) { card in
                            CapsuleMemoryCarouselSlot(
                                card: card,
                                audioPlayback: audioPlayback,
                                onExpand: { expandedCard = card }
                            )
                            .containerRelativeFrame(.horizontal) { length, _ in
                                min(length * 0.76, 420)
                            }
                            .frame(height: 430)
                            .scrollTransition(axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(phase.isIdentity ? 1 : 0.94)
                                    .opacity(phase.isIdentity ? 1 : 0.65)
                            }
                            .id(card.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $scrolledCardID)
                .scrollIndicators(.hidden)
                .contentMargins(.horizontal, 28, for: .scrollContent)

                CarouselPageMarks(count: cards.count, currentIndex: currentIndex)

                Text("Tap a memory to see it up close")
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa.opacity(0.8))
            }
            .sheet(item: $expandedCard) { card in
                MemoryDetailSheet(card: card, audioPlayback: audioPlayback)
            }
        }
    }
}

private struct CarouselPageMarks: View {
    let count: Int
    let currentIndex: Int

    var body: some View {
        if count <= 12 {
            HStack(spacing: 7) {
                ForEach(0..<count, id: \.self) { index in
                    Capsule()
                        .fill(
                            index == currentIndex
                                ? EpochPalette.rose : EpochPalette.peach.opacity(0.55)
                        )
                        .frame(width: index == currentIndex ? 18 : 6, height: 6)
                        .animation(
                            .spring(response: 0.3, dampingFraction: 0.8), value: currentIndex)
                }
            }
        } else {
            Text("\(currentIndex + 1) of \(count)")
                .font(.epochWhisper)
                .foregroundStyle(EpochPalette.cocoa)
        }
    }
}

enum CapsuleMemoryCard: Identifiable {
    case note(index: Int, text: String)
    case photo(CapsulePolaroidMemory)
    case video(CapsuleVideoMemory)
    case voice(index: Int, url: URL)
    case event(title: String, summary: String?, date: Date)
    case stickers([UIImage])

    var id: String {
        switch self {
        case .note(let index, _): "note-\(index)"
        case .photo(let memory): "photo-\(memory.id)"
        case .video(let memory): "video-\(memory.id)"
        case .voice(let index, _): "voice-\(index)"
        case .event: "event"
        case .stickers: "stickers"
        }
    }

    static func cards(for capsule: TimeCapsule) -> [CapsuleMemoryCard] {
        var deck: [CapsuleMemoryCard] = []

        let photos = capsule.polaroidMemories.map(CapsuleMemoryCard.photo)
        let notes = capsule.textNotes.enumerated().map { index, text in
            CapsuleMemoryCard.note(index: index, text: text)
        }

        var photoIterator = photos.makeIterator()
        var noteIterator = notes.makeIterator()
        var keepGoing = true
        while keepGoing {
            keepGoing = false
            if let photo = photoIterator.next() {
                deck.append(photo)
                keepGoing = true
            }
            if let note = noteIterator.next() {
                deck.append(note)
                keepGoing = true
            }
        }

        deck.append(contentsOf: capsule.videoMemories.map(CapsuleMemoryCard.video))
        deck.append(
            contentsOf: capsule.resolvedAudioURLs.enumerated().map { index, url in
                CapsuleMemoryCard.voice(index: index, url: url)
            })

        if let eventTitle = capsule.eventTitle ?? capsule.eventSummary {
            deck.append(
                .event(
                    title: eventTitle,
                    summary: capsule.eventSummary,
                    date: capsule.unlockDate
                ))
        }

        let stickerImages = capsule.stickerData.compactMap(UIImage.init(data:))
        if !stickerImages.isEmpty {
            deck.append(.stickers(stickerImages))
        }

        return deck
    }
}

private struct CapsuleMemoryCarouselSlot: View {
    let card: CapsuleMemoryCard
    let audioPlayback: AudioPlaybackController
    let onExpand: () -> Void

    var body: some View {
        VStack {
            switch card {
            case .voice(let index, let url):
                CarouselVoiceCard(index: index, url: url, audioPlayback: audioPlayback)
            default:
                Button(action: onExpand) {
                    CapsuleMemoryCardFace(card: card)
                }
                .buttonStyle(CarouselCardPressStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct CarouselCardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(
                .spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

private struct CapsuleMemoryCardFace: View {
    let card: CapsuleMemoryCard

    var body: some View {
        VStack {
            switch card {
            case .note(let index, let text):
                CarouselNoteCard(index: index, text: text)
            case .photo(let memory):
                CarouselPhotoCard(memory: memory)
            case .video(let memory):
                CarouselVideoCard(memory: memory)
            case .voice:
                EmptyView()
            case .event(let title, let summary, let date):
                CarouselEventCard(title: title, summary: summary, date: date)
            case .stickers(let images):
                CarouselStickerCard(images: images)
            }
        }
    }
}

private struct CarouselNoteCard: View {
    let index: Int
    let text: String

    private var tint: Color {
        index.isMultiple(of: 2) ? EpochPalette.cream : EpochPalette.peach.opacity(0.8)
    }

    var body: some View {
        StickyNoteCard(tint: tint) {
            VStack(alignment: .leading, spacing: 12) {
                EpochEyebrow("A note you left")

                Text(text)
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(8)
                    .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
            }
        }
    }
}

private struct CarouselPhotoCard: View {
    let memory: CapsulePolaroidMemory

    var body: some View {
        PolaroidCard(image: memory.image, caption: memory.caption)
            .rotationEffect(.degrees(memory.id.isMultiple(of: 2) ? 0.8 : -0.8))
    }
}

private struct PolaroidCard: View {
    let image: UIImage
    let caption: String?

    private var trimmedCaption: String? {
        let trimmed = (caption ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        VStack(alignment: .center, spacing: 12) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .clipped()

            Text(trimmedCaption ?? " ")
                .font(.system(.footnote, design: .serif).italic())
                .foregroundStyle(EpochPalette.ink)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .polaroidChrome()
    }
}

private struct CarouselVideoCard: View {
    let memory: CapsuleVideoMemory

    @State private var previewImage: UIImage?
    @State private var durationLabel = ""

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Group {
                    if let previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        EpochCoralMeshFill()
                    }
                }
                .aspectRatio(16.0 / 11.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .clipped()

                Image(systemName: "play.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(EpochPalette.rose)
                    .frame(width: 52, height: 52)
                    .background(.white.opacity(0.92), in: .circle)
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
            }

            HStack {
                Text("A moment in motion")
                    .font(.system(.footnote, design: .serif).italic())
                    .foregroundStyle(EpochPalette.ink)

                Spacer()

                if !durationLabel.isEmpty {
                    Text(durationLabel)
                        .font(.epochCaption)
                        .foregroundStyle(EpochPalette.cocoa)
                }
            }
        }
        .polaroidChrome()
        .task(id: memory.url) {
            let loaded = await VideoMemorySupport.loadPreviewAndDuration(for: memory.url)
            previewImage = loaded.previewImage
            durationLabel = VideoMemorySupport.formattedDuration(loaded.duration)
        }
    }
}

private struct CarouselVoiceCard: View {
    let index: Int
    let url: URL
    let audioPlayback: AudioPlaybackController

    private var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private var isPlaying: Bool {
        audioPlayback.activeURL == url && audioPlayback.isPlaying
    }

    private var subtitle: String {
        if !isAvailable { return "File unavailable on this device" }
        if isPlaying { return "Playing…" }
        if audioPlayback.activeURL == url && audioPlayback.isPaused { return "Paused" }
        return "Exactly how it sounded back then"
    }

    var body: some View {
        VStack(spacing: 18) {
            EpochEyebrow("A voice from the past")

            Button {
                EpochHaptics.tap()
                audioPlayback.togglePlayback(for: url)
            } label: {
                ZStack {
                    Circle()
                        .fill(.clear)
                        .overlay { EpochCoralMeshFill().clipShape(.circle) }
                        .frame(width: 86, height: 86)
                        .shadow(color: EpochPalette.rose.opacity(0.3), radius: 12, y: 8)

                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)
            .accessibilityLabel(isPlaying ? "Pause voice memo" : "Play voice memo")

            VStack(spacing: 4) {
                Text("Voice memo \(index + 1)")
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                Text(subtitle)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
            }

            Button("Play again", systemImage: "arrow.counterclockwise") {
                EpochHaptics.tap()
                audioPlayback.restartPlayback(for: url)
            }
            .buttonStyle(EpochSecondaryButtonStyle())
            .disabled(!isAvailable)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
        .background(EpochCardSurface(cornerRadius: EpochMetrics.card))
    }
}

private struct CarouselEventCard: View {
    let title: String
    let summary: String?
    let date: Date

    var body: some View {
        VStack(spacing: 16) {
            EpochEyebrow("Anchored to")

            VStack(spacing: 2) {
                Text(date.formatted(.dateTime.day()))
                    .font(.epochDisplay(.largeTitle))
                    .foregroundStyle(EpochPalette.ink)

                Text(date.formatted(.dateTime.month(.wide)).uppercased())
                    .font(.epochEyebrow)
                    .tracking(2)
                    .foregroundStyle(EpochPalette.rose)
            }
            .padding(.vertical, 18)
            .padding(.horizontal, 30)
            .background(EpochPalette.cream, in: .rect(cornerRadius: EpochMetrics.tile))

            VStack(spacing: 6) {
                Text(title)
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.center)

                if let summary, summary != title {
                    Text(summary)
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .background(EpochCardSurface(cornerRadius: EpochMetrics.card))
    }
}

private struct CarouselStickerCard: View {
    let images: [UIImage]

    private let columns = [GridItem(.adaptive(minimum: 70, maximum: 96), spacing: 12)]

    var body: some View {
        VStack(spacing: 16) {
            EpochEyebrow("Stickers & scraps")

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(images.indices, id: \.self) { index in
                    Image(uiImage: images[index])
                        .resizable()
                        .scaledToFit()
                        .rotationEffect(.degrees(index.isMultiple(of: 2) ? -6 : 6))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 20)
        .background(EpochCardSurface(cornerRadius: EpochMetrics.card))
    }
}

private struct MemoryDetailSheet: View {
    let card: CapsuleMemoryCard
    let audioPlayback: AudioPlaybackController

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    VStack {
                        switch card {
                        case .note(_, let text):
                            StickyNoteCard {
                                Text(text)
                                    .font(.system(.title3, design: .serif))
                                    .foregroundStyle(EpochPalette.ink)
                                    .frame(
                                        maxWidth: .infinity, minHeight: 200,
                                        alignment: .topLeading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        case .photo(let memory):
                            MemoryPhotoDetail(memory: memory)
                        case .video(let memory):
                            EpochVideoPlayer(url: memory.url)
                        case .voice(let index, let url):
                            CarouselVoiceCard(
                                index: index, url: url, audioPlayback: audioPlayback)
                        case .event(let title, let summary, let date):
                            CarouselEventCard(title: title, summary: summary, date: date)
                        case .stickers(let images):
                            CarouselStickerCard(images: images)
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
        .presentationDetents([.large])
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
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let trimmedCaption {
                Text(trimmedCaption)
                    .font(.system(.body, design: .serif).italic())
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 10, y: 6)
    }
}

#Preview("Memory carousel") {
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
        .padding(.vertical, 16)
    }
    .background(EpochMeshBackground().ignoresSafeArea())
    .preferredColorScheme(.light)
}
