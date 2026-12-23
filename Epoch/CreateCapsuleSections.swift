import PhotosUI
import SwiftUI
import UIKit

enum CapsuleComposerField: nonisolated Hashable {
    case title
    case description
    case note(UUID)
    case polaroidCaption(UUID)
}

enum ComposerStep: Int, CaseIterable, Identifiable {
    case words
    case memories
    case voice
    case moment
    case seal

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .words: "What do you want to remember?"
        case .memories: "Gather the pieces."
        case .voice: "Say something to the future."
        case .moment: "When should it return?"
        case .seal: "One last look, then send it off."
        }
    }

    var next: ComposerStep? {
        ComposerStep(rawValue: rawValue + 1)
    }

    var previous: ComposerStep? {
        ComposerStep(rawValue: rawValue - 1)
    }
}

struct ComposerStepScaffold<Content: View>: View {
    let step: ComposerStep
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            VStack(alignment: .leading, spacing: 10) {
                EpochEyebrow("Step \(step.rawValue + 1) of \(ComposerStep.allCases.count)")

                Text(step.title)
                    .font(.epochDisplay(.title))
                    .foregroundStyle(EpochPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            content
        }
        .frame(maxWidth: 640, alignment: .leading)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 40)
    }
}

private struct HairlineField: View {
    let isFocused: Bool

    var body: some View {
        Rectangle()
            .fill(
                isFocused
                    ? EpochPalette.rose.opacity(0.7) : EpochPalette.peach.opacity(0.5)
            )
            .frame(height: 1)
            .animation(.easeOut(duration: 0.2), value: isFocused)
    }
}


struct ComposerWordsStep: View {
    @Binding var title: String
    @Binding var description: String
    @Binding var notes: [CapsuleNoteDraft]
    @FocusState.Binding var focusedField: CapsuleComposerField?

    var body: some View {
        ComposerStepScaffold(step: .words) {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 10) {
                    TextField(
                        "Title",
                        text: $title,
                        prompt: Text("Name this capsule").foregroundStyle(EpochPalette.cocoa)
                    )
                    .font(.epochDisplay(.title2))
                    .foregroundStyle(EpochPalette.ink)
                    .focused($focusedField, equals: .title)

                    HairlineField(isFocused: focusedField == .title)
                }

                VStack(alignment: .leading, spacing: 10) {
                    TextField(
                        "Description",
                        text: $description,
                        prompt: Text("Why does this moment matter?")
                            .foregroundStyle(EpochPalette.cocoa),
                        axis: .vertical
                    )
                    .font(.epochBody)
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(2...6)
                    .focused($focusedField, equals: .description)

                    HairlineField(isFocused: focusedField == .description)
                }

                VStack(alignment: .leading, spacing: 16) {
                    EpochEyebrow("Notes to the future")

                    ForEach($notes) { $note in
                        ComposerNoteCard(
                            text: $note.text,
                            tint: noteTint(for: note.id),
                            canRemove: notes.count > 1,
                            onRemove: { removeNote(id: note.id) },
                            focusedField: $focusedField,
                            field: .note(note.id)
                        )
                    }

                    Button("Another note", systemImage: "plus") {
                        EpochHaptics.tap()
                        notes.append(CapsuleNoteDraft())
                    }
                    .buttonStyle(EpochSecondaryButtonStyle())
                }
            }
        }
    }

    private static let noteTints: [Color] = [
        EpochPalette.cream, EpochPalette.peach.opacity(0.85), .white,
    ]

    private func noteTint(for id: UUID) -> Color {
        let index = notes.firstIndex(where: { $0.id == id }) ?? 0
        return Self.noteTints[index % Self.noteTints.count]
    }

    private func removeNote(id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes.remove(at: index)
    }
}

private struct ComposerNoteCard: View {
    @Binding var text: String
    let tint: Color
    let canRemove: Bool
    let onRemove: () -> Void
    @FocusState.Binding var focusedField: CapsuleComposerField?
    let field: CapsuleComposerField

