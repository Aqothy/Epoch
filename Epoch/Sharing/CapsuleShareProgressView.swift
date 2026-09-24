import SwiftUI

/// Full-screen progress shown while a capsule uploads to its share link.
struct CapsuleShareProgressView: View {
    let progress: Double
    let onCancel: () -> Void

    private var stageDescription: String {
        progress < 0.2 ? "Wrapping up your memories…" : "Sending your capsule skyward…"
    }

    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image("Capsule")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120)

                Text(stageDescription)
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)
                    .contentTransition(.opacity)
                    .animation(.default, value: stageDescription)

                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(EpochPalette.rose)
                    .frame(maxWidth: 220)
                    .animation(.linear, value: progress)

                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.epochCaption)
                    .monospacedDigit()
                    .foregroundStyle(EpochPalette.cocoa)

                Text("Keep Epoch open while the link is prepared.")
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa.opacity(0.7))
            }
            .padding(EpochMetrics.inset)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Cancel", role: .cancel, action: onCancel)
                .buttonStyle(EpochSecondaryButtonStyle())
                .padding(EpochMetrics.inset)
        }
    }
}
