import SwiftUI

/// Pages mode: the full-screen 2D layer shown over the (still running) AR
/// session, presenting the same reveal content — hero card plus memory
/// browser — as the capsule detail screen, so the two read identically.
struct CapsulePagesOverlay: View {
    let capsule: TimeCapsule
    let onBackToAR: () -> Void
    let onClose: () -> Void

    @State private var audioPlayback = AudioPlaybackController()

    var body: some View {
        ZStack {
            // The mesh uses translucent colors that normally sit over the
            // system background; back it with solid white here so the AR
            // camera can't bleed through.
            Color.white
                .ignoresSafeArea()

            EpochMeshBackground()
                .ignoresSafeArea()

            ScrollView {
                // No replay action: the top bar's "Explore in AR" already
                // returns to the live session.
                CapsuleRevealContent(capsule: capsule, audioPlayback: audioPlayback)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            CapsulePagesTopBar(
                title: capsule.displayTitle,
                onBackToAR: onBackToAR,
                onClose: onClose
            )
        }
        .onDisappear {
            audioPlayback.stopPlayback()
        }
    }
}

/// Top chrome for pages mode: capsule title, a button back to AR
/// exploration, and the close button that exits the whole experience.
private struct CapsulePagesTopBar: View {
    let title: String
    let onBackToAR: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(EpochPalette.ink)
                .lineLimit(2)

            Spacer(minLength: 12)

            Button("Explore in AR", systemImage: "arkit", action: onBackToAR)
                .buttonStyle(EpochSecondaryButtonStyle())

            Button("Close", action: onClose)
                .buttonStyle(EpochSecondaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.thinMaterial)
    }
}

#Preview("Pages overlay") {
    CapsulePagesOverlay(
        capsule: TimeCapsule(
            title: "Summer of 2025",
            unlockDate: .now,
            isOpened: true,
            capsuleDescription: "A jar of golden afternoons.",
            textNotes: [
                "Remember the smell of pine trees on the ridge trail.",
                "Short note to future us.",
            ],
            eventTitle: "Lake weekend",
            eventSummary: "Three days off the grid with the whole crew."
        ),
        onBackToAR: {},
        onClose: {}
    )
}

#Preview("Empty capsule") {
    CapsulePagesOverlay(
        capsule: TimeCapsule(title: "Empty", unlockDate: .now, isOpened: true),
        onBackToAR: {},
        onClose: {}
    )
}
