import AVFoundation
import EventKit
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct CreateCapsuleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title: String = ""
    @State private var unlockDate: Date =
        Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var notes: [String] = [""]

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
    @State private var showStickerUnavailable = false

    var body: some View {
        NavigationStack {
            Form {
                basicsSection
                notesSection
                eventPickerSection
                ambientAudioSection
                visualMemoriesSection
            }
            .navigationTitle("New Capsule")
            .toolbar { toolbarContent }
            .alert("Microphone Access Needed", isPresented: $showMicrophoneDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Enable microphone access in Settings to record ambient audio.")
            }
            .alert("Sticker Extraction Unavailable", isPresented: $showStickerUnavailable) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Sticker extraction requires iOS 17 or newer.")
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
                guard let newItem else { return }
                Task {
                    await extractSticker(from: newItem)
                }
            }
        }
    }

    private var basicsSection: some View {
        Section("Basics") {
            TextField("Title", text: $title)
            DatePicker("Unlock Date", selection: $unlockDate, displayedComponents: [.date])
        }
    }

    private var notesSection: some View {
        Section("Notes") {
            ForEach(notes.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Note \(index + 1)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextEditor(text: binding(for: index))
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

    private var eventPickerSection: some View {
        Section("Event Picker") {
            Button("Pick Event") {
                isShowingEventPicker = true
            }

            if let selectedEventSummary {
                Text(selectedEventSummary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var ambientAudioSection: some View {
        Section("Ambient Audio") {
            Button(isRecording ? "Stop Recording" : "Record Ambient Audio") {
                if isRecording {
                    stopRecording()
                } else {
                    Task {
                        await startRecording()
                    }
                }
            }
            .foregroundStyle(isRecording ? .red : .primary)

            if !recordedAudioURLs.isEmpty {
                ForEach(recordedAudioURLs, id: \.self) { url in
                    Text(url.lastPathComponent)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var visualMemoriesSection: some View {
        Section("Visual Memories") {
            PhotosPicker(
                selection: $polaroidItems,
                maxSelectionCount: 6,
                matching: .images
            ) {
                Label("Add Polaroid Photos", systemImage: "photo")
            }

            if isProcessingPolaroids {
                ProgressView("Processing Polaroids...")
            }

            polaroidPreview

            PhotosPicker(
                selection: $stickerItem,
                matching: .images
            ) {
                Label("Extract Sticker", systemImage: "sparkles")
            }

            if isProcessingSticker {
                ProgressView("Extracting Sticker...")
            }

            stickerPreview
        }
    }

    private var polaroidPreview: some View {
        Group {
            if !polaroidData.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(polaroidData.indices, id: \.self) { index in
                            if let image = UIImage(data: polaroidData[index]) {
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

    private var stickerPreview: some View {
        Group {
            if !stickerData.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(stickerData.indices, id: \.self) { index in
                            if let image = UIImage(data: stickerData[index]) {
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
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func binding(for index: Int) -> Binding<String> {
        Binding(
            get: { notes[index] },
            set: { notes[index] = $0 }
        )
    }

    private func saveCapsule() {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedNotes =
            notes
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let storedNotes = cleanedNotes.isEmpty ? nil : cleanedNotes
        let audioPaths = recordedAudioURLs.isEmpty ? nil : recordedAudioURLs
        let storedPolaroids = polaroidData.isEmpty ? nil : polaroidData
        let storedStickers = stickerData.isEmpty ? nil : stickerData

        let capsule = TimeCapsule(
            title: cleanedTitle.isEmpty ? "Untitled Capsule" : cleanedTitle,
            unlockDate: unlockDate,
            textNotes: storedNotes,
            polaroidData: storedPolaroids,
            stickerData: storedStickers,
            audioPaths: audioPaths
        )

        modelContext.insert(capsule)
        dismiss()
    }

    private func applyEvent(_ event: EKEvent) {
        let dateText = event.startDate.formatted(date: .abbreviated, time: .shortened)
        let summary = "Event: \(event.title ?? "Unknown") — \(dateText)"
        selectedEventSummary = summary

        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = event.title
        }

        if notes.isEmpty {
            notes = [summary]
        } else if notes.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            notes[0] = summary
        } else {
            notes.append(summary)
        }
    }

    private func startRecording() async {
        let granted = await requestMicrophonePermission()
        guard granted else {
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

        if let url = currentRecordingURL {
            recordedAudioURLs.append(url)
            currentRecordingURL = nil
        }
    }

    private func audioRecordingURL() -> URL {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let filename = "ambient-\(UUID().uuidString).m4a"
        return (directory ?? FileManager.default.temporaryDirectory).appendingPathComponent(
            filename)
    }

    private func requestMicrophonePermission() async -> Bool {
        return await AVAudioApplication.requestRecordPermission()
    }

    @MainActor
    private func loadPolaroids(from items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isProcessingPolaroids = true
        defer { isProcessingPolaroids = false }

        var processed: [Data] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data),
                let polaroid = PolaroidEngine.makePolaroidData(from: image)
            else {
                continue
            }
            processed.append(polaroid)
        }

        if !processed.isEmpty {
            polaroidData.append(contentsOf: processed)
        }
    }

    @MainActor
    private func extractSticker(from item: PhotosPickerItem) async {
        isProcessingSticker = true
        defer { isProcessingSticker = false }

        guard #available(iOS 17.0, *) else {
            showStickerUnavailable = true
            return
        }

        guard let data = try? await item.loadTransferable(type: Data.self),
            let image = UIImage(data: data),
            let cgImage = image.cgImage
        else {
            return
        }

        let sticker = await StickerEngine.makeStickerData(from: cgImage)
        if let sticker {
            stickerData.append(sticker)
        }
    }
}

struct EventPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSelect: (EKEvent) -> Void

    @State private var events: [EKEvent] = []
    @State private var statusMessage: String?
    @State private var isLoading = true

    private let eventStore = EKEventStore()

    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    ProgressView("Loading events...")
                } else if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(events, id: \.eventIdentifier) { event in
                        Button {
                            onSelect(event)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.title)
                                    .font(.headline)
                                Text(
                                    event.startDate.formatted(date: .abbreviated, time: .shortened)
                                )
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Pick an Event")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadEvents()
            }
        }
    }

    @MainActor
    private func loadEvents() async {
        isLoading = true
        statusMessage = nil

        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            guard granted else {
                statusMessage = "Calendar access was denied."
                isLoading = false
                return
            }

            let start = Date()
            let end = Calendar.current.date(byAdding: .day, value: 30, to: start) ?? start
            let predicate = eventStore.predicateForEvents(
                withStart: start, end: end, calendars: nil)
            let fetched = eventStore.events(matching: predicate)

            events = fetched.sorted { $0.startDate < $1.startDate }
            if events.isEmpty {
                statusMessage = "No upcoming events found."
            }
        } catch {
            statusMessage = "Unable to load events."
        }

        isLoading = false
    }
}
