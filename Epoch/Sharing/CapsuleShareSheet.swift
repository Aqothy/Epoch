import SwiftUI

/// Manages a capsule's share link: send it, copy it, or stop sharing.
struct CapsuleShareSheet: View {
    @Environment(\.dismiss) private var dismiss

    let capsule: TimeCapsule
    let shareURL: URL
    let onStopSharing: () async -> Bool

    @State private var isRevoking = false

    var body: some View {
        VStack(spacing: 20) {
            Capsule()
                .fill(EpochPalette.cocoa.opacity(0.3))
                .frame(width: 40, height: 5)
                .padding(.top, 10)

            Image(systemName: "paperplane.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(EpochPalette.rose)

            Text("This capsule has a share link")
                .font(.epochSectionTitle)
                .foregroundStyle(EpochPalette.ink)

            Text("Anyone with the link can experience the capsule — no app needed. It stays sealed for them until \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted)).")
                .font(.epochFootnote)
                .foregroundStyle(EpochPalette.cocoa)
                .multilineTextAlignment(.center)

            Text(shareURL.absoluteString)
                .font(.epochCaption)
                .foregroundStyle(EpochPalette.cocoa)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: EpochMetrics.control)
                        .fill(EpochPalette.cream)
                )
                .textSelection(.enabled)

            ShareLink(item: shareURL) {
                Label("Send link", systemImage: "square.and.arrow.up")
                    .font(.epochHeadline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(EpochPalette.rose)

            Button(role: .destructive, action: stopSharing) {
                if isRevoking {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text("Stop sharing")
                        .font(.epochSubheadline)
                        .frame(maxWidth: .infinity)
                }
            }
            .disabled(isRevoking)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .presentationDetents([.medium])
        .presentationBackground(EpochPalette.surface)
    }

    private func stopSharing() {
        isRevoking = true
        Task {
            let didStopSharing = await onStopSharing()
            isRevoking = false
            if didStopSharing {
                dismiss()
            }
        }
    }
}