    var body: some View {
        StickyNoteCard(tint: tint) {
            TextField(
                "Note",
                text: $text,
                prompt: Text("Write something for future you…")
                    .foregroundStyle(EpochPalette.cocoa),
                axis: .vertical
            )
            .font(.system(.body, design: .serif))
            .foregroundStyle(EpochPalette.ink)
            .lineLimit(5...)
            .focused($focusedField, equals: field)
        }
        .overlay(alignment: .topTrailing) {
            if canRemove {
                // Centered on the card's corner, clear of the text.
                ComposerRemoveBadge(title: "Remove note", onRemove: onRemove)
                    .offset(
                        x: EpochMetrics.minimumTapTarget / 2,
                        y: -EpochMetrics.minimumTapTarget / 2
                    )
            }
        }
    }
}


struct ComposerMemoriesStep: View {
    @Binding var polaroidItems: [PhotosPickerItem]
    @Binding var stickerItems: [PhotosPickerItem]
    @Binding var videoItems: [PhotosPickerItem]
    @Binding var polaroids: [ProcessedVisualAsset]
    @FocusState.Binding var focusedField: CapsuleComposerField?

    let coverImage: UIImage?
    let hasVisionBoard: Bool
    let stickers: [ProcessedVisualAsset]
    let videos: [DraftVideoMemory]
    let onEditCover: () -> Void
    let onRemoveCover: () -> Void
    let onPreviewVideo: (DraftVideoMemory) -> Void
    let onRemovePolaroid: (UUID) -> Void
    let onRemoveSticker: (UUID) -> Void
    let onRemoveVideo: (UUID) -> Void

    var body: some View {
        ComposerStepScaffold(step: .memories) {
            VStack(alignment: .leading, spacing: 34) {
                ComposerCoverSection(
                    coverImage: coverImage,
                    hasVisionBoard: hasVisionBoard,
                    onEditCover: onEditCover,
                    onRemoveCover: onRemoveCover
                )

                ComposerPiecePickers(
                    polaroidItems: $polaroidItems,
                    videoItems: $videoItems,
                    stickerItems: $stickerItems
                )

                if !polaroids.isEmpty {
                    ComposerPhotoStrip(
                        polaroids: $polaroids,
                        focusedField: $focusedField,
                        onRemovePolaroid: onRemovePolaroid
                    )
                }

                if !videos.isEmpty {
                    ComposerVideoStrip(
                        videos: videos,
                        onPreviewVideo: onPreviewVideo,
                        onRemoveVideo: onRemoveVideo
                    )
                }

                if !stickers.isEmpty {
                    ComposerStickerGrid(stickers: stickers, onRemoveSticker: onRemoveSticker)
                }
            }
        }
    }
}

private struct ComposerCoverSection: View {
    let coverImage: UIImage?
    let hasVisionBoard: Bool
    let onEditCover: () -> Void
    let onRemoveCover: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EpochEyebrow("The cover")

            ZStack(alignment: .topTrailing) {
                Button {
                    EpochHaptics.tap()
                    onEditCover()
                } label: {
                    ComposerCoverPreview(coverImage: coverImage, hasVisionBoard: hasVisionBoard)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(hasVisionBoard ? "Edit cover" : "Design a cover")

                if hasVisionBoard {
                    ComposerRemoveBadge(title: "Remove cover", onRemove: onRemoveCover)
                }
            }
        }
    }
}

private struct ComposerCoverPreview: View {
    let coverImage: UIImage?
    let hasVisionBoard: Bool

