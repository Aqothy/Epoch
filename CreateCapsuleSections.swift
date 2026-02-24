import PhotosUI
import SwiftUI
import UIKit

enum CapsuleComposerField: Hashable {
    case title
    case description
    case note(UUID)
    case polaroidCaption(UUID)
}

struct CreateCapsuleHeroCard: View {
    @Binding var title: String
    @Binding var description: String
    @Binding var unlockDate: Date
    @FocusState.Binding var focusedField: CapsuleComposerField?

    let locationSummary: String?
    let isRequestingLocation: Bool

    private var unlockDateBinding: Binding<Date> {
        Binding(
            get: { Calendar.autoupdatingCurrent.startOfDay(for: unlockDate) },
            set: { unlockDate = Calendar.autoupdatingCurrent.startOfDay(for: $0) }
        )
    }

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("EPOCH")
                            .font(.caption.weight(.bold))
                            .tracking(2)
                            .foregroundStyle(EpochPalette.rose)

                        Text("Build a future you will want to open")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)
                    }

                    Spacer()

                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [EpochPalette.peach, EpochPalette.coral],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 76, height: 92)

                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(EpochPalette.cream.opacity(0.9))
                            .frame(width: 58, height: 68)
                            .overlay(
                                Image(systemName: "shippingbox.fill")
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(EpochPalette.rose)
                            )
                    }
                    .rotationEffect(.degrees(-6))
                    .shadow(color: EpochPalette.coral.opacity(0.18), radius: 18, y: 14)
                }

                VStack(alignment: .leading, spacing: 12) {
                    TextField("Name this capsule...", text: $title)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(EpochPalette.ink)
                        .focused($focusedField, equals: .title)

                    TextField(
                        "Describe the feeling, the era, or why this capsule matters...",
                        text: $description, axis: .vertical
                    )
                    .font(.system(.body, design: .rounded))
                    .lineLimit(3, reservesSpace: true)
                    .padding(14)
                    .background(Color.white.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .focused($focusedField, equals: .description)

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Open on")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(EpochPalette.cocoa)
                            DatePicker(
                                "", selection: unlockDateBinding, displayedComponents: [.date]
                            )
                            .labelsHidden()
                        }

                        Spacer()

                        EpochPill(
                            title: isRequestingLocation
                                ? "Burying here..." : (locationSummary ?? "Locating burial spot"),
                            systemImage: "location.fill"
                        )
                    }
                }
            }
        }
    }
}

struct CreateCapsuleNotesSection: View {
    @Binding var notes: [CapsuleNoteDraft]
    @FocusState.Binding var focusedField: CapsuleComposerField?

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                EpochSectionHeader(
                    eyebrow: "Notes",
                    title: "Tell your future self something",
                    detail: "Each thought gets its own note card."
                )

                ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                    StickyNoteCard(tint: noteTint(for: index)) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Note \(index + 1)")
                                    .font(.system(.headline, design: .serif))
                                    .foregroundStyle(EpochPalette.ink)

                                Spacer()

                                if notes.count > 1 {
                                    Button("Remove") {
                                        EpochHaptics.tap()
                                        removeNote(id: note.id)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(EpochPalette.rose)
                                }
                            }

                            TextEditor(text: noteBinding(for: note.id))
                                .font(.system(size: 18, weight: .medium, design: .serif))
                                .foregroundStyle(EpochPalette.ink)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 120)
                                .background(Color.clear)
                                .focused($focusedField, equals: .note(note.id))
                        }
                    }
                }

                Button {
                    EpochHaptics.tap()
                    notes.append(CapsuleNoteDraft())
                } label: {
                    Label("Add another note", systemImage: "plus")
                }
                .buttonStyle(EpochSecondaryButtonStyle())
            }
        }
    }

    private func noteBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: { notes.first(where: { $0.id == id })?.text ?? "" },
            set: { newValue in
                guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
                notes[index].text = newValue
            }
        )
    }

    private func removeNote(id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes.remove(at: index)
    }

    private func noteTint(for index: Int) -> Color {
        let tints = [EpochPalette.cream, EpochPalette.peach.opacity(0.85), Color.white]
        return tints[index % tints.count]
    }
}

