import PhotosUI
import SwiftUI
import UIKit

struct CreateCapsuleBasicsSection: View {
    @Binding var title: String
    @Binding var unlockDate: Date

    var body: some View {
        Section("Basics") {
            TextField("Title", text: $title)
            DatePicker("Unlock Date", selection: $unlockDate, displayedComponents: [.date])
        }
    }
}

struct CreateCapsuleNotesSection: View {
    @Binding var notes: [String]

    var body: some View {
        Section("Notes") {
            ForEach(Array(notes.enumerated()), id: \.offset) { index, _ in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Note \(index + 1)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    TextEditor(text: noteBinding(for: index))
                        .frame(minHeight: 100)

                    if notes.count > 1 {
                        Button("Remove Note") {
                            notes.remove(at: index)
                        }
                        .foregroundStyle(.red)
                    }
                }
                .padding(.vertical, 4)
            }

            Button("Add Note") {
                notes.append("")
            }
        }
    }

    private func noteBinding(for index: Int) -> Binding<String> {
        Binding(
            get: {
                guard notes.indices.contains(index) else { return "" }
                return notes[index]
            },
            set: { newValue in
                guard notes.indices.contains(index) else { return }
                notes[index] = newValue
            }
        )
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
    let polaroidData: [Data]
    let stickerData: [Data]

    var body: some View {
        Section("Visual Memories") {
            PhotosPicker(selection: $polaroidItems, maxSelectionCount: 6, matching: .images) {
                Label("Add Polaroid Photos", systemImage: "photo")
            }

            if isProcessingPolaroids {
                ProgressView("Processing Polaroids...")
            }

            PolaroidPreviewStrip(polaroidData: polaroidData)

            PhotosPicker(selection: $stickerItem, matching: .images) {
                Label("Extract Sticker", systemImage: "sparkles")
            }

            if isProcessingSticker {
                ProgressView("Extracting Sticker...")
            }

            StickerPreviewStrip(stickerData: stickerData)
        }
    }
}

private struct PolaroidPreviewStrip: View {
    let polaroidData: [Data]

    var body: some View {
        if !polaroidData.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(polaroidData.enumerated()), id: \.offset) { _, data in
                        if let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 120)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
            .frame(height: 160)
        }
    }
}

private struct StickerPreviewStrip: View {
    let stickerData: [Data]

    var body: some View {
        if !stickerData.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(stickerData.enumerated()), id: \.offset) { _, data in
                        if let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 90, height: 90)
                                .background(Color.black.opacity(0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
            .frame(height: 110)
        }
    }
}
