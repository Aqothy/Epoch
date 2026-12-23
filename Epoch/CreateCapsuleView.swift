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
        case recordingFailed
        case voiceImportFailed
        case saveFailed
        case draftSaveFailed

        var id: String { rawValue }

        var title: String {
            switch self {
            case .microphoneDenied: "Microphone Access Needed"
            case .recordingFailed: "Unable to Record"
            case .voiceImportFailed: "Unable to Import Recording"
            case .saveFailed: "Unable to Save Capsule"
            case .draftSaveFailed: "Unable to Save Draft"
            }
        }

        var message: String {
            switch self {
            case .microphoneDenied:
                "Enable microphone access in Settings to record a voice memo."
            case .recordingFailed:
                "The voice memo couldn't be started. Please try again."
            case .voiceImportFailed:
                "Choose a supported audio file and try again."
            case .saveFailed:
                "The capsule could not be saved."
            case .draftSaveFailed:
                "Your draft could not be saved."
            }
        }
    }

    private let editingCapsule: TimeCapsule?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var draft: CreateCapsuleDraft
    @State private var locationManager = CapsuleLocationManager()
    @State private var audioPlayback = AudioPlaybackController()

    @State private var audioRecorder: AVAudioRecorder?
    @State private var currentRecordingURL: URL?
    @State private var recordingStartDate: Date?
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

    init(capsule: TimeCapsule? = nil) {
        editingCapsule = capsule
        _draft = State(
            initialValue: capsule.map { CreateCapsuleDraft(capsule: $0) } ?? CreateCapsuleDraft())
        _originalAudioURLs = State(initialValue: Set(capsule?.resolvedAudioURLs ?? []))
        _originalVideoURLs = State(initialValue: Set(capsule?.resolvedVideoURLs ?? []))
    }

    private var isRecording: Bool {
        recordingStartDate != nil
    }

    private var isProcessingMedia: Bool {
        isProcessingPolaroids || isProcessingSticker || isProcessingVideos
    }

    private var mediaProcessingMessage: String {
        if isProcessingPolaroids {
            return "Preparing photos…"
        }
        if isProcessingSticker {
            return "Preparing stickers…"
        }
        if isProcessingVideos {
            return "Importing videos…"
        }
        return "Processing media…"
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

    private var isAlertPresented: Binding<Bool> {
        Binding(
            get: { presentedAlert != nil },
            set: { if !$0 { presentedAlert = nil } }
        )
    }

    private var alertTitle: String {
        presentedAlert?.title ?? ""
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    Group {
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
                                polaroids: $draft.polaroids,
                                focusedField: $focusedField,
                                coverImage: draft.visionBoard.coverPreviewImage,
                                hasVisionBoard: draft.visionBoard.hasContent,
                                stickers: draft.stickers,
                                videos: draft.videoMemories,
                                onEditCover: { isPresentingCoverEditor = true },
                                onRemoveCover: { draft.visionBoard = VisionBoardDraft() },
                                onPreviewVideo: { previewedVideo = $0 },
                                onRemovePolaroid: removePolaroid,
                                onRemoveSticker: removeSticker,
                                onRemoveVideo: removeVideo
                            )
                        case .voice:
                            ComposerVoiceStep(
                                recordingStartDate: recordingStartDate,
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
            .alert(
                alertTitle,
                isPresented: isAlertPresented,
                presenting: presentedAlert
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { alert in
                Text(alert.message)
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
                guard !newItems.isEmpty else { return }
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

    private func goToNextStep() {
        guard let next = step.next else { return }
        if step == .words, draft.trimmedTitle.isEmpty { return }
        move(to: next)
    }

    private func goToPreviousStep() {
        guard let previous = step.previous else { return }
        move(to: previous)
    }

    private func move(to newStep: ComposerStep) {
        focusedField = nil
        // Leaving the voice step keeps what was recorded so far.
        if isRecording {
            stopRecording()
        }
        EpochHaptics.tap()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            step = newStep
        }

        // Ask for location only once the user reaches the step that needs it.
        if newStep == .moment, !hasRequestedInitialLocation {
            hasRequestedInitialLocation = true
            if !draft.hasCapturedBurialLocation {
                refreshBurialLocation()
            }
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
            let sealedCapsule = editingCapsule ?? draft.capsule
            if editingCapsule == nil {
                modelContext.insert(sealedCapsule)
            } else {
                draft.apply(to: sealedCapsule, isDraft: false)
            }
            try modelContext.save()
            cleanupDeletedSavedMedia()
            hasPersistedProgress = true
            EpochHaptics.celebrate()
            withAnimation(.easeIn(duration: 0.35)) {
                sealCeremonyStart = Date()
            }
            let capsuleID = sealedCapsule.id
            let capsuleTitle = sealedCapsule.displayTitle
            let unlockDate = sealedCapsule.unlockDate
            Task {
                try? await Task.sleep(for: .milliseconds(3400))
                dismiss()
                await CapsuleReminderScheduler.schedule(
                    capsuleID: capsuleID, title: capsuleTitle, unlockDate: unlockDate)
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

    private func startRecording() async {
        guard await requestMicrophonePermission() else {
            presentedAlert = .microphoneDenied
            return
        }

        do {
            audioPlayback.stopPlayback()
            try await AudioSessionCoordinator.activate(for: .recording)

            let url = audioRecordingURL()
            audioRecorder = try await Self.makeStartedRecorder(at: url)
            currentRecordingURL = url
            recordingStartDate = .now
            EpochHaptics.emphasis()
        } catch {
            AudioSessionCoordinator.deactivate()
            presentedAlert = .recordingFailed
        }
    }

    /// Starting a recorder touches the audio session, so it happens off the
    /// main actor alongside activation.
    @concurrent
    private nonisolated static func makeStartedRecorder(at url: URL) async throws
        -> sending AVAudioRecorder
    {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        guard recorder.record() else { throw CocoaError(.fileWriteUnknown) }
        return recorder
    }

    private func stopRecording() {
        audioRecorder?.stop()
        audioRecorder = nil
        recordingStartDate = nil
        AudioSessionCoordinator.deactivate()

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
            recordingStartDate = nil
            AudioSessionCoordinator.deactivate()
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

    private func refreshVideos(from items: [PhotosPickerItem], token: UUID) async {
        isProcessingVideos = true
        defer {
            if videoSelectionToken == token {
                isProcessingVideos = false
                videoItems = []
            }
        }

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
                configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            )
        )
        .preferredColorScheme(.light)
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
    .preferredColorScheme(.light)
}
