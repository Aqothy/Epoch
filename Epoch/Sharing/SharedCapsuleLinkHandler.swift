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
    private enum Presentation: Identifiable {
        case loading
        case remote(TimeCapsule)
        case local(TimeCapsule)
        case failed(String)

        var id: Int {
            switch self {
            case .loading: 0
            case .remote: 1
            case .local: 2
            case .failed: 3
            }
        }
    }

    @Environment(\.modelContext) private var modelContext
    @State private var presentation: Presentation?
    @State private var fetchTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                handle(activity.webpageURL)
            }
            .fullScreenCover(item: $presentation) { presentation in
                NavigationStack {
                    Group {
                        switch presentation {
                        case .loading:
                            SharedCapsuleLoadingView()
                        case .remote(let capsule):
                            SharedCapsuleExperienceView(capsule: capsule)
                        case .local(let capsule):
                            SharedCapsuleExperienceView(capsule: capsule)
                        case .failed(let message):
                            SharedCapsuleUnavailableView(message: message)
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Close", action: dismissPresentation)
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
            return
        }

        presentation = .loading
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
                presentation = .failed(error.localizedDescription)
            }
        }
    }

    private func dismissPresentation() {
        cancelFetchAndCleanUpRemoteCapsule()
        presentation = nil
    }

    private func cancelFetchAndCleanUpRemoteCapsule() {
        fetchTask?.cancel()
        fetchTask = nil
        if case .remote(let capsule) = presentation {
            CapsuleShareCodec.removePersistedMedia(for: capsule)
        }
    }
}
