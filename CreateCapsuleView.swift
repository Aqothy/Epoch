import AVFoundation
import EventKit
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

    var body: some View {
        NavigationStack {
            Form {
                Section("Basics") {
                    TextField("Title", text: $title)
                    DatePicker("Unlock Date", selection: $unlockDate, displayedComponents: [.date])
                }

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
            .navigationTitle("New Capsule")
            .toolbar {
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

        let capsule = TimeCapsule(
            title: cleanedTitle.isEmpty ? "Untitled Capsule" : cleanedTitle,
            unlockDate: unlockDate,
            textNotes: storedNotes,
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
