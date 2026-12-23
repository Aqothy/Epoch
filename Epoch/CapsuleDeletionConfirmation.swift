import SwiftData
import SwiftUI

extension View {
    /// Confirms and performs deletion of the bound capsule.
    ///
    /// `onReadyToDelete` lets a screen that is displaying the capsule close
    /// itself first; when provided, that screen performs the final delete.
    func capsuleDeletion(
        capsule: Binding<TimeCapsule?>,
        onReadyToDelete: ((TimeCapsule) -> Void)? = nil
    ) -> some View {
        modifier(CapsuleDeletionConfirmation(capsule: capsule, onReadyToDelete: onReadyToDelete))
    }
}

private struct CapsuleDeletionConfirmation: ViewModifier {
    @Binding var capsule: TimeCapsule?
    let onReadyToDelete: ((TimeCapsule) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @State private var isShowingError = false
    @State private var errorMessage = ""

    func body(content: Content) -> some View {
        content
            .alert(
                "Delete this capsule?",
                isPresented: Binding(
                    get: { capsule != nil },
                    set: { if !$0 { capsule = nil } }
                ),
                presenting: capsule
            ) { capsule in
                Button("Delete", role: .destructive) {
                    delete(capsule)
                }
                Button("Cancel", role: .cancel) {}
            } message: { capsule in
                if capsule.sharedRecordName == nil {
                    Text("Everything inside is permanently removed. This can't be undone.")
                } else {
                    Text("Everything inside is permanently removed and its share link stops working. This can't be undone.")
                }
            }
            .alert("Couldn't delete capsule", isPresented: $isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
    }

    private func delete(_ capsule: TimeCapsule) {
        Task {
            do {
                // Revoked first: without the local record there would be no way
                // left to take the published copy down.
                if let recordName = capsule.sharedRecordName {
                    try await CapsuleShareService.revoke(recordName: recordName)
                }
                if let onReadyToDelete {
                    onReadyToDelete(capsule)
                } else {
                    try CapsuleDeletion.delete(capsule, from: modelContext)
                }
            } catch {
                errorMessage = CapsuleShareService.userMessage(for: error)
                isShowingError = true
            }
        }
    }
}