    var body: some View {
        Color.clear
            .aspectRatio(EpochMetrics.coverAspectRatio, contentMode: .fit)
            .overlay {
                if let coverImage {
                    Image(uiImage: coverImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    EpochPaperMeshFill()
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "wand.and.stars")
                                    .font(.title3)
                                    .foregroundStyle(EpochPalette.rose)

                                Text("Design the face of this capsule")
                                    .font(.epochFootnote)
                                    .foregroundStyle(EpochPalette.cocoa)
                            }
                        }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous)
                    .strokeBorder(
                        EpochPalette.peach.opacity(hasVisionBoard ? 0.4 : 0.7),
                        style: hasVisionBoard
                            ? StrokeStyle(lineWidth: 1)
                            : StrokeStyle(lineWidth: 1, dash: [6, 5])
                    )
            }
    }
}

private struct ComposerPiecePickers: View {
    @Binding var polaroidItems: [PhotosPickerItem]
    @Binding var videoItems: [PhotosPickerItem]
    @Binding var stickerItems: [PhotosPickerItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EpochEyebrow("Add pieces")

            HStack(spacing: 12) {
                VisualAssetMultiPickerButton(
                    selection: $polaroidItems,
                    title: "Photos",
                    systemImage: "photo",
                    labelStyle: .tile
                )

                VisualAssetMultiPickerButton(
                    selection: $videoItems,
                    title: "Videos",
                    systemImage: "video",
                    matching: .videos,
                    labelStyle: .tile
                )

                VisualAssetMultiPickerButton(
                    selection: $stickerItems,
                    title: "Stickers",
                    systemImage: "seal",
                    labelStyle: .tile
                )
            }
        }
    }
}

private struct ComposerPhotoStrip: View {
    @Binding var polaroids: [ProcessedVisualAsset]
    @FocusState.Binding var focusedField: CapsuleComposerField?
    let onRemovePolaroid: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EpochEyebrow("Photos")

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    ForEach($polaroids) { $polaroid in
                        VStack(alignment: .leading, spacing: 10) {
                            PolaroidFrame(
                                image: polaroid.previewImage,
                                caption: polaroid.caption
                            )
                            .overlay(alignment: .topTrailing) {
                                ComposerRemoveBadge {
                                    onRemovePolaroid(polaroid.id)
                                }
                            }

                            TextField(
                                "Caption",
                                text: $polaroid.caption,
                                prompt: Text("Add a caption…").foregroundStyle(EpochPalette.cocoa),
                                axis: .vertical
                            )
                            .font(.system(.footnote, design: .serif).italic())
                            .foregroundStyle(EpochPalette.ink)
                            .focused($focusedField, equals: .polaroidCaption(polaroid.id))

                            HairlineField(
                                isFocused: focusedField == .polaroidCaption(polaroid.id))
                        }
                        .frame(width: 220)
                    }
                }
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct ComposerVideoStrip: View {
    let videos: [DraftVideoMemory]
    let onPreviewVideo: (DraftVideoMemory) -> Void
    let onRemoveVideo: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EpochEyebrow("Videos")

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    ForEach(videos) { video in
                        Button {
                            EpochHaptics.tap()
                            onPreviewVideo(video)
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                Image(uiImage: video.previewImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 230, height: 144)
                                    .clipShape(
                                        RoundedRectangle(
                                            cornerRadius: EpochMetrics.tile, style: .continuous)
                                    )

                                EpochShadeMeshFill()
                                    .clipShape(
                                        RoundedRectangle(
                                            cornerRadius: EpochMetrics.tile, style: .continuous)
                                    )

                                HStack {
                                    Image(systemName: "play.fill")
                                        .font(.caption)

                                    Spacer()

                                    Text(video.durationLabel)
                                        .font(.epochCaption)
                                }
                                .foregroundStyle(.white)
                                .padding(12)
                                .frame(width: 230)
                            }
                        }
                        .buttonStyle(.plain)
                        .overlay(alignment: .topTrailing) {
                            ComposerRemoveBadge {
                                onRemoveVideo(video.id)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct ComposerStickerGrid: View {
    let stickers: [ProcessedVisualAsset]
    let onRemoveSticker: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EpochEyebrow("Stickers")

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 90, maximum: 120), spacing: 14)],
                alignment: .leading, spacing: 14
            ) {
                ForEach(stickers) { sticker in
                    Image(uiImage: sticker.previewImage)
                        .resizable()
                        .scaledToFit()
                        .padding(10)
                        .background(
                            EpochPalette.cream.opacity(0.85),
                            in: .rect(cornerRadius: EpochMetrics.tile)
                        )
                        .overlay(alignment: .topTrailing) {
                            ComposerRemoveBadge {
                                onRemoveSticker(sticker.id)
                            }
                        }
                }
            }
        }
    }
}

