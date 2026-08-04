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
    @State private var shareUploadProgress: Double = 0
    @State private var isPresentingShareSheet = false
    @State private var shareErrorMessage: String?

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

    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()

            if isRevealed {
                ScrollView {
                    CapsuleRevealContent(
                        capsule: capsule,
                        audioPlayback: audioPlayback,
                        onReplayInAR: beginReplayExperience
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
                    .disabled(isPublishingShare)
            }
        }
        .fullScreenCover(isPresented: $isPublishingShare) {
            CapsuleShareProgressView(progress: shareUploadProgress)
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
        .alert(
            "Couldn't share capsule",
            isPresented: Binding(
                get: { shareErrorMessage != nil },
                set: { if !$0 { shareErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareErrorMessage ?? "")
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
            return
        }

        shareUploadProgress = 0
        isPublishingShare = true
        Task {
            do {
                let recordName = try await CapsuleShareService.publish(capsule) { progress in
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
                isPublishingShare = false
                // Let the progress cover finish dismissing before the sheet
                // presents, or SwiftUI drops the second presentation.
                try? await Task.sleep(for: .milliseconds(450))
                isPresentingShareSheet = true
            } catch {
                isPublishingShare = false
                shareErrorMessage = error.localizedDescription
            }
        }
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
            shareErrorMessage = error.localizedDescription
            return false
        }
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
        shouldDismissAfterCancelledOpen = false
        bypassesUnlockRequirement = false
        withAnimation(.spring(response: 0.68, dampingFraction: 0.84)) {
            isRevealed = true
        }
        EpochHaptics.celebrate()
    }

}
