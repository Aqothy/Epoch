import SwiftUI

/// Pre-reveal screen for a shared capsule: invites unlocked recipients into
/// AR and tells sealed recipients when the capsule opens.
struct SharedCapsuleLandingView: View {
    let capsule: TimeCapsule
    let isDateUnlocked: Bool
    let isARSupported: Bool
    let onOpen: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image("Capsule")
                .resizable()
                .scaledToFit()
                .frame(width: 132)

            Text(capsule.displayTitle)
                .font(.epochTitle)
                .foregroundStyle(EpochPalette.ink)
                .multilineTextAlignment(.center)

            if isDateUnlocked {
                Text("Someone shared this capsule with you.")
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)

                Button(
                    isARSupported ? "Open in AR" : "Open capsule",
                    systemImage: isARSupported ? "arkit" : "shippingbox",
                    action: onOpen
                )
                .font(.epochHeadline)
                .buttonStyle(.borderedProminent)
                .tint(EpochPalette.rose)
            } else {
                Text("This capsule is sealed until \(capsule.unlockDate.formatted(date: .abbreviated, time: .shortened)).")
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)
                    .multilineTextAlignment(.center)

                if isARSupported {
                    Button("Take a peek in AR", systemImage: "arkit", action: onOpen)
                        .font(.epochHeadline)
                        .buttonStyle(.borderedProminent)
                        .tint(EpochPalette.rose)
                }
            }
        }
        .padding(EpochMetrics.inset)
    }
}