private struct ComposerRemoveBadge: View {
    var title: LocalizedStringKey = "Remove"
    let onRemove: () -> Void

    var body: some View {
        Button {
            EpochHaptics.tap()
            onRemove()
        } label: {
            Label(title, systemImage: "xmark")
                .labelStyle(.iconOnly)
                .font(.caption2.weight(.bold))
                .foregroundStyle(EpochPalette.cocoa)
                .padding(8)
                .background(.white.opacity(0.95), in: .circle)
                .overlay {
                    Circle().strokeBorder(EpochPalette.peach.opacity(0.5), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
        }
        .buttonStyle(EpochPlainButtonStyle())
    }
}


struct ComposerVoiceStep: View {
    let recordingStartDate: Date?
    let recordedAudioURLs: [URL]
    let activeAudioURL: URL?
    let isAudioPlaying: Bool
    let onImportAudio: () -> Void
    let onToggleRecording: () -> Void
    let onTogglePlayback: (URL) -> Void
    let onDeleteAudio: (URL) -> Void

    private var isRecording: Bool {
        recordingStartDate != nil
    }

    var body: some View {
        ComposerStepScaffold(step: .voice) {
            VStack(alignment: .leading, spacing: 34) {
                VStack(spacing: 20) {
                    RecordButton(isRecording: isRecording, onToggle: onToggleRecording)

                    if let recordingStartDate {
                        Text(recordingStartDate, style: .timer)
                            .font(.epochHeadline)
                            .monospacedDigit()
                            .foregroundStyle(EpochPalette.rose)
                    }

                    Text(
                        isRecording
                            ? "Recording — tap to keep it."
                            : "Voices age better than anything else you can seal."
                    )
                    .font(.epochWhisper)
                    .foregroundStyle(isRecording ? EpochPalette.rose : EpochPalette.cocoa)
                    .multilineTextAlignment(.center)

                    Button("Import a recording instead") {
                        EpochHaptics.tap()
                        onImportAudio()
                    }
                    .buttonStyle(EpochPlainButtonStyle())
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
                    .underline()
                    .disabled(isRecording)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)

                if !recordedAudioURLs.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        EpochEyebrow("Kept so far")

                        ForEach(Array(recordedAudioURLs.enumerated()), id: \.element) { index, url in
                            ComposerMemoRow(
                                title: "Memo \(index + 1)",
                                isPlaying: activeAudioURL == url && isAudioPlaying,
                                onTogglePlayback: { onTogglePlayback(url) },
                                onDelete: { onDeleteAudio(url) }
                            )
                        }
                    }
                }
            }
        }
    }
}

private struct RecordButton: View {
    let isRecording: Bool
    let onToggle: () -> Void

