import PhotosUI
import SwiftUI
import UIKit

struct CreateCapsuleBasicsSection: View {
    @Binding var title: String
    @Binding var unlockDate: Date

    private var unlockDateBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.autoupdatingCurrent.startOfDay(for: unlockDate)
            },
            set: { newValue in
                unlockDate = Calendar.autoupdatingCurrent.startOfDay(for: newValue)
            }
        )
    }

    var body: some View {
        Section("Basics") {
            TextField("Title", text: $title)
            DatePicker("Unlock Date", selection: unlockDateBinding, displayedComponents: [.date])
        }
    }
}

struct CreateCapsuleNotesSection: View {
    @Binding var notes: [CapsuleNoteDraft]

    var body: some View {
        Section("Notes") {
            ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Note \(index + 1)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    TextEditor(text: noteBinding(for: note.id))
                        .frame(minHeight: 100)

                    if notes.count > 1 {
                        Button("Remove Note") {
                            removeNote(id: note.id)
                        }
                        .foregroundStyle(.red)
                    }
                }
                .padding(.vertical, 4)
            }

            Button("Add Note") {
                notes.append(CapsuleNoteDraft())
            }
        }
    }

    private func noteBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: {
                notes.first(where: { $0.id == id })?.text ?? ""
            },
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
}

struct CreateCapsuleEventSection: View {
    let selectedEventSummary: String?
    let onPickEvent: () -> Void

    var body: some View {
        Section("Event") {
            Button("Pick Event") {
                onPickEvent()
            }

            if let selectedEventSummary {
                Text(selectedEventSummary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct CreateCapsuleLocationSection: View {
    @Binding var isLocationLocked: Bool

    let isRequestingLocation: Bool
    let locationSummary: String?
    let errorMessage: String?
    let onRefreshLocation: () -> Void

    var body: some View {
        Section("Digital Burying") {
            Toggle("Digitally Bury Here", isOn: $isLocationLocked)

            if isLocationLocked {
                if isRequestingLocation {
                    ProgressView("Capturing current location...")
                } else if let locationSummary {
                    Label(locationSummary, systemImage: "location.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                } else {
                    Text("Attach your current coordinates so this capsule feels buried in place.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Button("Update Bury Spot") {
                    onRefreshLocation()
                }
            }
        }
    }
}

struct CreateCapsuleAudioSection: View {
    let isRecording: Bool
    let recordedAudioURLs: [URL]
    let onImportAudio: () -> Void
    let onToggleRecording: () -> Void

    var body: some View {
        Section("Voice Recording") {
            Text("Add a voice memo for the future. Playback stays manual when the capsule opens.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button("Import Existing Recording") {
                onImportAudio()
            }

            Button(isRecording ? "Stop Recording" : "Record Voice Memo") {
                onToggleRecording()
            }
            .foregroundStyle((isRecording ? .red : .primary))

            ForEach(Array(recordedAudioURLs.enumerated()), id: \.element) { index, url in
                VStack(alignment: .leading, spacing: 2) {
                    Text("Voice Memo \(index + 1)")
                        .font(.subheadline.weight(.medium))
                    Text(url.deletingPathExtension().lastPathComponent)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct CreateCapsuleVisualSection: View {
    @Binding var polaroidItems: [PhotosPickerItem]
    @Binding var stickerItem: PhotosPickerItem?

    let isProcessingPolaroids: Bool
    let isProcessingSticker: Bool
    let polaroids: [ProcessedVisualAsset]
    let stickers: [ProcessedVisualAsset]

    var body: some View {
        Section("Visual Memories") {
            PhotosPicker(selection: $polaroidItems, maxSelectionCount: 6, matching: .images) {
                VisualPickerLabel(title: "Add Polaroid Photos", systemImage: "photo")
            }

            if isProcessingPolaroids {
                ProgressView("Processing Polaroids...")
            }

            PolaroidPreviewStrip(polaroids: polaroids)

            PhotosPicker(selection: $stickerItem, matching: .images) {
                VisualPickerLabel(title: "Extract Sticker", systemImage: "sparkles")
            }

            if isProcessingSticker {
                ProgressView("Extracting Sticker...")
            }

            StickerPreviewStrip(stickers: stickers)
        }
    }
}

struct CreateCapsuleVisionBoardSection: View {
    let coverImage: UIImage?
    let hasVisionBoard: Bool
    let onEditVisionBoard: () -> Void
    let onRemoveVisionBoard: () -> Void

    var body: some View {
        Section("Capsule Cover") {
            Text("Build a vision board cover from an empty canvas or a base photo, then layer stickers, images, text, and finger drawing on top.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button(coverImage == nil ? "Create Vision Board" : "Edit Vision Board") {
                onEditVisionBoard()
            }

            if let coverImage {
                Image(uiImage: coverImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                Button("Remove Cover", role: .destructive) {
                    onRemoveVisionBoard()
                }
            } else if hasVisionBoard {
                Label("Vision board is ready to keep editing", systemImage: "photo.stack")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PolaroidPreviewStrip: View {
    let polaroids: [ProcessedVisualAsset]

    var body: some View {
        if !polaroids.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(polaroids) { polaroid in
                        Image(uiImage: polaroid.previewImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 120)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .frame(height: 160)
        }
    }
}

private struct StickerPreviewStrip: View {
    let stickers: [ProcessedVisualAsset]

    var body: some View {
        if !stickers.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(stickers) { sticker in
                        Image(uiImage: sticker.previewImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 90, height: 90)
                            .background(Color.black.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .frame(height: 110)
        }
    }
}
