import SwiftData
import SwiftUI

extension View {
    /// Handles capsule share-link invocations in the full app. iOS routes an
    /// App Clip link here instead of the clip once the app is installed.
    func handlesSharedCapsuleLinks() -> some View {
        modifier(SharedCapsuleLinkHandler())
    }
}

private struct SharedCapsuleLinkHandler: ViewModifier {
    private enum Presentation {
        case loading
        case remote(TimeCapsule)
        case local(TimeCapsule)
        case failed(String)
    }

    @Environment(\.modelContext) private var modelContext
    // The cover's visibility and its content are tracked separately so moving
    // from loading to loaded swaps the content in place instead of dismissing
    // and re-presenting the cover.
    @State private var isPresented = false
    @State private var presentation: Presentation = .loading
    @State private var fetchTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                handle(activity.webpageURL)
            }
            .fullScreenCover(isPresented: $isPresented, onDismiss: cleanUpAfterDismissal) {
                NavigationStack {
                    Group {
                        switch presentation {
                        case .loading:
                            SharedCapsuleLoadingView()
                        case .remote(let capsule), .local(let capsule):
                            SharedCapsuleExperienceView(capsule: capsule)
                        case .failed(let message):
                            SharedCapsuleUnavailableView(message: message)
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") {
                                isPresented = false
                            }
                            .foregroundStyle(EpochPalette.rose)
                        }
                    }
                }
            }
    }

    private func handle(_ url: URL?) {
        guard let url, let recordName = CapsuleShareService.recordName(fromInvocationURL: url)
        else { return }

        cancelFetchAndCleanUpRemoteCapsule()

        // The sharer's own capsule opens locally — no fetch needed.
        var descriptor = FetchDescriptor<TimeCapsule>(
            predicate: #Predicate { $0.sharedRecordName == recordName }
        )
        descriptor.fetchLimit = 1
        if let localCapsule = try? modelContext.fetch(descriptor).first {
            presentation = .local(localCapsule)
            isPresented = true
            return
        }

        presentation = .loading
        isPresented = true
        fetchTask = Task {
            do {
                let capsule = try await CapsuleShareService.fetchCapsule(recordName: recordName)
                guard !Task.isCancelled else {
                    CapsuleShareCodec.removePersistedMedia(for: capsule)
                    return
                }
                presentation = .remote(capsule)
            } catch {
                guard !Task.isCancelled else { return }
                presentation = .failed(CapsuleShareService.userMessage(for: error))
            }
        }
    }

    private func cleanUpAfterDismissal() {
        cancelFetchAndCleanUpRemoteCapsule()
        presentation = .loading
    }

    private func cancelFetchAndCleanUpRemoteCapsule() {
        fetchTask?.cancel()
        fetchTask = nil
        if case .remote(let capsule) = presentation {
            CapsuleShareCodec.removePersistedMedia(for: capsule)
        }
    }
}