    var body: some View {
        Button {
            EpochHaptics.emphasis()
            onToggle()
        } label: {
            ZStack {
                Circle()
                    .fill(isRecording ? EpochPalette.rose : EpochPalette.cream)
                    .frame(width: 96, height: 96)
                    .overlay {
                        Circle().strokeBorder(
                            isRecording ? .white.opacity(0.35) : EpochPalette.peach.opacity(0.6),
                            lineWidth: 1
                        )
                    }
                    .shadow(
                        color: (isRecording ? EpochPalette.rose : EpochPalette.cocoa).opacity(0.25),
                        radius: 12, y: 8
                    )

                Image(systemName: isRecording ? "stop.fill" : "mic")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(isRecording ? .white : EpochPalette.rose)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRecording ? "Stop recording" : "Record a voice memo")
    }
}

private struct ComposerMemoRow: View {
    let title: String
    let isPlaying: Bool
    let onTogglePlayback: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onTogglePlayback) {
                Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    .labelStyle(.iconOnly)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(isPlaying ? .white : EpochPalette.rose)
                    .frame(width: 38, height: 38)
                    .background(
                        isPlaying ? AnyShapeStyle(EpochPalette.rose) : AnyShapeStyle(.white),
                        in: .circle
                    )
                    .overlay {
                        Circle().strokeBorder(EpochPalette.rose.opacity(0.5), lineWidth: 1)
                    }
            }
            .buttonStyle(EpochPlainButtonStyle())

            Text(title)
                .font(.epochSubheadline)
                .foregroundStyle(EpochPalette.ink)

            Spacer()

            Button("Delete \(title)", systemImage: "xmark", action: onDelete)
                .labelStyle(.iconOnly)
                .font(.caption.weight(.semibold))
                .foregroundStyle(EpochPalette.cocoa)
                .buttonStyle(EpochPlainButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            EpochPalette.cream.opacity(0.8),
            in: .rect(cornerRadius: EpochMetrics.tile)
        )
    }
}


struct ComposerMomentStep: View {
    @Binding var unlockDate: Date

    let selectedEventSummary: String?
    let isRequestingLocation: Bool
    let isCustomLocation: Bool
    let locationSummary: String?
    let locationErrorMessage: String?
    let onPickEvent: () -> Void
    let onChooseLocation: () -> Void
    let onUseCurrentLocation: () -> Void
    let onRemoveLocation: () -> Void

    private static let presets: [(label: String, months: Int)] = [
        ("6 months", 6), ("1 year", 12), ("5 years", 60), ("10 years", 120),
    ]

    private var startOfTodayBinding: Binding<Date> {
        Binding(
            get: { Calendar.autoupdatingCurrent.startOfDay(for: unlockDate) },
            set: { unlockDate = Calendar.autoupdatingCurrent.startOfDay(for: $0) }
        )
    }

    private var waitSummary: String {
        let calendar = Calendar.autoupdatingCurrent
        let days =
            calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: Date()),
                to: calendar.startOfDay(for: unlockDate)
            ).day ?? 0

        switch days {
        case ..<1: return "That's today — barely a wait at all."
        case 1: return "One day of waiting."
        default: return "\(days) days of waiting."
        }
    }

    var body: some View {
        ComposerStepScaffold(step: .moment) {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        ForEach(Self.presets, id: \.months) { preset in
                            PresetChip(
                                label: preset.label,
                                isSelected: isPresetSelected(months: preset.months)
                            ) {
                                EpochHaptics.tap()
                                applyPreset(months: preset.months)
                            }
                        }
                    }

                    DatePicker(
                        "Return date",
                        selection: startOfTodayBinding,
                        in: Calendar.autoupdatingCurrent.startOfDay(for: .now)...,
                        displayedComponents: [.date]
                    )
                    .datePickerStyle(.graphical)
                    .tint(EpochPalette.rose)
                    .id(unlockDate)
                    .frame(maxWidth: 380)
                    .frame(maxWidth: .infinity, minHeight: 420, alignment: .top)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        EpochPalette.cream.opacity(0.7),
                        in: .rect(cornerRadius: EpochMetrics.tile)
                    )

                    Text(waitSummary)
                        .font(.epochWhisper)
                        .foregroundStyle(EpochPalette.cocoa)
                }

                VStack(alignment: .leading, spacing: 12) {
                    EpochEyebrow("Tie it to the world")

                    ComposerDetailRow(
                        systemImage: "calendar.badge.clock",
                        title: selectedEventSummary ?? "Anchor a calendar moment",
                        subtitle: selectedEventSummary == nil
                            ? "Optional — link an event you'll remember." : "Anchored",
                        showsChevron: true
                    ) {
                        EpochHaptics.tap()
                        onPickEvent()
                    }

                    ComposerLocationRow(
                        isRequestingLocation: isRequestingLocation,
                        isCustomLocation: isCustomLocation,
                        locationSummary: locationSummary,
                        locationErrorMessage: locationErrorMessage,
                        onChooseLocation: onChooseLocation,
                        onUseCurrentLocation: onUseCurrentLocation,
                        onRemoveLocation: onRemoveLocation
                    )
                }
            }
        }
    }

    private func isPresetSelected(months: Int) -> Bool {
        let calendar = Calendar.autoupdatingCurrent
        let target = calendar.date(
            byAdding: .month, value: months, to: calendar.startOfDay(for: Date()))
        return target.map { calendar.isDate($0, inSameDayAs: unlockDate) } ?? false
    }

    private func applyPreset(months: Int) {
        let calendar = Calendar.autoupdatingCurrent
        if let date = calendar.date(
            byAdding: .month, value: months, to: calendar.startOfDay(for: Date()))
        {
            unlockDate = date
        }
    }
}