struct CreateCapsuleEventSection: View {
    let selectedEventSummary: String?
    let onPickEvent: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                EpochSectionHeader(
                    eyebrow: "Context",
                    title: "Anchor it to a moment",
                    detail: "Attach a calendar event — a concert, a birthday, a headline."
                )

                Button(action: onPickEvent) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(
                                selectedEventSummary == nil
                                    ? "Pick an anchor event" : "Event attached"
                            )
                            .font(.system(.headline, design: .rounded))
                            Text(
                                selectedEventSummary
                                    ?? "Give this capsule a timestamp that will instantly bring the era back."
                            )
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(EpochPalette.cocoa)
                            .multilineTextAlignment(.leading)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(EpochPalette.rose)
                    }
                    .padding(18)
                    .background(EpochPalette.cream.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct CreateCapsuleLocationSection: View {
    let isRequestingLocation: Bool
    let locationSummary: String?
    let errorMessage: String?
    let onRefreshLocation: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                EpochSectionHeader(
                    eyebrow: "Burial",
                    title: "Digitally buried where you create it",
                    detail:
                        "Location is automatic here so every capsule feels like it belongs to a real place."
                )

                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(EpochPalette.peach.opacity(0.46))
                            .frame(width: 54, height: 54)

                        Image(
                            systemName: isRequestingLocation
                                ? "location.north.line.fill" : "location.fill"
                        )
                        .font(.title3.weight(.bold))
                        .foregroundStyle(EpochPalette.rose)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(locationTitle)
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        Text(locationDetail)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(EpochPalette.cocoa)
                    }

                    Spacer()
                }

                Button("Refresh burial spot") {
                    EpochHaptics.tap()
                    onRefreshLocation()
                }
                .buttonStyle(EpochSecondaryButtonStyle())
            }
        }
    }

    private var locationTitle: String {
        if let locationSummary {
            return locationSummary
        }
        if let errorMessage {
            return errorMessage
        }
        return isRequestingLocation
            ? "Finding your current place..." : "Waiting on location permission"
    }

    private var locationDetail: String {
        if locationSummary != nil {
            return "The burial location will be sealed into the capsule automatically."
        }
        if errorMessage != nil {
            return "Try again after allowing location access."
        }
        return
            "This keeps the experience immediate instead of turning it into another settings decision."
    }
}

