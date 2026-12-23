import ARKit
import SwiftUI

/// Displays a capsule fetched from a share link — used as the App Clip's main
/// screen and by the full app when opening someone else's link. The capsule is
/// in-memory only, so unlike `CapsuleDetailView` nothing is persisted; sealed
/// capsules stay sealed until their unlock date, matching the owner's rules.
struct SharedCapsuleExperienceView: View {
    let capsule: TimeCapsule

    @State private var audioPlayback = AudioPlaybackController()
    @State private var isRevealed = false
    @State private var isPresentingARExperience = false
    @State private var currentDate = Date()

    private var isDateUnlocked: Bool {
        capsule.unlockDate <= currentDate
    }

    private var isARSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    private var replayInARAction: (() -> Void)? {
        guard isARSupported else { return nil }
        return beginARExperience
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
                SharedCapsuleLandingView(
                    capsule: capsule,
                    isDateUnlocked: isDateUnlocked,
                    isARSupported: isARSupported,
                    onOpen: primaryAction
                )
            }
        }
        .navigationTitle(capsule.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis.circle") {
                    Link(destination: EpochLinks.reportCapsule) {
                        Label("Report this capsule", systemImage: "flag")
                    }
                    Link(destination: EpochLinks.privacyPolicy) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isPresentingARExperience) {
            CapsuleARExperienceView(
                capsule: capsule,
                isUnlocked: isDateUnlocked,
                onCapsuleTapped: handleCapsuleTapFromAR
            )
        }
        .task(id: capsule.unlockDate) {
            currentDate = Date()
            let remainingTime = capsule.unlockDate.timeIntervalSince(currentDate)
            guard remainingTime > 0 else { return }
            try? await Task.sleep(for: .seconds(remainingTime))
            guard !Task.isCancelled else { return }
            currentDate = Date()
        }
        .onDisappear {
            audioPlayback.stopPlayback()
        }
    }

    private func primaryAction() {
        if isARSupported {
            beginARExperience()
        } else {
            reveal()
        }
    }

    private func beginARExperience() {
        audioPlayback.stopPlayback()
        isPresentingARExperience = true
        EpochHaptics.tap()
    }

    private func handleCapsuleTapFromAR() {
        guard isDateUnlocked else { return }
        reveal()
    }

    private func reveal() {
        guard !isRevealed else { return }
        withAnimation(.spring(response: 0.68, dampingFraction: 0.84)) {
            isRevealed = true
        }
        EpochHaptics.celebrate()
    }
}