private struct PresetChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.epochFootnote)
                .foregroundStyle(isSelected ? .white : EpochPalette.ink)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(
                    isSelected
                        ? AnyShapeStyle(EpochPalette.rose)
                        : AnyShapeStyle(.white.opacity(0.85)),
                    in: .capsule
                )
                .overlay {
                    Capsule().strokeBorder(
                        isSelected ? .clear : EpochPalette.peach.opacity(0.5), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct ComposerDetailRow: View {
    let systemImage: String
    let title: String
    let subtitle: String
    var showsChevron = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.body)
                    .foregroundStyle(EpochPalette.rose)
                    .frame(width: 26)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.epochSubheadline)
                        .foregroundStyle(EpochPalette.ink)
                        .multilineTextAlignment(.leading)

                    Text(subtitle)
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(EpochPalette.cocoa)
                }
            }
            .padding(16)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(
            EpochPalette.cream.opacity(0.8),
            in: .rect(cornerRadius: EpochMetrics.tile)
        )
    }
}

private struct ComposerLocationRow: View {
    let isRequestingLocation: Bool
    let isCustomLocation: Bool
    let locationSummary: String?
    let locationErrorMessage: String?
    let onChooseLocation: () -> Void
    let onUseCurrentLocation: () -> Void
    let onRemoveLocation: () -> Void

    private var title: String {
        if isRequestingLocation { return "Finding this spot…" }
        return locationSummary ?? "Add a place"
    }

    private var subtitle: String {
        if let locationErrorMessage { return "\(locationErrorMessage) You can still pick a spot on the map." }
        if locationSummary == nil { return "Optional — pick a spot on the map." }
        return isCustomLocation
            ? "Chosen on the map — tap to move it."
            : "Where you're standing — tap to pick another spot."
    }

    var body: some View {
        HStack(spacing: 14) {
            Button {
                EpochHaptics.tap()
                onChooseLocation()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.body)
                        .foregroundStyle(EpochPalette.rose)
                        .frame(width: 26)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.epochSubheadline)
                            .foregroundStyle(EpochPalette.ink)
                            .multilineTextAlignment(.leading)

                        Text(subtitle)
                            .font(.epochFootnote)
                            .foregroundStyle(EpochPalette.cocoa)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: 8)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the map to choose a spot")

            Group {
                if locationSummary == nil {
                    Button("Use current location", systemImage: "location") {
                        EpochHaptics.tap()
                        onUseCurrentLocation()
                    }
                    .disabled(isRequestingLocation)
                } else {
                    Button("Remove place", systemImage: "xmark") {
                        EpochHaptics.tap()
                        onRemoveLocation()
                    }
                }
            }
            .labelStyle(.iconOnly)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(EpochPalette.rose)
            .buttonStyle(EpochPlainButtonStyle())
        }
        .padding(16)
        .background(
            EpochPalette.cream.opacity(0.8),
            in: .rect(cornerRadius: EpochMetrics.tile)
        )
    }
}


