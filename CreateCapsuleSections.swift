import PhotosUI
import SwiftUI
import UIKit

struct CreateCapsuleBasicsSection: View {
    @Binding var title: String
    @Binding var unlockDate: Date
    var focusedField: FocusState<CreateCapsuleView.InputField?>.Binding

    var body: some View {
        Section("Basics") {
            TextField("Title", text: $title)
                .focused(focusedField, equals: .title)
            DatePicker("Unlock Date", selection: $unlockDate, displayedComponents: [.date])
        }
    }
}

struct CreateCapsuleNotesSection: View {
    @Binding var notes: [CapsuleNoteDraft]
    var focusedField: FocusState<CreateCapsuleView.InputField?>.Binding

    var body: some View {
        Section("Notes") {
            ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Note \(index + 1)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    TextEditor(text: noteBinding(for: note.id))
                        .frame(minHeight: 100)
                        .focused(focusedField, equals: .note(note.id))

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

struct CreateCapsuleAudioSection: View {
    let isRecording: Bool
    let recordedAudioURLs: [URL]
    let onToggleRecording: () -> Void

    var body: some View {
        Section("Ambient Audio") {
            Button(isRecording ? "Stop Recording" : "Record Ambient Audio") {
                onToggleRecording()
            }
            .foregroundStyle((isRecording ? .red : .primary))

            ForEach(recordedAudioURLs, id: \.self) { url in
                Text(url.lastPathComponent)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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
                Label("Add Polaroid Photos", systemImage: "photo")
            }

            if isProcessingPolaroids {
                ProgressView("Processing Polaroids...")
            }

            PolaroidPreviewStrip(polaroids: polaroids)

            PhotosPicker(selection: $stickerItem, matching: .images) {
                Label("Extract Sticker", systemImage: "sparkles")
            }

            if isProcessingSticker {
                ProgressView("Extracting Sticker...")
            }

            StickerPreviewStrip(stickers: stickers)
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
