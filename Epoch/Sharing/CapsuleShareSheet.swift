import SwiftUI

/// Manages a capsule's share link: send it, copy it, or stop sharing.
struct CapsuleShareSheet: View {
    @Environment(\.dismiss) private var dismiss

    let capsule: TimeCapsule
    let shareURL: URL
    let onStopSharing: () async -> Bool

    @State private var isRevoking = false
    @State private var isConfirmingStopSharing = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "paperplane.circle.fill")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(EpochPalette.rose)

                Text("This capsule has a share link")
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                Text(
                    "Anyone with the link can experience the capsule — no app needed. It stays sealed for them until \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))."
                )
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
                    .background(EpochPalette.cream, in: .rect(cornerRadius: EpochMetrics.control))
                    .textSelection(.enabled)

                ShareLink(item: shareURL) {
                    Label("Send link", systemImage: "square.and.arrow.up")
                        .font(.epochHeadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(EpochPalette.rose)

                Button(role: .destructive) {
                    isConfirmingStopSharing = true
                } label: {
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
                .confirmationDialog(
                    "Stop sharing this capsule?",
                    isPresented: $isConfirmingStopSharing,
                    titleVisibility: .visible
                ) {
                    Button("Stop sharing", role: .destructive, action: stopSharing)
                } message: {
                    Text("The link stops working for everyone you sent it to.")
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