struct ComposerSealStep: View {
    let draft: CreateCapsuleDraft
    let sealHint: String?

    var body: some View {
        ComposerStepScaffold(step: .seal) {
            VStack(alignment: .leading, spacing: 26) {
                ComposerSealSummaryCard(draft: draft)

                Text(
                    "Once sealed, this capsule waits for its day. You can open it early, but the wait is half the magic."
                )
                .font(.epochWhisper)
                .foregroundStyle(EpochPalette.cocoa)
                .fixedSize(horizontal: false, vertical: true)

                if let sealHint {
                    Label(sealHint, systemImage: "info.circle")
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.rose)
                }
            }
        }
    }
}

struct ComposerSealSummaryCard: View {
    let draft: CreateCapsuleDraft

    private var inventory: String {
        let counts = [
            (draft.polaroids.count, "photo"),
            (draft.videoMemories.count, "video"),
            (draft.textNotes.count, "note"),
            (draft.recordedAudioURLs.count, "voice memo"),
            (draft.stickers.count, "sticker"),
        ]
        let pieces = counts.compactMap { count, noun in
            count > 0 ? "\(count) \(noun)\(count == 1 ? "" : "s")" : nil
        }
        return pieces.isEmpty ? "Nothing inside yet" : pieces.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let coverImage = draft.visionBoard.coverPreviewImage {
                Image(uiImage: coverImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .aspectRatio(EpochMetrics.coverAspectRatio, contentMode: .fit)
                    .clipShape(
                        RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(draft.trimmedTitle.isEmpty ? "Untitled capsule" : draft.trimmedTitle)
                    .font(.epochDisplay(.title2))
                    .foregroundStyle(EpochPalette.ink)

                if !draft.trimmedDescription.isEmpty {
                    Text(draft.trimmedDescription)
                        .font(.epochWhisper)
                        .foregroundStyle(EpochPalette.cocoa)
                }
            }

            Rectangle()
                .fill(EpochPalette.peach.opacity(0.4))
                .frame(height: 1)

            VStack(alignment: .leading, spacing: 10) {
                SealMetaLine(label: "Inside", value: inventory)
                SealMetaLine(
                    label: "Returns",
                    value: draft.unlockDate.formatted(date: .long, time: .omitted)
                )
                if let locationSummary = draft.burialLocationSummary {
                    SealMetaLine(label: "Planted", value: locationSummary)
                }
            }
        }
        .padding(EpochMetrics.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EpochCardSurface())
    }
}

private struct SealMetaLine: View {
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
                .frame(width: 84, alignment: .leading)

            Text(value)
                .font(.epochFootnote)
                .foregroundStyle(EpochPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}


struct ComposerFooter: View {
    let step: ComposerStep
    let canContinue: Bool
    let canSealCapsule: Bool
    let isSealingCapsule: Bool
    let onBack: () -> Void
    let onNext: () -> Void
    let onSeal: () -> Void

    private var progress: Double {
        Double(step.rawValue + 1) / Double(ComposerStep.allCases.count)
    }

