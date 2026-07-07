import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CreateCapsuleView: View {
    private enum CreateCapsuleSheet: String, Identifiable {
        case eventPicker
        case locationPicker

        var id: String { rawValue }
    }

    private enum CreateCapsuleAlert: String, Identifiable {
        case microphoneDenied
        case voiceImportFailed
        case saveFailed
        case draftSaveFailed

        var id: String { rawValue }
    }

    private let editingCapsule: TimeCapsule?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var draft: CreateCapsuleDraft
    @State private var locationManager = CapsuleLocationManager()
    @State private var audioPlayback = AudioPlaybackController()

    @State private var audioRecorder: AVAudioRecorder?
    @State private var currentRecordingURL: URL?
    @State private var isRecording = false
    @State private var isImportingVoiceMemo = false
    @State private var presentedAlert: CreateCapsuleAlert?
    @State private var presentedSheet: CreateCapsuleSheet?
    @State private var isPresentingCoverEditor = false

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
    @State private var shouldApplyNextCurrentLocation = false
    @State private var isSealingCapsule = false
    @State private var isSavingDraft = false
    @State private var hasPersistedProgress = false
    @State private var hasLoadedStoredVideos = false
    @State private var isShowingCancelConfirmation = false
    @State private var previewedVideo: DraftVideoMemory?
    @State private var step: ComposerStep = .words
    @State private var sealCeremonyStart: Date?
    @State private var originalAudioURLs: Set<URL>
    @State private var originalVideoURLs: Set<URL>
    @State private var mediaURLsPendingDeletion: Set<URL> = []
    @FocusState private var focusedField: CapsuleComposerField?

    @MainActor
    init(capsule: TimeCapsule? = nil) {
        editingCapsule = capsule
        _draft = State(
            initialValue: capsule.map(CreateCapsuleDraft.init(capsule:)) ?? CreateCapsuleDraft())
        _originalAudioURLs = State(initialValue: Set(capsule?.resolvedAudioURLs ?? []))
        _originalVideoURLs = State(initialValue: Set(capsule?.resolvedVideoURLs ?? []))
    }

    private var isProcessingMedia: Bool {
        isProcessingPolaroids || isProcessingSticker || isProcessingVideos
    }

    private var mediaProcessingMessage: String {
        if isProcessingPolaroids {
            return "Preparing photos..."
        }
        if isProcessingSticker {
            return "Preparing stickers..."
        }
        if isProcessingVideos {
            return "Importing videos..."
        }
        return "Processing media..."
    }

    private var canSealCapsule: Bool {
        !draft.trimmedTitle.isEmpty
            && !isProcessingMedia
            && !isRecording
            && !isSavingDraft
            && (!locationManager.isRequestingLocation
                || (draft.isCustomLocation && !shouldApplyNextCurrentLocation))
            && draft.hasCapturedBurialLocation
    }

    private var canSaveDraft: Bool {
        draft.hasUserContent
            && !isProcessingMedia
            && !isRecording
            && !isSavingDraft
            && !isSealingCapsule
    }

    private var shouldConfirmDismissal: Bool {
        draft.hasUserContent && !hasPersistedProgress
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    stepContent
                        .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .simultaneousGesture(
                    TapGesture().onEnded {
                        focusedField = nil
                    },
                    including: step == .moment ? .subviews : .all
                )
                .id(step)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        handleCancel()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button(isSavingDraft ? "Saving…" : "Save Draft") {
                        saveDraft()
                    }
                    .disabled(!canSaveDraft)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ComposerFooter(
                    step: step,
                    canContinue: step != .words || !draft.trimmedTitle.isEmpty,
                    canSealCapsule: canSealCapsule,
                    isSealingCapsule: isSealingCapsule,
                    onBack: goToPreviousStep,
                    onNext: goToNextStep,
                    onSeal: saveCapsule
                )
            }
            .overlay {
                ZStack {
                    if isProcessingMedia {
                        MediaProcessingOverlay(message: mediaProcessingMessage)
                            .transition(.opacity)
                    }
                }
            }
            .overlay {
                if let sealCeremonyStart {
                    SealCeremonyView(draft: draft, startDate: sealCeremonyStart)
                        .transition(.opacity)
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
                case .draftSaveFailed:
                    Alert(
                        title: Text("Unable to Save Draft"),
                        message: Text("Your draft could not be saved."),
                        dismissButton: .cancel(Text("OK"))
                    )
                }
            }
            .confirmationDialog(
                "Save this draft before closing?",
                isPresented: $isShowingCancelConfirmation,
                titleVisibility: .visible
            ) {
                Button("Save Draft") {
                    saveDraft()
                }
                .disabled(!canSaveDraft)

                Button("Discard Changes", role: .destructive) {
                    dismiss()
                }

                Button("Keep Editing", role: .cancel) {}
            } message: {
                Text("Your incomplete capsule can stay in Drafts until you are ready to seal it.")
            }
            .sheet(item: $presentedSheet) { destination in
                switch destination {
                case .eventPicker:
                    EventPickerSheet(onSelect: applyEventSelection)
                case .locationPicker:
                    CapsuleLocationPickerSheet(initialCoordinate: draft.coordinate) { location in
                        shouldApplyNextCurrentLocation = false
                        draft.applyCustomBurialLocation(location)
                    }
                }
            }
            .fullScreenCover(isPresented: $isPresentingCoverEditor) {
                VisionBoardEditorView(initialBoard: draft.visionBoard) { updatedBoard in
                    draft.visionBoard = updatedBoard
                }
            }
            .sheet(item: $previewedVideo) { video in
                NavigationStack {
                    ZStack {
                        EpochMeshBackground()
                            .ignoresSafeArea()

                        ScrollView {
                            EpochVideoPlayer(url: video.url)
                                .frame(maxWidth: 640)
                                .frame(maxWidth: .infinity)
                                .padding(20)
                        }
                        .scrollIndicators(.hidden)
                    }
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") {
                                previewedVideo = nil
                            }
                        }
                    }
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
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
                if !draft.hasCapturedBurialLocation {
                    refreshBurialLocation()
                }
            }
            .task {
                await loadStoredDraftVideosIfNeeded()
            }
            .onChange(of: polaroidItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                let token = UUID()
                polaroidSelectionToken = token
                Task {
                    await refreshPolaroids(from: newItems, token: token)
                }
            }
            .onChange(of: stickerItems) { _, newItems in
                guard !newItems.isEmpty else { return }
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
                guard let capturedLocation else { return }
                guard !draft.isCustomLocation || shouldApplyNextCurrentLocation else { return }
                shouldApplyNextCurrentLocation = false
                draft.applyBurialLocation(capturedLocation)
            }
            .onChange(of: locationManager.errorMessage) { _, errorMessage in
                if errorMessage != nil {
                    shouldApplyNextCurrentLocation = false
                }
            }
            .onChange(of: locationManager.isRequestingLocation) { _, isRequestingLocation in
                guard !isRequestingLocation, shouldApplyNextCurrentLocation else { return }

                if let capturedLocation = locationManager.capturedLocation,
                    locationManager.errorMessage == nil
                {
                    shouldApplyNextCurrentLocation = false
                    draft.applyBurialLocation(capturedLocation)
                }
            }
            .onDisappear {
                audioPlayback.stopPlayback()
                if !isPresentingCoverEditor {
                    cleanupUnsavedMedia()
                }
            }
            .interactiveDismissDisabled(shouldConfirmDismissal)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .words:
            ComposerWordsStep(
                title: $draft.title,
                description: $draft.capsuleDescription,
                notes: $draft.notes,
                focusedField: $focusedField
            )
        case .memories:
            ComposerMemoriesStep(
                polaroidItems: $polaroidItems,
                stickerItems: $stickerItems,
                videoItems: $videoItems,
                focusedField: $focusedField,
                coverImage: draft.visionBoard.coverPreviewImage,
                hasVisionBoard: draft.visionBoard.hasContent,
                polaroids: draft.polaroids,
                stickers: draft.stickers,
                videos: draft.videoMemories,
                onEditCover: { isPresentingCoverEditor = true },
                onRemoveCover: {
                    EpochHaptics.tap()
                    draft.visionBoard = VisionBoardDraft()
                },
                onPreviewVideo: { previewedVideo = $0 },
                onUpdatePolaroidCaption: updatePolaroidCaption,
                onRemovePolaroid: removePolaroid,
                onRemoveSticker: removeSticker,
                onRemoveVideo: removeVideo
            )
        case .voice:
            ComposerVoiceStep(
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
        case .moment:
            ComposerMomentStep(
                unlockDate: $draft.unlockDate,
                selectedEventSummary: draft.selectedEventSummary,
                isRequestingLocation: locationManager.isRequestingLocation,
                isCustomLocation: draft.isCustomLocation,
                locationSummary: draft.burialLocationSummary,
                locationErrorMessage: locationManager.errorMessage,
                onPickEvent: { presentedSheet = .eventPicker },
                onChooseLocation: { presentedSheet = .locationPicker },
                onRefreshLocation: refreshBurialLocation
            )
        case .seal:
            ComposerSealStep(
                draft: draft,
                sealHint: canSealCapsule ? nil : sealHint
            )
        }
    }

    private func goToNextStep() {
        guard let next = step.next else { return }
        if step == .words, draft.trimmedTitle.isEmpty { return }
        focusedField = nil
        EpochHaptics.tap()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            step = next
        }
    }

    private func goToPreviousStep() {
        guard let previous = step.previous else { return }
        focusedField = nil
        EpochHaptics.tap()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            step = previous
        }
    }

    private var sealHint: String {
        if draft.trimmedTitle.isEmpty {
            return "Give the capsule a title first."
        }
        if locationManager.isRequestingLocation,
            !draft.isCustomLocation || shouldApplyNextCurrentLocation
        {
            return "Saving this spot…"
        }
        if !draft.hasCapturedBurialLocation {
            return locationManager.errorMessage
                ?? "Location access is required to place this capsule here."
        }
        if isRecording {
            return "Stop recording before sealing."
        }
        if isProcessingVideos {
            return "Finish importing the video memories first."
        }
        return "Finish the memories above, then seal the capsule."
    }

    private func handleCancel() {
        guard shouldConfirmDismissal else {
            dismiss()
            return
        }

        isShowingCancelConfirmation = true
    }

    private func saveCapsule() {
        guard canSealCapsule, !isSealingCapsule else { return }

        do {
            isSealingCapsule = true
            if let editingCapsule {
                draft.apply(to: editingCapsule, isDraft: false)
            } else {
                modelContext.insert(draft.capsule)
            }
            try modelContext.save()
            cleanupDeletedSavedMedia()
            hasPersistedProgress = true
            EpochHaptics.celebrate()
            withAnimation(.easeIn(duration: 0.35)) {
                sealCeremonyStart = Date()
            }
            Task {
                try? await Task.sleep(for: .milliseconds(3400))
                await MainActor.run {
                    dismiss()
                }
            }
        } catch {
            modelContext.rollback()
            isSealingCapsule = false
            presentedAlert = .saveFailed
        }
    }

    private func saveDraft() {
        guard canSaveDraft else { return }

        do {
            isSavingDraft = true
            if let editingCapsule {
                draft.apply(to: editingCapsule, isDraft: true)
            } else {
                modelContext.insert(draft.makeCapsule(isDraft: true))
            }
            try modelContext.save()
            cleanupDeletedSavedMedia()
            hasPersistedProgress = true
            EpochHaptics.tap()
            dismiss()
        } catch {
            modelContext.rollback()
            isSavingDraft = false
            presentedAlert = .draftSaveFailed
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
        shouldApplyNextCurrentLocation = true
        locationManager.requestCurrentLocation()
    }

    private func updatePolaroidCaption(id: UUID, caption: String) {
        guard let index = draft.polaroids.firstIndex(where: { $0.id == id }) else { return }
        draft.polaroids[index].caption = caption
    }

    private func removePolaroid(id: UUID) {
        guard let index = draft.polaroids.firstIndex(where: { $0.id == id }) else { return }
        draft.polaroids.remove(at: index)
    }

    private func removeSticker(id: UUID) {
        guard let index = draft.stickers.firstIndex(where: { $0.id == id }) else { return }
        draft.stickers.remove(at: index)
    }

    private func removeVideo(id: UUID) {
        guard let index = draft.videoMemories.firstIndex(where: { $0.id == id }) else { return }

        let video = draft.videoMemories.remove(at: index)
        if videoItems.indices.contains(index) {
            videoItems.remove(at: index)
        }
        markMediaForDeletion(video.url, originalURLs: originalVideoURLs)
    }

    private func deleteAudio(_ url: URL) {
        if audioPlayback.activeURL == url {
            audioPlayback.stopPlayback()
        }

        draft.recordedAudioURLs.removeAll { $0 == url }
        markMediaForDeletion(url, originalURLs: originalAudioURLs)
    }

    private func markMediaForDeletion(_ url: URL, originalURLs: Set<URL>) {
        if originalURLs.contains(url) {
            mediaURLsPendingDeletion.insert(url)
        } else {
            CapsuleMediaStorage.deleteFile(at: url)
        }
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
        CapsuleMediaStorage.persistentURL(
            for:
                "voice-memo-\(Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)))",
            pathExtension: "m4a",
            kind: .audio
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
            let importedURL = try CapsuleMediaStorage.persistImportedFile(
                from: selectedURL, kind: .audio, accessSecurityScope: true
            )
            draft.recordedAudioURLs.append(importedURL)
            EpochHaptics.tap()
        } catch {
            presentedAlert = .voiceImportFailed
        }
    }

    private func cleanupUnsavedMedia() {
        guard !hasPersistedProgress else { return }

        if let audioRecorder {
            audioRecorder.stop()
            self.audioRecorder = nil
            isRecording = false
            try? AVAudioSession.sharedInstance().setActive(false)
        }

        if let currentRecordingURL {
            CapsuleMediaStorage.deleteFile(at: currentRecordingURL)
            self.currentRecordingURL = nil
        }

        for url in draft.recordedAudioURLs {
            guard !originalAudioURLs.contains(url) else { continue }
            CapsuleMediaStorage.deleteFile(at: url)
        }

        for video in draft.videoMemories {
            guard !originalVideoURLs.contains(video.url) else { continue }
            CapsuleMediaStorage.deleteFile(at: video.url)
        }

        draft.recordedAudioURLs = []
        draft.videoMemories = []
    }

    private func cleanupDeletedSavedMedia() {
        for url in mediaURLsPendingDeletion {
            CapsuleMediaStorage.deleteFile(at: url)
        }
        mediaURLsPendingDeletion = []
        originalAudioURLs = Set(draft.recordedAudioURLs)
        originalVideoURLs = Set(draft.videoMemories.map(\.url))
    }

    private func requestMicrophonePermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    @MainActor
    private func loadStoredDraftVideosIfNeeded() async {
        guard !hasLoadedStoredVideos, let editingCapsule else { return }
        hasLoadedStoredVideos = true

        let storedVideoURLs = editingCapsule.resolvedVideoURLs
        guard !storedVideoURLs.isEmpty else { return }

        isProcessingVideos = true
        defer {
            isProcessingVideos = false
        }

        var storedVideos: [DraftVideoMemory] = []
        for url in storedVideoURLs {
            storedVideos.append(await DraftVideoMemory.load(pickerIdentifier: nil, url: url))
        }
        draft.videoMemories = storedVideos
    }

    @MainActor
    private func refreshPolaroids(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingPolaroids = true
        defer {
            if polaroidSelectionToken == token {
                isProcessingPolaroids = false
                polaroidItems = []
            }
        }

        let existingCaptions = Dictionary(
            uniqueKeysWithValues: draft.polaroids.map { ($0.data, $0.caption) })
        var processed: [ProcessedVisualAsset] = []
        var seenData = Set(draft.polaroids.map(\.data))
        for item in items {
            guard polaroidSelectionToken == token else { return }

            if let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .polaroid),
                !seenData.contains(loadedAsset.data),
                let asset = ProcessedVisualAsset(
                    data: loadedAsset.data,
                    caption: existingCaptions[loadedAsset.data] ?? ""
                )
            {
                processed.append(asset)
                seenData.insert(loadedAsset.data)
            }
        }

        guard polaroidSelectionToken == token else { return }
        draft.polaroids.append(contentsOf: processed)
    }

    @MainActor
    private func refreshStickers(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingSticker = true
        defer {
            if stickerSelectionToken == token {
                isProcessingSticker = false
                stickerItems = []
            }
        }

        var processed: [ProcessedVisualAsset] = []
        var seenData = Set(draft.stickers.map(\.data))
        for item in items {
            guard stickerSelectionToken == token else { return }

            if let loadedAsset = await VisualAssetLoader.loadAsset(from: item, style: .sticker),
                !seenData.contains(loadedAsset.data),
                let asset = ProcessedVisualAsset(data: loadedAsset.data),
                stickerSelectionToken == token
            {
                processed.append(asset)
                seenData.insert(loadedAsset.data)
            }
        }

        guard stickerSelectionToken == token else { return }
        draft.stickers.append(contentsOf: processed)
    }

    @MainActor
    private func refreshVideos(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingVideos = true
        defer {
            if videoSelectionToken == token {
                isProcessingVideos = false
                videoItems = []
            }
        }

        guard !items.isEmpty else { return }

        var seenPickerIdentifiers = Set(draft.videoMemories.compactMap(\.pickerIdentifier))
        var processed: [DraftVideoMemory] = []
        let cleanupAbandonedImports = {
            for video in processed {
                CapsuleMediaStorage.deleteFile(at: video.url)
            }
        }

        for item in items {
            guard videoSelectionToken == token else {
                cleanupAbandonedImports()
                return
            }

            if let pickerIdentifier = item.itemIdentifier,
                seenPickerIdentifiers.contains(pickerIdentifier)
            {
                continue
            }

            guard let pickedVideo = try? await item.loadTransferable(type: PickedVideoFile.self)
            else {
                continue
            }

            do {
                let persistedURL = try CapsuleMediaStorage.persistImportedFile(
                    from: pickedVideo.url, kind: .video
                )
                CapsuleMediaStorage.deleteFile(at: pickedVideo.url)
                guard videoSelectionToken == token else {
                    CapsuleMediaStorage.deleteFile(at: persistedURL)
                    cleanupAbandonedImports()
                    return
                }

                let video = await DraftVideoMemory.load(
                    pickerIdentifier: item.itemIdentifier,
                    url: persistedURL
                )
                guard videoSelectionToken == token else {
                    CapsuleMediaStorage.deleteFile(at: persistedURL)
                    cleanupAbandonedImports()
                    return
                }

                processed.append(video)
                if let pickerIdentifier = item.itemIdentifier {
                    seenPickerIdentifiers.insert(pickerIdentifier)
                }
            } catch {
                CapsuleMediaStorage.deleteFile(at: pickedVideo.url)
                continue
            }
        }

        guard videoSelectionToken == token else {
            cleanupAbandonedImports()
            return
        }

        draft.videoMemories.append(contentsOf: processed)
    }
}


#Preview("Composer") {
    CreateCapsuleView()
        .modelContainer(
            try! ModelContainer(
                for: TimeCapsule.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        )
        .preferredColorScheme(.dark)
}

#Preview("Seal ceremony") {
    SealCeremonyView(
        draft: {
            var draft = CreateCapsuleDraft()
            draft.title = "Summer of 2025"
            draft.capsuleDescription = "A jar of golden afternoons."
            draft.unlockDate = Calendar.autoupdatingCurrent.date(
                byAdding: .year, value: 1, to: .now)!
            return draft
        }(),
        startDate: Date().addingTimeInterval(-1.1)
    )
    .preferredColorScheme(.dark)
}
