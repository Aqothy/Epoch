import SwiftUI
import UIKit

/// One item inside an opened capsule, ready to render.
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

    /// Short spoken description for accessibility clients.
    var summaryLabel: LocalizedStringResource {
        switch self {
        case .note:
            return "A note you left"
        case .photo(let memory):
            let trimmed = memory.caption.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "A photo memory" : "Photo: \(trimmed)"
        case .video:
            return "A video memory"
        case .voice(let index, _):
            return "Voice memo \(index + 1)"
        case .event(let title, _, _):
            return "Anchored to \(title)"
        case .stickers:
            return "Stickers and scraps"
        }
    }

    static func cards(for capsule: TimeCapsule) -> [CapsuleMemoryCard] {
        var deck: [CapsuleMemoryCard] = []

        deck.append(contentsOf: capsule.polaroidMemories.map(CapsuleMemoryCard.photo))
        deck.append(contentsOf: capsule.videoMemories.map(CapsuleMemoryCard.video))
        deck.append(
            contentsOf: capsule.textNotes.enumerated().map { index, text in
                CapsuleMemoryCard.note(index: index, text: text)
            })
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

/// The capsule's memories grouped the way the reveal screen presents them:
/// visual media first, then the written and spoken pieces, then the extras.
/// Built once per capsule (see `CapsuleRevealContent`), not per body pass.
struct CapsuleMemorySections {
    var media: [CapsuleMemoryCard] = []
    var notes: [CapsuleMemoryCard] = []
    var voices: [CapsuleMemoryCard] = []
    var event: CapsuleMemoryCard?
    var stickers: CapsuleMemoryCard?

    init(cards: [CapsuleMemoryCard] = []) {
        for card in cards {
            switch card {
            case .photo, .video: media.append(card)
            case .note: notes.append(card)
            case .voice: voices.append(card)
            case .event: event = card
            case .stickers: stickers = card
            }
        }
    }

    var totalCount: Int {
        media.count + notes.count + voices.count + (event == nil ? 0 : 1)
            + (stickers == nil ? 0 : 1)
    }

    var isEmpty: Bool { totalCount == 0 }
}
