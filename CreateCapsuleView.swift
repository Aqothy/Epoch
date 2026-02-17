import AVFoundation
import EventKit
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct CreateCapsuleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title = ""
    @State private var unlockDate =
        Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var notes: [String] = [""]

    @State private var selectedEventTitle: String?
    @State private var selectedEventSummary: String?
    @State private var isShowingEventPicker = false

    @State private var audioRecorder: AVAudioRecorder?
    @State private var currentRecordingURL: URL?
    @State private var recordedAudioURLs: [URL] = []
    @State private var isRecording = false
    @State private var showMicrophoneDenied = false

    @State private var polaroidItems: [PhotosPickerItem] = []
    @State private var polaroidData: [Data] = []
    @State private var stickerItem: PhotosPickerItem?
    @State private var stickerData: [Data] = []
    @State private var isProcessingPolaroids = false
    @State private var isProcessingSticker = false

    var body: some View {
        NavigationStack {
            Form {
                CreateCapsuleBasicsSection(title: $title, unlockDate: $unlockDate)
                CreateCapsuleNotesSection(notes: $notes)
                CreateCapsuleEventSection(
                    selectedEventSummary: selectedEventSummary,
                    onPickEvent: { isShowingEventPicker = true }
                )
                CreateCapsuleAudioSection(
                    isRecording: isRecording,
                    recordedAudioURLs: recordedAudioURLs,
                    onToggleRecording: toggleRecording
                )
                CreateCapsuleVisualSection(
                    polaroidItems: $polaroidItems,
                    stickerItem: $stickerItem,
                    isProcessingPolaroids: isProcessingPolaroids,
                    isProcessingSticker: isProcessingSticker,
                    polaroidData: polaroidData,
                    stickerData: stickerData
                )
            }
            .navigationTitle("New Capsule")
            .toolbar { toolbarContent }
            .alert("Microphone Access Needed", isPresented: $showMicrophoneDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Enable microphone access in Settings to record ambient audio.")
            }
            .sheet(isPresented: $isShowingEventPicker) {
                EventPickerSheet { event in
                    applyEvent(event)
                    isShowingEventPicker = false
                }
            }
            .onChange(of: polaroidItems) { _, newItems in
                Task {
                    await loadPolaroids(from: newItems)
                }
            }
            .onChange(of: stickerItem) { _, newItem in
                if let newItem {
                    Task {
                        await extractSticker(from: newItem)
                    }
                }
            }
        }
    }

    private var toolbarContent: some ToolbarContent {
        Group {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    saveCapsule()
                }
            }
        }
    }

    private func saveCapsule() {
        let capsule = TimeCapsule(
            title: title,
            unlockDate: unlockDate,
            textNotes: notes,
            eventTitle: selectedEventTitle,
            eventSummary: selectedEventSummary,
            polaroidData: polaroidData,
            stickerData: stickerData,
            audioPaths: recordedAudioURLs
        )

        do {
            modelContext.insert(capsule)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
        }
    }

    private func applyEvent(_ event: EKEvent) {
        let dateText = event.startDate.formatted(date: .abbreviated, time: .shortened)
        let summary = "Event: \(event.title ?? "Unknown") — \(dateText)"
        selectedEventTitle = event.title
        selectedEventSummary = summary

        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = event.title
        }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
            return
        }

        Task {
            await startRecording()
        }
    }

    private func startRecording() async {
        guard await requestMicrophonePermission() else {
            showMicrophoneDenied = true
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = audioRecordingURL()
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ]

            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.record()
            audioRecorder = recorder
            currentRecordingURL = url
            isRecording = true
        } catch {
            showMicrophoneDenied = true
        }
    }

    private func stopRecording() {
        audioRecorder?.stop()
        audioRecorder = nil
        isRecording = false

        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
            // Ignore teardown failures; the recording has already ended.
        }

        if let currentRecordingURL {
            recordedAudioURLs.append(currentRecordingURL)
            self.currentRecordingURL = nil
        }
    }

    private func audioRecordingURL() -> URL {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let filename = "ambient-\(UUID().uuidString).m4a"
        return (directory ?? FileManager.default.temporaryDirectory).appendingPathComponent(
            filename)
    }

    private func requestMicrophonePermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    @MainActor
    private func loadPolaroids(from items: [PhotosPickerItem]) async {
        isProcessingPolaroids = true
        defer { isProcessingPolaroids = false }

        var processed: [Data] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data),
                let polaroid = PolaroidEngine.makePolaroidData(from: image)
            {
                processed.append(polaroid)
            }
        }

        polaroidData.append(contentsOf: processed)
    }

    @MainActor
    private func extractSticker(from item: PhotosPickerItem) async {
        isProcessingSticker = true
        defer { isProcessingSticker = false }

        guard let data = try? await item.loadTransferable(type: Data.self),
            let image = UIImage(data: data),
            let cgImage = image.cgImage
        else {
            return
        }

        if let sticker = await StickerEngine.makeStickerData(from: cgImage) {
            stickerData.append(sticker)
        }
    }
}