struct CreateCapsuleAudioSection: View {
    let isRecording: Bool
    let recordedAudioURLs: [URL]
    let activeAudioURL: URL?
    let isAudioPlaying: Bool
    let onImportAudio: () -> Void
    let onToggleRecording: () -> Void
    let onTogglePlayback: (URL) -> Void
    let onDeleteAudio: (URL) -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                EpochSectionHeader(
                    eyebrow: "Voice",
                    title: "Capture the tone of the moment",
                    detail:
                        "A future version of you will care about your voice more than perfect wording."
                )

                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        isRecording
                                            ? EpochPalette.rose.opacity(0.9) : EpochPalette.peach,
                                        isRecording
                                            ? EpochPalette.coral.opacity(0.45)
                                            : EpochPalette.coral.opacity(0.25),
                                    ],
                                    center: .center,
                                    startRadius: 10,
                                    endRadius: 64
                                )
                            )
                            .frame(width: 92, height: 92)

                        Image(systemName: isRecording ? "mic.fill" : "mic")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(isRecording ? "Recording live..." : "Voice memo studio")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        Text(
                            isRecording
                                ? "Recording in progress."
                                : "Record now or import a favorite clip from your library."
                        )
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(EpochPalette.cocoa)
                    }
                }

                HStack(spacing: 12) {
                    Button(isRecording ? "Stop recording" : "Record voice memo") {
                        EpochHaptics.emphasis()
                        onToggleRecording()
                    }
                    .buttonStyle(EpochPrimaryButtonStyle())

                    Button("Import clip") {
                        EpochHaptics.tap()
                        onImportAudio()
                    }
                    .buttonStyle(EpochSecondaryButtonStyle())
                }

                if !recordedAudioURLs.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(recordedAudioURLs.enumerated()), id: \.element) {
                            index, url in
                            CreateCapsuleAudioPreviewRow(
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

private struct CreateCapsuleAudioPreviewRow: View {
    let title: String
    let isPlaying: Bool
    let onTogglePlayback: () -> Void
    let onDelete: () -> Void

    private var statusText: String {
        isPlaying ? "Playing" : "Ready to play"
    }

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onTogglePlayback) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(EpochPalette.rose)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text(statusText)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }

            Spacer()

            Button("Delete", role: .destructive, action: onDelete)
                .buttonStyle(EpochSecondaryButtonStyle())
        }
        .padding(14)
        .background(EpochPalette.cream.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct CreateCapsuleVisualSection: View {
    @Binding var polaroidItems: [PhotosPickerItem]
    @Binding var stickerItems: [PhotosPickerItem]
    @Binding var videoItems: [PhotosPickerItem]
    @FocusState.Binding var focusedField: CapsuleComposerField?

    let isProcessingPolaroids: Bool
    let isProcessingSticker: Bool
    let isProcessingVideos: Bool
    let polaroids: [ProcessedVisualAsset]
    let stickers: [ProcessedVisualAsset]
    let videos: [DraftVideoMemory]
    let onPreviewVideo: (DraftVideoMemory) -> Void
    let onUpdatePolaroidCaption: (UUID, String) -> Void
    let onRemovePolaroid: (Int) -> Void
    let onRemoveSticker: (Int) -> Void
    let onRemoveVideo: (Int) -> Void

    private var stickerColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 108, maximum: 140), spacing: 14, alignment: .top)]
    }

    private var videoColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 220, maximum: 280), spacing: 16, alignment: .top)]
    }

    private var processingStatusMessage: String? {
        if isProcessingPolaroids {
            return "Developing polaroids..."
        }
        if isProcessingSticker {
            return "Cutting out stickers..."
        }
        if isProcessingVideos {
            return "Spooling video memories..."
        }
        return nil
    }

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                EpochSectionHeader(
                    eyebrow: "Memories",
                    title: "Make it feel real",
                    detail: "Add polaroids, stickers, and video clips."
                )

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $polaroidItems, matching: .images) {
                            Label("Add polaroids", systemImage: "photo.stack")
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())

                        PhotosPicker(selection: $stickerItems, matching: .images) {
                            Label("Add stickers", systemImage: "sparkles")
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())

                        PhotosPicker(selection: $videoItems, matching: .videos) {
                            Label("Add videos", systemImage: "video.badge.plus")
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            PhotosPicker(selection: $polaroidItems, matching: .images) {
                                Label("Add polaroids", systemImage: "photo.stack")
                            }
                            .buttonStyle(EpochSecondaryButtonStyle())

                            PhotosPicker(selection: $stickerItems, matching: .images) {
                                Label("Add stickers", systemImage: "sparkles")
                            }
                            .buttonStyle(EpochSecondaryButtonStyle())
                        }

                        PhotosPicker(selection: $videoItems, matching: .videos) {
                            Label("Add videos", systemImage: "video.badge.plus")
                        }
                        .buttonStyle(EpochSecondaryButtonStyle())
                    }
                }

                if let processingStatusMessage {
                    Text(processingStatusMessage)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(EpochPalette.cocoa)
                }

                if !polaroids.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(Array(polaroids.enumerated()), id: \.element.id) {
                                index, polaroid in
                                VStack(alignment: .leading, spacing: 12) {
                                    PolaroidFrame(
                                        image: polaroid.previewImage,
                                        caption: polaroid.caption
                                    )
                                    .frame(width: 188)

                                    TextField(
                                        "Caption this memory...",
                                        text: Binding(
                                            get: { polaroid.caption },
                                            set: { onUpdatePolaroidCaption(polaroid.id, $0) }
                                        ),
                                        axis: .vertical
                                    )
                                    .font(.system(.body, design: .serif))
                                    .padding(12)
                                    .background(Color.white.opacity(0.85))
                                    .clipShape(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    )
                                    .focused($focusedField, equals: .polaroidCaption(polaroid.id))
                                    .frame(width: 188)

                                    Button("Remove") {
                                        EpochHaptics.tap()
                                        onRemovePolaroid(index)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(EpochPalette.rose)
                                }
                                .frame(width: 188)
                            }
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 2)
                    }
                }

                if !videos.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Video memories")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        LazyVGrid(columns: videoColumns, alignment: .leading, spacing: 16) {
                            ForEach(Array(videos.enumerated()), id: \.element.id) { index, video in
                                VStack(alignment: .leading, spacing: 12) {
                                    Button {
                                        EpochHaptics.tap()
                                        onPreviewVideo(video)
                                    } label: {
                                        CreateCapsuleVideoPreviewCard(
                                            previewImage: video.previewImage,
                                            durationLabel: video.durationLabel
                                        )
                                    }
                                    .buttonStyle(.plain)

                                    Button("Remove") {
                                        EpochHaptics.tap()
                                        onRemoveVideo(index)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(EpochPalette.rose)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }

                if !stickers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Sticker stash")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        LazyVGrid(columns: stickerColumns, alignment: .leading, spacing: 14) {
                            ForEach(Array(stickers.enumerated()), id: \.element.id) {
                                index, sticker in
                                VStack(spacing: 10) {
                                    Image(uiImage: sticker.previewImage)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 88, height: 88)
                                        .padding(10)
                                        .background(Color.white.opacity(0.86))
                                        .clipShape(
                                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        )
                                        .shadow(
                                            color: EpochPalette.coral.opacity(0.14), radius: 16,
                                            y: 10)

                                    Button("Remove") {
                                        EpochHaptics.tap()
                                        onRemoveSticker(index)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(EpochPalette.rose)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
        }
    }
}

private struct CreateCapsuleVideoPreviewCard: View {
    let previewImage: UIImage
    let durationLabel: String

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(uiImage: previewImage)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .aspectRatio(16 / 10, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            LinearGradient(
                colors: [Color.black.opacity(0.72), Color.black.opacity(0.05)],
                startPoint: .bottom,
                endPoint: .top
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            HStack {
                Label("Preview", systemImage: "play.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.58))
                    .clipShape(Capsule())

                Spacer(minLength: 12)

                Text(durationLabel)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.58))
                    .clipShape(Capsule())
            }
            .padding(14)
        }
    }
}

