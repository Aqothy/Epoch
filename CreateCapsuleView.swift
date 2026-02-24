import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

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
    @State private var locationManager = CapsuleLocationManager()
    @State private var audioPlayback = AudioPlaybackController()

    @State private var audioRecorder: AVAudioRecorder?
    @State private var currentRecordingURL: URL?
    @State private var isRecording = false
    @State private var isImportingVoiceMemo = false
    @State private var presentedAlert: CreateCapsuleAlert?
    @State private var presentedSheet: CreateCapsuleSheet?

    @State private var polaroidItems: [PhotosPickerItem] = []
    @State private var stickerItems: [PhotosPickerItem] = []
    @State private var videoItems: [PhotosPickerItem] = []
    @State private var isProcessingPolaroids = false
    @State private var isProcessingSticker = false
    @State private var isProcessingVideos = false
    @State private var polaroidSelectionToken = UUID()
    @State private var stickerSelectionToken = UUID()
    @State private var videoSelectionToken = UUID()
    @State private var hasRequestedInitialLocation = false
    @State private var isSealingCapsule = false
    @State private var hasSavedCapsule = false
    @State private var previewedVideo: DraftVideoMemory?
    @FocusState private var focusedField: CapsuleComposerField?

    private var isProcessingMedia: Bool {
        isProcessingPolaroids || isProcessingSticker || isProcessingVideos
    }

    private var mediaProcessingMessage: String {
        if isProcessingPolaroids {
            return "Developing polaroids..."
        }
        if isProcessingSticker {
            return "Cutting out stickers..."
        }
        if isProcessingVideos {
            return "Spooling video memories..."
        }
        return "Processing memories..."
    }

    private var canSave: Bool {
        !draft.trimmedTitle.isEmpty
            && !isProcessingPolaroids
            && !isProcessingSticker
            && !isProcessingVideos
            && !isRecording
            && !locationManager.isRequestingLocation
            && draft.hasCapturedBurialLocation
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                GeometryReader { proxy in
                    ScrollView {
                        composerLayout(for: proxy.size.width)
                    }
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            focusedField = nil
                        }
                    )
                }
            }
            .navigationTitle("New Capsule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    if !canSave {
                        Text(saveHint)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(EpochPalette.cocoa)
                    }

                    Button("Seal Capsule") {
                        beginSealingSequence()
                    }
                    .buttonStyle(EpochPrimaryButtonStyle())
                    .disabled(!canSave || isSealingCapsule)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 18)
                .background(
                    Color.white.opacity(0.94)
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(EpochPalette.peach.opacity(0.22))
                                .frame(height: 1)
                        }
                        .ignoresSafeArea(edges: .bottom)
                )
            }
            .overlay {
                ZStack {
                    if isProcessingMedia {
                        MediaProcessingOverlay(message: mediaProcessingMessage)
                            .transition(.opacity)
                    }

                    if isSealingCapsule {
                        CapsuleSealingOverlay()
                            .transition(.opacity)
                    }
                }
            }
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
            .sheet(item: $previewedVideo) { video in
                NavigationStack {
                    EpochVideoPlayer(url: video.url, durationLabel: video.durationLabel)
                        .padding(20)
                        .navigationTitle("Video Preview")
                        .navigationBarTitleDisplayMode(.inline)
                }
                .presentationDetents([.medium, .large])
            }
            .fileImporter(
                isPresented: $isImportingVoiceMemo,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: false
            ) { result in
                handleVoiceMemoImport(result)
            }
            .onAppear {
                guard !hasRequestedInitialLocation else { return }
                hasRequestedInitialLocation = true
                refreshBurialLocation()
            }
            .onChange(of: polaroidItems) { _, newItems in
                let token = UUID()
                polaroidSelectionToken = token
                Task {
                    await refreshPolaroids(from: newItems, token: token)
                }
            }
            .onChange(of: stickerItems) { _, newItems in
                let token = UUID()
                stickerSelectionToken = token
                Task {
                    await refreshStickers(from: newItems, token: token)
                }
            }
            .onChange(of: videoItems) { _, newItems in
                let token = UUID()
                videoSelectionToken = token
                Task {
                    await refreshVideos(from: newItems, token: token)
                }
            }
            .onChange(of: locationManager.capturedLocation) { _, capturedLocation in
                draft.applyBurialLocation(capturedLocation)
            }
            .onDisappear {
                audioPlayback.stopPlayback()
                cleanupUnsavedMedia()
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    @ViewBuilder
    private func composerLayout(for width: CGFloat) -> some View {
        let isWide = width >= 900

        Group {
            if isWide {
                HStack(alignment: .top, spacing: 20) {
                    LazyVStack(spacing: 20) {
                        heroSection
                        notesSection
                        visualsSection
                    }
                    .frame(maxWidth: 520)

                    LazyVStack(spacing: 20) {
                        eventSection
                        locationSection
                        audioSection
                        visionBoardSection
                    }
                    .frame(maxWidth: 420)
                }
            } else {
                LazyVStack(spacing: 20) {
                    heroSection
                    notesSection
                    eventSection
                    locationSection
                    audioSection
                    visualsSection
                    visionBoardSection
                }
            }
        }
        .frame(maxWidth: isWide ? 980 : 760)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 120)
        .frame(maxWidth: .infinity)
    }

    private var heroSection: some View {
        CreateCapsuleHeroCard(
            title: $draft.title,
            description: $draft.capsuleDescription,
            unlockDate: $draft.unlockDate,
            focusedField: $focusedField,
            locationSummary: draft.burialLocationSummary,
            isRequestingLocation: locationManager.isRequestingLocation
        )
    }

    private var notesSection: some View {
        CreateCapsuleNotesSection(notes: $draft.notes, focusedField: $focusedField)
    }

    private var eventSection: some View {
        CreateCapsuleEventSection(
            selectedEventSummary: draft.selectedEventSummary,
            onPickEvent: { presentedSheet = .eventPicker }
        )
    }

    private var locationSection: some View {
        CreateCapsuleLocationSection(
            isRequestingLocation: locationManager.isRequestingLocation,
            locationSummary: draft.burialLocationSummary,
            errorMessage: locationManager.errorMessage,
            onRefreshLocation: refreshBurialLocation
        )
    }

    private var audioSection: some View {
        CreateCapsuleAudioSection(
            isRecording: isRecording,
            recordedAudioURLs: draft.recordedAudioURLs,
            activeAudioURL: audioPlayback.activeURL,
            isAudioPlaying: audioPlayback.isPlaying,
            onImportAudio: { isImportingVoiceMemo = true },
            onToggleRecording: toggleRecording,
            onTogglePlayback: { url in
                audioPlayback.togglePlayback(for: url)
            },
            onDeleteAudio: deleteAudio
        )
    }

    private var visualsSection: some View {
        CreateCapsuleVisualSection(
            polaroidItems: $polaroidItems,
            stickerItems: $stickerItems,
            videoItems: $videoItems,
            focusedField: $focusedField,
            isProcessingPolaroids: isProcessingPolaroids,
            isProcessingSticker: isProcessingSticker,
            isProcessingVideos: isProcessingVideos,
            polaroids: draft.polaroids,
            stickers: draft.stickers,
            videos: draft.videoMemories,
            onPreviewVideo: { previewedVideo = $0 },
            onUpdatePolaroidCaption: updatePolaroidCaption,
            onRemovePolaroid: removePolaroid,
            onRemoveSticker: removeSticker,
            onRemoveVideo: removeVideo
        )
    }

    private var visionBoardSection: some View {
        CreateCapsuleVisionBoardSection(
            coverImage: draft.visionBoard.coverPreviewImage,
            hasVisionBoard: draft.visionBoard.hasContent,
            onEditVisionBoard: { presentedSheet = .visionBoard },
            onRemoveVisionBoard: {
                EpochHaptics.tap()
                draft.visionBoard = VisionBoardDraft()
            }
        )
    }

    private var saveHint: String {
        if draft.trimmedTitle.isEmpty {
            return "Give the capsule a title first."
        }
        if locationManager.isRequestingLocation {
            return "Capturing the burial location..."
        }
        if !draft.hasCapturedBurialLocation {
            return locationManager.errorMessage
                ?? "Location permission is required to bury the capsule."
        }
        if isRecording {
            return "Stop recording before sealing."
        }
        if isProcessingVideos {
            return "Finish importing the video memories first."
        }
        return "Finish the memories above, then seal the box."
    }

    private func beginSealingSequence() {
        guard canSave, !isSealingCapsule else { return }

        EpochHaptics.emphasis()
        withAnimation(.easeInOut(duration: 0.25)) {
            isSealingCapsule = true
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1150))
            saveCapsule()
        }
    }

    private func saveCapsule() {
        do {
            modelContext.insert(draft.capsule)
            try modelContext.save()
            hasSavedCapsule = true
            EpochHaptics.celebrate()
            dismiss()
        } catch {
            modelContext.rollback()
            isSealingCapsule = false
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
        } else {
            Task {
                await startRecording()
            }
        }
    }

    private func refreshBurialLocation() {
        locationManager.requestCurrentLocation()
    }

    private func updatePolaroidCaption(id: UUID, caption: String) {
        guard let index = draft.polaroids.firstIndex(where: { $0.id == id }) else { return }
        draft.polaroids[index].caption = caption
    }

    private func removePolaroid(at index: Int) {
        guard draft.polaroids.indices.contains(index), polaroidItems.indices.contains(index) else {
            return
        }
        draft.polaroids.remove(at: index)
        polaroidItems.remove(at: index)
    }

    private func removeSticker(at index: Int) {
        guard draft.stickers.indices.contains(index), stickerItems.indices.contains(index) else {
            return
        }
        draft.stickers.remove(at: index)
        stickerItems.remove(at: index)
    }

    private func removeVideo(at index: Int) {
        guard draft.videoMemories.indices.contains(index) else { return }

        let video = draft.videoMemories.remove(at: index)
        if videoItems.indices.contains(index) {
            videoItems.remove(at: index)
        }
        deleteVideoFile(at: video.url)
    }

    private func deleteAudio(_ url: URL) {
        if audioPlayback.activeURL == url {
            audioPlayback.stopPlayback()
        }

        draft.recordedAudioURLs.removeAll { $0 == url }
        deleteAudioFile(at: url)
    }

    @MainActor
    private func startRecording() async {
        guard await requestMicrophonePermission() else {
            presentedAlert = .microphoneDenied
            return
        }

        do {
            audioPlayback.stopPlayback()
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
            EpochHaptics.emphasis()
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
            // Ignore teardown failures after recording has already stopped.
        }

        if let currentRecordingURL {
            draft.recordedAudioURLs.append(currentRecordingURL)
            self.currentRecordingURL = nil
            EpochHaptics.tap()
        }
    }

    private func audioRecordingURL() -> URL {
        persistentAudioURL(
            for:
                "voice-memo-\(Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)))",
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
            EpochHaptics.tap()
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
        let directory =
            FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let sanitizedBaseName =
            baseName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        let fallbackName = sanitizedBaseName.isEmpty ? "voice-memo" : sanitizedBaseName
        return directory.appendingPathComponent("\(fallbackName)-\(UUID().uuidString)")
            .appendingPathExtension(pathExtension)
    }

    private func deleteAudioFile(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private func persistImportedVideo(from sourceURL: URL) throws -> URL {
        let destinationURL = persistentVideoURL(
            for: sourceURL.deletingPathExtension().lastPathComponent,
            pathExtension: sourceURL.pathExtension
        )
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    private func persistentVideoURL(for baseName: String, pathExtension: String) -> URL {
        let directory =
            FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let sanitizedBaseName =
            baseName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        let fallbackName = sanitizedBaseName.isEmpty ? "video-memory" : sanitizedBaseName
        let safeExtension = pathExtension.isEmpty ? "mov" : pathExtension
        return directory.appendingPathComponent("\(fallbackName)-\(UUID().uuidString)")
            .appendingPathExtension(safeExtension)
    }

    private func deleteVideoFile(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private func cleanupUnsavedMedia() {
        guard !hasSavedCapsule else { return }

        if let audioRecorder {
            audioRecorder.stop()
            self.audioRecorder = nil
            isRecording = false
            try? AVAudioSession.sharedInstance().setActive(false)
        }

        if let currentRecordingURL {
            deleteAudioFile(at: currentRecordingURL)
            self.currentRecordingURL = nil
        }

        for url in draft.recordedAudioURLs {
            deleteAudioFile(at: url)
        }

        for video in draft.videoMemories {
            deleteVideoFile(at: video.url)
        }

        draft.recordedAudioURLs = []
        draft.videoMemories = []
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

        let existingCaptions = Dictionary(
            uniqueKeysWithValues: draft.polaroids.map { ($0.data, $0.caption) })
        var processed: [ProcessedVisualAsset] = []
        for item in items {
            guard polaroidSelectionToken == token else { return }

            if let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .polaroid),
                let asset = ProcessedVisualAsset(
                    data: loadedAsset.data,
                    caption: existingCaptions[loadedAsset.data] ?? ""
                )
            {
                processed.append(asset)
            }
        }

        guard polaroidSelectionToken == token else { return }
        draft.polaroids = processed
    }

    @MainActor
    private func refreshStickers(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingSticker = true
        defer {
            if stickerSelectionToken == token {
                isProcessingSticker = false
            }
        }

        guard !items.isEmpty else {
            draft.stickers = []
            return
        }

        var processed: [ProcessedVisualAsset] = []
        for item in items {
            guard stickerSelectionToken == token else { return }

            if let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .sticker),
                let asset = ProcessedVisualAsset(data: loadedAsset.data),
                stickerSelectionToken == token
            {
                processed.append(asset)
            }
        }

        guard stickerSelectionToken == token else { return }
        draft.stickers = processed
    }

    @MainActor
    private func refreshVideos(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingVideos = true
        defer {
            if videoSelectionToken == token {
                isProcessingVideos = false
            }
        }

        guard !items.isEmpty else {
            for video in draft.videoMemories {
                deleteVideoFile(at: video.url)
            }
            draft.videoMemories = []
            return
        }

        let existingVideosByIdentifier = draft.videoMemories.reduce(
            into: [
                String:
                    DraftVideoMemory
            ]()
        ) { partialResult, video in
            guard let pickerIdentifier = video.pickerIdentifier else { return }
            partialResult[pickerIdentifier] = video
        }

        let previousURLs = Set(draft.videoMemories.map(\.url))
        var retainedURLs: Set<URL> = []
        var processed: [DraftVideoMemory] = []
        let cleanupAbandonedImports = {
            for url in retainedURLs.subtracting(previousURLs) {
                deleteVideoFile(at: url)
            }
        }

        for item in items {
            guard videoSelectionToken == token else {
                cleanupAbandonedImports()
                return
            }

            if let pickerIdentifier = item.itemIdentifier,
                let existingVideo = existingVideosByIdentifier[pickerIdentifier]
            {
                processed.append(existingVideo)
                retainedURLs.insert(existingVideo.url)
                continue
            }

            guard let pickedVideo = try? await item.loadTransferable(type: PickedVideoFile.self)
            else {
                continue
            }

            do {
                let persistedURL = try persistImportedVideo(from: pickedVideo.url)
                deleteVideoFile(at: pickedVideo.url)
                guard videoSelectionToken == token else {
                    deleteVideoFile(at: persistedURL)
                    cleanupAbandonedImports()
                    return
                }

                let video = await DraftVideoMemory.load(
                    pickerIdentifier: item.itemIdentifier,
                    url: persistedURL
                )
                guard videoSelectionToken == token else {
                    deleteVideoFile(at: persistedURL)
                    cleanupAbandonedImports()
                    return
                }

                processed.append(video)
                retainedURLs.insert(persistedURL)
            } catch {
                deleteVideoFile(at: pickedVideo.url)
                continue
            }
        }

        guard videoSelectionToken == token else {
            cleanupAbandonedImports()
            return
        }

        for url in previousURLs.subtracting(retainedURLs) {
            deleteVideoFile(at: url)
        }
        draft.videoMemories = processed
    }
}

private struct MediaProcessingOverlay: View {
    let message: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ProgressView()
                    .controlSize(.large)
                    .tint(EpochPalette.rose)

                Text("Processing your memories")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text(message)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 30)
            .background(Color.white.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .shadow(color: EpochPalette.coral.opacity(0.18), radius: 24, y: 16)
            .padding(28)
        }
    }
}

private struct CapsuleSealingOverlay: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [EpochPalette.peach, EpochPalette.coral],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 230, height: 170)
                        .overlay(alignment: .top) {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(EpochPalette.cream)
                                .frame(width: 230, height: 54)
                                .rotation3DEffect(
                                    .degrees(animate ? 0 : -104), axis: (x: 1, y: 0, z: 0),
                                    anchor: .top
                                )
                                .offset(y: -6)
                        }
                        .shadow(color: EpochPalette.coral.opacity(0.24), radius: 30, y: 18)

                    FloatingConfettiView()
                }

                Text("Sealing your time capsule...")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text("One last little snap, then it belongs to the future.")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .padding(28)
            .background(Color.white.opacity(0.82))
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .padding(28)
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.74)) {
                animate = true
            }
        }
    }
}
