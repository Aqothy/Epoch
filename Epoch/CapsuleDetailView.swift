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

            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))

                guard shouldDismissAfterCancelledOpen, !isRevealed, !isPresentingARExperience else {
                    return
                }

                dismiss()
            }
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
