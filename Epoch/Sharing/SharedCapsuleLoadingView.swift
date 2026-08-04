import SwiftUI

/// Full-screen fetch state shown while a shared capsule downloads.
struct SharedCapsuleLoadingView: View {
    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Image("Capsule")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120)
                ProgressView("Unearthing capsule…")
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)
                    .tint(EpochPalette.rose)
            }
        }
    }
}