    var body: some View {
        VStack(spacing: 14) {
            ProgressView(value: progress)
                .progressViewStyle(.linear)
                .tint(EpochPalette.rose)
                .animation(.spring(response: 0.4, dampingFraction: 0.9), value: step)

            if step == .words, !canContinue {
                Text("Give your capsule a name to continue")
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
            }

            HStack(spacing: 12) {
                if step.previous != nil {
                    Button("Back", systemImage: "chevron.left", action: onBack)
                        .buttonStyle(EpochSecondaryButtonStyle())
                }

                if step == .seal {
                    Button(
                        isSealingCapsule ? "Sealing…" : "Seal this capsule",
                        systemImage: "lock.fill",
                        action: onSeal
                    )
                    .buttonStyle(EpochPrimaryButtonStyle())
                    .disabled(!canSealCapsule || isSealingCapsule)
                } else {
                    Button("Continue", action: onNext)
                        .buttonStyle(EpochPrimaryButtonStyle())
                        .disabled(!canContinue)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .background(.bar)
    }
}


struct SealCeremonyView: View {
    let draft: CreateCapsuleDraft
    let startDate: Date
    let onFinish: () -> Void

    @State private var isFlying = false
    @State private var isGone = false
    @State private var showsFarewell = false

    var body: some View {
        ZStack {
            SealCelebrationBackground(startDate: startDate)
                .ignoresSafeArea()

            ComposerSealSummaryCard(draft: draft)
                .frame(maxWidth: 480)
                .scaleEffect(isFlying ? 0.22 : 1)
                .rotationEffect(.degrees(isFlying ? -7 : 0))
                .offset(y: isFlying ? -900 : 0)
                .animation(.easeIn(duration: 1.5), value: isFlying)
                .opacity(isGone ? 0 : 1)
                .animation(.easeOut(duration: 0.4), value: isGone)
                .padding(28)

            VStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(EpochPalette.gold)

                Text("Off it goes!")
                    .font(.epochDisplay(.title))
                    .foregroundStyle(EpochPalette.ink)

                Text(
                    "See you \(draft.unlockDate.formatted(date: .long, time: .omitted)) — it'll be worth the wait."
                )
                .font(.epochWhisper)
                .foregroundStyle(EpochPalette.cocoa)
                .multilineTextAlignment(.center)
            }
            .padding(28)
            .opacity(showsFarewell ? 1 : 0)
            .offset(y: showsFarewell ? 0 : 14)
        }
        .overlay {
            Button(action: onFinish) {
                Text("Tap to skip")
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
                    .padding(28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            isFlying = true

            try? await Task.sleep(for: .milliseconds(1350))
            isGone = true
            withAnimation(.easeOut(duration: 0.8)) {
                showsFarewell = true
            }

            try? await Task.sleep(for: .milliseconds(1700))
            guard !Task.isCancelled else { return }
            onFinish()
        }
    }
}

#Preview("Moment step") {
    @Previewable @State var unlockDate = Calendar.autoupdatingCurrent.date(
        byAdding: .year, value: 1, to: .now)!

    return ZStack {
        EpochMeshBackground()
            .ignoresSafeArea()

        ScrollView {
            ComposerMomentStep(
                unlockDate: $unlockDate,
                selectedEventSummary: nil,
                isRequestingLocation: false,
                isCustomLocation: false,
                locationSummary: "Port Chester, New York",
                locationErrorMessage: nil,
                onPickEvent: {},
                onChooseLocation: {},
                onUseCurrentLocation: {},
                onRemoveLocation: {}
            )
        }
    }
    .preferredColorScheme(.light)
}

#Preview("Memories step") {
    @Previewable @State var polaroidItems: [PhotosPickerItem] = []
    @Previewable @State var stickerItems: [PhotosPickerItem] = []
    @Previewable @State var videoItems: [PhotosPickerItem] = []
    @Previewable @State var polaroids: [ProcessedVisualAsset] = []
    @Previewable @FocusState var focusedField: CapsuleComposerField?

    return ZStack {
        EpochMeshBackground()
            .ignoresSafeArea()

        ScrollView {
            ComposerMemoriesStep(
                polaroidItems: $polaroidItems,
                stickerItems: $stickerItems,
                videoItems: $videoItems,
                polaroids: $polaroids,
                focusedField: $focusedField,
                coverImage: nil,
                hasVisionBoard: false,
                stickers: [],
                videos: [],
                onEditCover: {},
                onRemoveCover: {},
                onPreviewVideo: { _ in },
                onRemovePolaroid: { _ in },
                onRemoveSticker: { _ in },
                onRemoveVideo: { _ in }
            )
        }
    }
    .preferredColorScheme(.light)
}
