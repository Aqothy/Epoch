import ARKit
import SwiftData
import SwiftUI

enum CapsuleDetailLaunchAction: Hashable {
    case none
    case openImmediately
    case forceOpenImmediately
}

struct CapsuleDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let capsule: TimeCapsule
    let launchAction: CapsuleDetailLaunchAction

    @State private var audioPlayback = AudioPlaybackController()
    @State private var isRevealed: Bool
    @State private var isPresentingARExperience = false
    @State private var bypassesUnlockRequirement = false
    @State private var shouldDismissAfterCancelledOpen = false
    @State private var isPublishingShare = false
    @State private var publishTask: Task<Void, Never>?
    @State private var shareUploadProgress: Double = 0
    @State private var isPresentingShareSheet = false
    /// Set when publishing succeeds so the share sheet presents only after
    /// the progress cover has finished dismissing.
    @State private var presentsShareSheetAfterPublishing = false
    @State private var isShowingShareError = false
    @State private var shareErrorMessage = ""
    @State private var isConfirmingShare = false
    @State private var capsulePendingDeletion: TimeCapsule?
    /// The capsule is deleted only after this screen is gone, because
    /// rendering a deleted SwiftData model crashes.
    @State private var deletesOnDisappear = false

    init(capsule: TimeCapsule, launchAction: CapsuleDetailLaunchAction = .none) {
        self.capsule = capsule
        self.launchAction = launchAction
        _isRevealed = State(initialValue: capsule.isOpened)
    }

    private var isDateUnlocked: Bool {
        capsule.unlockDate <= Date()
    }

    private var isARSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    private var replayInARAction: (() -> Void)? {
        guard isARSupported else { return nil }
        return beginReplayExperience
    }

    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()

            if isRevealed {
                ScrollView {
                    CapsuleRevealContent(
                        capsule: capsule,
                        audioPlayback: audioPlayback,
                        onReplayInAR: replayInARAction
                    )
                }
            } else {
                ProgressView("Opening…")
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)
                    .tint(EpochPalette.rose)
            }
        }
        .navigationTitle(capsule.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Share capsule", systemImage: "square.and.arrow.up", action: shareCapsule)
                    .foregroundStyle(EpochPalette.rose)
                    .disabled(isPublishingShare || !isRevealed)
                    .confirmationDialog(
                        "Create a share link?",
                        isPresented: $isConfirmingShare,
                        titleVisibility: .visible
                    ) {
                        Button(capsule.hasBurialLocation ? "Share without location" : "Create link") {
                            publishShare(includesLocation: false)
                        }
                        if capsule.hasBurialLocation {
                            Button("Share with location") {
                                publishShare(includesLocation: true)
                            }
                        }
                    } message: {
                        Text("A copy of everything in this capsule is uploaded to iCloud. Anyone with the link can open it until you stop sharing.")
                    }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button("Delete capsule", systemImage: "trash", role: .destructive) {
                    capsulePendingDeletion = capsule
                }
                .foregroundStyle(EpochPalette.rose)
                .disabled(isPublishingShare || !isRevealed)
            }
        }
        .fullScreenCover(isPresented: $isPublishingShare) {
            if presentsShareSheetAfterPublishing {
                presentsShareSheetAfterPublishing = false
                isPresentingShareSheet = true
            }
        } content: {
            CapsuleShareProgressView(progress: shareUploadProgress, onCancel: cancelPublishing)
        }
        .sheet(isPresented: $isPresentingShareSheet) {
            if let recordName = capsule.sharedRecordName {
                CapsuleShareSheet(
                    capsule: capsule,
                    shareURL: CapsuleShareService.shareURL(recordName: recordName),
                    onStopSharing: stopSharing
                )
            }
        }
        .capsuleDeletion(capsule: $capsulePendingDeletion) { _ in
            deletesOnDisappear = true
            dismiss()
        }
        .alert("Couldn't share capsule", isPresented: $isShowingShareError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareErrorMessage)
        }
        .fullScreenCover(isPresented: $isPresentingARExperience) {
            CapsuleARExperienceView(
                capsule: capsule,
                isUnlocked: bypassesUnlockRequirement || isDateUnlocked,
                onCapsuleTapped: handleCapsuleTapFromAR
            )
        }
        .onDisappear {
            audioPlayback.stopPlayback()
            if deletesOnDisappear {
                deletesOnDisappear = false
                try? CapsuleDeletion.delete(capsule, from: modelContext)
            }
        }
        .onAppear {
            switch launchAction {
            case .none:
                if !isRevealed {
                    dismiss()
                }
            case .openImmediately:
                beginPrimaryOpenExperience()
            case .forceOpenImmediately:
                beginPrimaryOpenExperience(force: true)
            }
        }
        .onChange(of: isPresentingARExperience) { oldValue, newValue in
            guard oldValue, !newValue, shouldDismissAfterCancelledOpen else { return }

            Task {
                try? await Task.sleep(for: .milliseconds(300))

                guard shouldDismissAfterCancelledOpen, !isRevealed, !isPresentingARExperience else {
                    return
                }

                dismiss()
            }
        }
    }

    private func shareCapsule() {
        if capsule.sharedRecordName != nil {
            isPresentingShareSheet = true
        } else {
            isConfirmingShare = true
        }
    }

    private func publishShare(includesLocation: Bool) {
        shareUploadProgress = 0
        isPublishingShare = true
        publishTask = Task {
            do {
                let recordName = try await CapsuleShareService.publish(
                    capsule, includesLocation: includesLocation
                ) { progress in
                    shareUploadProgress = progress
                }
                capsule.sharedRecordName = recordName
                do {
                    try modelContext.save()
                } catch {
                    capsule.sharedRecordName = nil
                    try? await CapsuleShareService.revoke(recordName: recordName)
                    throw error
                }
                presentsShareSheetAfterPublishing = true
            } catch {
                if !CapsuleShareService.isCancellation(error) {
                    presentShareError(error)
                }
            }
            publishTask = nil
            isPublishingShare = false
        }
    }

    private func cancelPublishing() {
        publishTask?.cancel()
    }

    private func stopSharing() async -> Bool {
        guard let recordName = capsule.sharedRecordName else { return true }
        do {
            try await CapsuleShareService.revoke(recordName: recordName)
            capsule.sharedRecordName = nil
            do {
                try modelContext.save()
                return true
            } catch {
                capsule.sharedRecordName = recordName
                throw error
            }
        } catch {
            presentShareError(error)
            return false
        }
    }

    private func presentShareError(_ error: any Error) {
        shareErrorMessage = CapsuleShareService.userMessage(for: error)
        isShowingShareError = true
    }

    private func beginPrimaryOpenExperience(force: Bool = false) {
        guard !isRevealed, force || isDateUnlocked else { return }

        bypassesUnlockRequirement = force
        shouldDismissAfterCancelledOpen = launchAction != .none

        if isARSupported {
            isPresentingARExperience = true
        } else {
            revealCapsule()
        }
    }

    private func beginReplayExperience() {
        audioPlayback.stopPlayback()
        bypassesUnlockRequirement = true
        shouldDismissAfterCancelledOpen = false
        isPresentingARExperience = true
        EpochHaptics.tap()
    }

    /// Called when the AR burst finishes. The cover stays up — the user keeps
    /// exploring in AR — while the capsule is marked opened and the detail
    /// screen underneath reveals itself for when they close the cover.
    private func handleCapsuleTapFromAR() {
        guard bypassesUnlockRequirement || isDateUnlocked else { return }

        if !isRevealed {
            revealCapsule()
        }
    }

    private func revealCapsule() {
        capsule.isOpened = true
        try? modelContext.save()
        CapsuleReminderScheduler.cancel(capsuleID: capsule.id)
        shouldDismissAfterCancelledOpen = false
        bypassesUnlockRequirement = false
        withAnimation(.spring(response: 0.68, dampingFraction: 0.84)) {
            isRevealed = true
        }
        EpochHaptics.celebrate()
    }

}
