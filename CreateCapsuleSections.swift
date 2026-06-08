import PhotosUI
import SwiftUI
import UIKit

enum CapsuleComposerField: Hashable {
    case title
    case description
    case note(UUID)
    case polaroidCaption(UUID)
}

/// Compact, title-first hero. It's the first thing in the sheet, so it leads
/// with the capsule's name and the two facts that define it: when it opens and
/// where it's buried.
struct CreateCapsuleHeroCard: View {
    @Binding var title: String
    @Binding var description: String
    @Binding var unlockDate: Date
    @FocusState.Binding var focusedField: CapsuleComposerField?

    let isEditingDraft: Bool
    let locationSummary: String?
    let isRequestingLocation: Bool

    private var unlockDateBinding: Binding<Date> {
        Binding(
            get: { Calendar.autoupdatingCurrent.startOfDay(for: unlockDate) },
            set: { unlockDate = Calendar.autoupdatingCurrent.startOfDay(for: $0) }
        )
    }

    var body: some View {
        EpochCard(padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                EpochEyebrow(isEditingDraft ? "Draft Capsule" : "New Capsule")

                TextField("Name this capsule", text: $title)
                    .font(.epochTitle)
                    .foregroundStyle(EpochPalette.ink)
                    .focused($focusedField, equals: .title)

                TextField(
                    "Add a few words about why it matters…",
                    text: $description, axis: .vertical
                )
                .font(.epochBody)
                .foregroundStyle(EpochPalette.ink)
                .lineLimit(2...5)
                .focused($focusedField, equals: .description)

                Rectangle()
                    .fill(EpochPalette.peach.opacity(0.3))
                    .frame(height: 1)
                    .padding(.vertical, 2)

                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "calendar")
                            .font(.epochCallout.weight(.bold))
                            .foregroundStyle(EpochPalette.rose)
                        Text("Opens")
                            .font(.epochCallout.weight(.semibold))
                            .foregroundStyle(EpochPalette.cocoa)
                        DatePicker(
                            "", selection: unlockDateBinding, displayedComponents: [.date]
                        )
                        .labelsHidden()
                    }

                    Spacer(minLength: 8)

                    EpochPill(
                        title: isRequestingLocation
                            ? "Saving spot…" : (locationSummary ?? "Finding spot"),
                        systemImage: "location.fill"
                    )
                }
            }
        }
    }
}

/// The cover/vision-board section. Shows a true 4:3 preview of the cover the way
/// it will appear on the shelf, or an inviting "design a cover" call to action.
struct CreateCapsuleCoverSection: View {
    let coverImage: UIImage?
    let hasVisionBoard: Bool
    let onEditCover: () -> Void
    let onRemoveCover: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    EpochSectionHeader(
                        eyebrow: "Cover",
                        title: "The face of your capsule",
                        detail: "Photos, stickers, text & sketches."
                    )

                    Spacer(minLength: 12)

                    if hasVisionBoard {
                        Label("Saved", systemImage: "checkmark.circle.fill")
                            .font(.epochCaption)
                            .foregroundStyle(EpochPalette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(EpochPalette.cream.opacity(0.9), in: .capsule)
                    }
                }