struct CreateCapsuleVisionBoardSection: View {
    let coverImage: UIImage?
    let hasVisionBoard: Bool
    let onEditVisionBoard: () -> Void
    let onRemoveVisionBoard: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                EpochSectionHeader(
                    eyebrow: "Cover",
                    title: "Dress the capsule like a scrapbook shoebox",
                    detail: "The front cover should look like something you would keep on a shelf."
                )

                if let coverImage {
                    VStack(alignment: .leading, spacing: 14) {
                        Image(uiImage: coverImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(alignment: .bottomLeading) {
                                EpochPill(
                                    title: "Vision board cover",
                                    systemImage: "heart.text.square.fill"
                                )
                                .padding(16)
                            }

                        HStack(spacing: 12) {
                            Button("Edit cover") {
                                EpochHaptics.tap()
                                onEditVisionBoard()
                            }
                            .buttonStyle(EpochSecondaryButtonStyle())

                            Button("Remove cover", role: .destructive) {
                                EpochHaptics.tap()
                                onRemoveVisionBoard()
                            }
                            .buttonStyle(EpochSecondaryButtonStyle())
                        }
                    }
                } else {
                    Button(action: onEditVisionBoard) {
                        HStack(alignment: .center, spacing: 16) {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            EpochPalette.peach.opacity(0.9), EpochPalette.cream,
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 84, height: 84)
                                .overlay(
                                    Image(
                                        systemName: hasVisionBoard
                                            ? "paintpalette.fill" : "shippingbox.circle.fill"
                                    )
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundStyle(EpochPalette.rose)
                                )

                            VStack(alignment: .leading, spacing: 6) {
                                Text(
                                    hasVisionBoard
                                        ? "Keep editing your cover" : "Create a shoebox-style cover"
                                )
                                .font(.system(.headline, design: .rounded))
                                .foregroundStyle(EpochPalette.ink)

                                Text(
                                    "Use photos, stickers, text, and drawings to build the front of the capsule."
                                )
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(EpochPalette.cocoa)
                                .multilineTextAlignment(.leading)
                            }

                            Spacer()
                        }
                        .padding(18)
                        .background(EpochPalette.cream.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
