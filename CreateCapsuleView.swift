import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct CreateCapsuleView: View {
    private enum CreateCapsuleSheet: String, Identifiable {
        case eventPicker
        case visionBoard

        var id: String { rawValue }
    }

    private enum CreateCapsuleAlert: String, Identifiable {
        case microphoneDenied
        case voiceImportFailed
        case saveFailed

        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var draft = CreateCapsuleDraft()
    @StateObject private var locationManager = CapsuleLocationManager()

    @State private var audioRecorder: AVAudioRecorder?
    @State private var currentRecordingURL: URL?
    @State private var isRecording = false
    @State private var isImportingVoiceMemo = false
    @State private var presentedAlert: CreateCapsuleAlert?

    @State private var presentedSheet: CreateCapsuleSheet?
    @State private var polaroidItems: [PhotosPickerItem] = []
    @State private var stickerItem: PhotosPickerItem?
    @State private var isProcessingPolaroids = false
    @State private var isProcessingSticker = false
    @State private var polaroidSelectionToken = UUID()
    @State private var stickerSelectionToken = UUID()

    private var canSave: Bool {
        !draft.trimmedTitle.isEmpty
            && !isProcessingPolaroids
            && !isProcessingSticker
            && !isRecording
            && !locationManager.isRequestingLocation
            && (!draft.isLocationLocked || draft.hasCapturedBurialLocation)
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateCapsuleBasicsSection(
                    title: $draft.title,
                    unlockDate: $draft.unlockDate
                )
                CreateCapsuleNotesSection(notes: $draft.notes)
                CreateCapsuleEventSection(
                    selectedEventSummary: draft.selectedEventSummary,
                    onPickEvent: { presentedSheet = .eventPicker }
                )
                CreateCapsuleLocationSection(
                    isLocationLocked: $draft.isLocationLocked,
                    isRequestingLocation: locationManager.isRequestingLocation,
                    locationSummary: draft.burialLocationSummary,
                    errorMessage: locationManager.errorMessage,
                    onRefreshLocation: refreshBurialLocation
                )
                CreateCapsuleAudioSection(
                    isRecording: isRecording,
                    recordedAudioURLs: draft.recordedAudioURLs,
                    onImportAudio: { isImportingVoiceMemo = true },
                    onToggleRecording: toggleRecording
                )
                CreateCapsuleVisualSection(
                    polaroidItems: $polaroidItems,
                    stickerItem: $stickerItem,
                    isProcessingPolaroids: isProcessingPolaroids,
                    isProcessingSticker: isProcessingSticker,
                    polaroids: draft.polaroids,
                    stickers: draft.stickers
                )
                CreateCapsuleVisionBoardSection(
                    coverImage: draft.visionBoard.coverPreviewImage,
                    hasVisionBoard: draft.visionBoard.hasContent,
                    onEditVisionBoard: { presentedSheet = .visionBoard },
                    onRemoveVisionBoard: {
                        draft.visionBoard = VisionBoardDraft()
                    }
                )
            }
            .navigationTitle("New Capsule")
            .toolbar { toolbarContent }
            .scrollDismissesKeyboard(.interactively)
            .alert(item: $presentedAlert) { alert in
                switch alert {
                case .microphoneDenied:
                    Alert(
                        title: Text("Microphone Access Needed"),
                        message: Text(
                            "Enable microphone access in Settings to record a voice memo."),
                        dismissButton: .cancel(Text("OK"))
                    )
                case .voiceImportFailed:
                    Alert(
                        title: Text("Unable to Import Recording"),
                        message: Text("Choose a supported audio file and try again."),
                        dismissButton: .cancel(Text("OK"))
                    )
                case .saveFailed:
                    Alert(
                        title: Text("Unable to Save Capsule"),
                        message: Text("The capsule could not be saved."),
                        dismissButton: .cancel(Text("OK"))
                    )
                }
            }
            .sheet(item: $presentedSheet) { destination in
                switch destination {
                case .eventPicker:
                    EventPickerSheet(onSelect: applyEventSelection)
                case .visionBoard:
                    VisionBoardEditorView(initialBoard: draft.visionBoard) { updatedBoard in
                        draft.visionBoard = updatedBoard
                    }
                }
            }
            .fileImporter(
                isPresented: $isImportingVoiceMemo,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: false
            ) { result in
                handleVoiceMemoImport(result)
            }
            .onChange(of: polaroidItems) { _, newItems in
                let token = UUID()
                polaroidSelectionToken = token
                Task {
                    await refreshPolaroids(from: newItems, token: token)
                }
            }
            .onChange(of: stickerItem) { _, newItem in
                let token = UUID()
                stickerSelectionToken = token
                Task {
                    await refreshSticker(from: newItem, token: token)
                }
            }
            .onChange(of: draft.isLocationLocked) { _, isLocationLocked in
                if isLocationLocked {
                    refreshBurialLocation()
                } else {
                    locationManager.clearCapturedLocation()
                    draft.clearBurialLocation()
                }
            }
            .onChange(of: locationManager.capturedLocation) { _, capturedLocation in
                guard draft.isLocationLocked else { return }
                draft.applyBurialLocation(capturedLocation)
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
                .disabled(!canSave)
            }
        }
    }

    private func saveCapsule() {
        do {
            modelContext.insert(draft.capsule)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            presentedAlert = .saveFailed
        }
    }

    private func applyEventSelection(_ selection: CapsuleEventSelection) {
        draft.selectedEventTitle = selection.title
        draft.selectedEventSummary = selection.summary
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

    private func refreshBurialLocation() {
        locationManager.requestCurrentLocation()
    }

    private func startRecording() async {
        guard await requestMicrophonePermission() else {
            presentedAlert = .microphoneDenied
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
            presentedAlert = .microphoneDenied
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
            draft.recordedAudioURLs.append(currentRecordingURL)
            self.currentRecordingURL = nil
        }
    }

    private func audioRecordingURL() -> URL {
        persistentAudioURL(
            for: "voice-memo-\(Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)))",
            pathExtension: "m4a"
        )
    }

    private func handleVoiceMemoImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let selectedURL = urls.first else {
            if case .failure = result {
                presentedAlert = .voiceImportFailed
            }
            return
        }

        do {
            let importedURL = try persistImportedAudio(from: selectedURL)
            draft.recordedAudioURLs.append(importedURL)
        } catch {
            presentedAlert = .voiceImportFailed
        }
    }

    private func persistImportedAudio(from sourceURL: URL) throws -> URL {
        let accessedSecurityScope = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessedSecurityScope {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let destinationURL = persistentAudioURL(
            for: sourceURL.deletingPathExtension().lastPathComponent,
            pathExtension: sourceURL.pathExtension
        )
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    private func persistentAudioURL(for baseName: String, pathExtension: String) -> URL {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let sanitizedBaseName = baseName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        let fallbackName = sanitizedBaseName.isEmpty ? "voice-memo" : sanitizedBaseName
        return directory.appendingPathComponent("\(fallbackName)-\(UUID().uuidString)")
            .appendingPathExtension(pathExtension)
    }

    private func requestMicrophonePermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    @MainActor
    private func refreshPolaroids(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingPolaroids = true
        defer {
            if polaroidSelectionToken == token {
                isProcessingPolaroids = false
            }
        }

        guard !items.isEmpty else {
            draft.polaroids = []
            return
        }

        var processed: [ProcessedVisualAsset] = []
        for item in items {
            guard polaroidSelectionToken == token else { return }

            if let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .polaroid),
                let asset = ProcessedVisualAsset(data: loadedAsset.data)
            {
                processed.append(asset)
            }
        }

        guard polaroidSelectionToken == token else { return }
        draft.polaroids = processed
    }

    @MainActor
    private func refreshSticker(from item: PhotosPickerItem?, token: UUID) async {
        isProcessingSticker = true
        defer {
            if stickerSelectionToken == token {
                isProcessingSticker = false
            }
        }

        guard let item else {
            draft.stickers = []
            return
        }

        guard let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .sticker),
            let asset = ProcessedVisualAsset(data: loadedAsset.data),
            stickerSelectionToken == token
        else {
            if stickerSelectionToken == token {
                draft.stickers = []
            }
            return
        }

        draft.stickers = [asset]
    }
}
