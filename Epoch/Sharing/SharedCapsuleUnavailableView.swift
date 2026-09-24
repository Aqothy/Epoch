import SwiftUI

/// Full-screen error state for a share link that can't be resolved.
struct SharedCapsuleUnavailableView: View {
    let message: String

    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "shippingbox")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(EpochPalette.cocoa)
                Text(message)
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)
                    .multilineTextAlignment(.center)
            }
            .padding(EpochMetrics.inset)
        }
    }
}