                coverBanner
            }
        }
    }

    private var coverBanner: some View {
        Color.clear
            .aspectRatio(VisionBoardDraft.coverAspectRatio, contentMode: .fit)
            .overlay { coverContent }
            .clipShape(RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous))
            .overlay(alignment: .topTrailing) { coverActions }
            .contentShape(.rect)
            .onTapGesture {
                EpochHaptics.tap()
                onEditCover()
            }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(hasVisionBoard ? "Edit cover" : "Design a cover")
    }

    @ViewBuilder
    private var coverContent: some View {
        if let coverImage {
            Image(uiImage: coverImage)
                .resizable()
                .scaledToFill()
                .overlay {
                    LinearGradient(
                        colors: [.black.opacity(0.3), .clear],
                        startPoint: .bottom,
                        endPoint: .center
                    )
                }
                .overlay(alignment: .bottomLeading) {
                    Label("Tap to edit", systemImage: "wand.and.stars")
                        .font(.epochCaption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: .capsule)
                        .padding(14)
                }
        } else {
            coverPlaceholder
        }
    }

    private var coverPlaceholder: some View {
        ZStack {
            EpochPalette.cream.opacity(0.5)

            HStack(spacing: 16) {
                EpochCapsuleArtwork()
                    .frame(width: 72, height: 72)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Design a cover")
                        .font(.epochHeadline)
                        .foregroundStyle(EpochPalette.ink)

                    Text("Open the editor to make it yours.")
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.right")
                    .font(.epochCallout.weight(.bold))
                    .foregroundStyle(EpochPalette.rose)
            }
            .padding(20)
        }
        .overlay {
            RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous)
                .strokeBorder(
                    EpochPalette.peach.opacity(0.6),
                    style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])
                )
        }
    }

    @ViewBuilder
    private var coverActions: some View {
        if hasVisionBoard {
            Button {
                onRemoveCover()
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(.black.opacity(0.4), in: .circle)
                    .overlay { Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .padding(12)
            .accessibilityLabel("Remove cover")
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
                    eyebrow: "Words",
                    title: "Leave a note",
                    detail: "A message for your future self."
                )

                ForEach(notes.indices, id: \.self) { index in
                    let note = notes[index]
                    StickyNoteCard(tint: noteTint(for: index)) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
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

struct CreateCapsuleDetailsSection: View {
    let selectedEventSummary: String?
    let isRequestingLocation: Bool
    let locationSummary: String?
    let locationErrorMessage: String?
    let onPickEvent: () -> Void
    let onRefreshLocation: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                EpochSectionHeader(
                    eyebrow: "Details",
                    title: "Anchor & place",
                    detail: "Tie it to a moment and the spot you’re burying it."
                )

                VStack(spacing: 2) {
                    eventRow
                    rowDivider
                    locationRow
                }
                .padding(6)
                .background(EpochPalette.cream.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous))
            }
        }
    }

    private var eventRow: some View {
        Button {
            EpochHaptics.tap()
            onPickEvent()
        } label: {
            HStack(spacing: 14) {
                DetailIconBadge(systemImage: "calendar.badge.clock")

                VStack(alignment: .leading, spacing: 3) {
                    Text("Anchor moment")
                        .font(.epochHeadline)
                        .foregroundStyle(EpochPalette.ink)

                    Text(selectedEventSummary ?? "Link an event you’ll remember.")
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(EpochPalette.rose)
            }
            .padding(12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var locationRow: some View {
        HStack(spacing: 14) {
            DetailIconBadge(
                systemImage: isRequestingLocation
                    ? "location.north.line.fill" : "location.fill"
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(locationTitle)
                    .font(.epochHeadline)
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(2)

                Text(locationDetail)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button {
                EpochHaptics.tap()
                onRefreshLocation()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(EpochPalette.rose)
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.8), in: .circle)
                    .overlay {
                        Circle().strokeBorder(EpochPalette.peach.opacity(0.45), lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh location")
        }
        .padding(12)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(EpochPalette.peach.opacity(0.28))
            .frame(height: 1)
            .padding(.horizontal, 12)
    }

    private var locationTitle: String {
        if let locationSummary {
            return locationSummary
        }
        if let locationErrorMessage {
            return locationErrorMessage
        }
        return isRequestingLocation ? "Finding your location..." : "Location needed"
    }

    private var locationDetail: String {
        if locationSummary != nil {
            return "Saved with the capsule automatically."
        }
        if locationErrorMessage != nil {
            return "Try again after allowing location access."
        }
        return "We handle the coordinates for you."
    }
}

private struct DetailIconBadge: View {
    let systemImage: String

    var body: some View {
        ZStack {
            Circle()
                .fill(EpochPalette.peach.opacity(0.46))
                .frame(width: 46, height: 46)

            Image(systemName: systemImage)
                .font(.headline.weight(.bold))
                .foregroundStyle(EpochPalette.rose)
        }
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
                    eyebrow: "Sound",
                    title: "Your voice",
                    detail: "Record a memo or import a clip."
                )

                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color.clear)
                            .overlay {
                                EpochCoralMeshFill()
                                    .saturation(isRecording ? 1.1 : 0.88)
                                    .brightness(isRecording ? 0 : 0.03)
                                    .clipShape(Circle())
                            }
                            .frame(width: 92, height: 92)

                        Image(systemName: isRecording ? "mic.fill" : "mic")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(isRecording ? "Recording..." : "Voice memos")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        Text(
                            isRecording
                                ? "Recording in progress."
                                : "Record something now or import a clip from your library."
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
                        ForEach(recordedAudioURLs.indices, id: \.self) { index in
                            let url = recordedAudioURLs[index]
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

    private var processingStatusMessage: String? {
        if isProcessingPolaroids {
            return "Preparing photos..."
        }
        if isProcessingSticker {
            return "Preparing stickers..."
        }
        if isProcessingVideos {
            return "Importing videos..."
        }
        return nil
    }

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                EpochSectionHeader(
                    eyebrow: "Memories",
                    title: "Photos & keepsakes",
                    detail: "The visuals that define the moment."
                )

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        VisualAssetMultiPickerButton(
                            selection: $polaroidItems,
                            title: "Add polaroids",
                            systemImage: "photo.stack"
                        )

                        VisualAssetMultiPickerButton(
                            selection: $stickerItems,
                            title: "Add stickers",
                            systemImage: "sparkles"
                        )

                        VisualAssetMultiPickerButton(
                            selection: $videoItems,
                            title: "Add videos",
                            systemImage: "video.badge.plus",
                            matching: .videos
                        )
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            VisualAssetMultiPickerButton(
                                selection: $polaroidItems,
                                title: "Add polaroids",
                                systemImage: "photo.stack"
                            )

                            VisualAssetMultiPickerButton(
                                selection: $stickerItems,
                                title: "Add stickers",
                                systemImage: "sparkles"
                            )
                        }

                        VisualAssetMultiPickerButton(
                            selection: $videoItems,
                            title: "Add videos",
                            systemImage: "video.badge.plus",
                            matching: .videos
                        )
                    }
                }

                if let processingStatusMessage {
                    Text(processingStatusMessage)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(EpochPalette.cocoa)
                }

                if !polaroids.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(polaroids.indices, id: \.self) { index in
                                let polaroid = polaroids[index]
                                VStack(alignment: .leading, spacing: 12) {
                                    PolaroidFrame(
                                        image: polaroid.previewImage,
                                        caption: polaroid.caption
                                    )
                                    .frame(width: 220)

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
                                    .frame(width: 220)

                                    Button("Remove") {
                                        EpochHaptics.tap()
                                        onRemovePolaroid(index)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(EpochPalette.rose)
                                }
                                .frame(width: 220)
                            }
                        }
                        .padding(.vertical, 6)
                        .padding(.leading, 20)
                        .padding(.trailing, 4)
                    }
                    .scrollIndicators(.hidden)
                }

                if !videos.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Video memories")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 16) {
                                ForEach(videos.indices, id: \.self) { index in
                                    let video = videos[index]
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
                                    .frame(width: 244)
                                }
                            }
                            .padding(.vertical, 6)
                            .padding(.leading, 20)
                            .padding(.trailing, 4)
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                if !stickers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Sticker stash")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)

                        LazyVGrid(columns: stickerColumns, alignment: .leading, spacing: 14) {
                            ForEach(stickers.indices, id: \.self) { index in
                                let sticker = stickers[index]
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

            EpochShadeMeshFill()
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

/// A horizontal "table of contents" that lets the composer jump straight to a
/// section. Doubles as a lightweight progress map so the long sheet feels
/// navigable rather than like an endless scroll.
enum CreateCapsuleAnchor: String, CaseIterable, Identifiable {
    case cover
    case words
    case memories
    case sound
    case details

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cover: "Cover"
        case .words: "Words"
        case .memories: "Memories"
        case .sound: "Sound"
        case .details: "Details"
        }
    }

    var systemImage: String {
        switch self {
        case .cover: "rectangle.portrait.on.rectangle.portrait.angled"
        case .words: "text.alignleft"
        case .memories: "photo.stack"
        case .sound: "mic"
        case .details: "mappin.and.ellipse"
        }
    }
}

struct CreateCapsuleSectionRail: View {
    let onJump: (CreateCapsuleAnchor) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 9) {
                ForEach(CreateCapsuleAnchor.allCases) { anchor in
                    Button {
                        EpochHaptics.tap()
                        onJump(anchor)
                    } label: {
                        Label(anchor.title, systemImage: anchor.systemImage)
                            .font(.epochCaption)
                            .foregroundStyle(EpochPalette.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(.white.opacity(0.78), in: .capsule)
                            .overlay {
                                Capsule().strokeBorder(EpochPalette.peach.opacity(0.4), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }
}
