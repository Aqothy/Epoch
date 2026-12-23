import SwiftUI

/// Resolves the invocation URL into a shared capsule and hands it to the
/// shared experience view. The clip only ever reads the public database.
struct ClipRootView: View {
    private enum Phase {
        case waiting
        case loading
        case ready(TimeCapsule)
        case failed(String)
    }

    @State private var phase: Phase = .waiting
    @State private var fetchTask: Task<Void, Never>?

    var body: some View {
        Group {
            switch phase {
            case .ready(let capsule):
                NavigationStack {
                    SharedCapsuleExperienceView(capsule: capsule)
                }
            case .waiting, .loading:
                SharedCapsuleLoadingView()
            case .failed(let message):
                SharedCapsuleUnavailableView(message: message)
            }
        }
        .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
            handleInvocation(activity.webpageURL)
        }
        .task {
            // Launched without a link there is nothing to load, so say so
            // rather than spinning forever.
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, case .waiting = phase else { return }
            phase = .failed("Open a capsule link someone shared with you to see it here.")
        }
        .onDisappear(perform: cancelFetchAndCleanUpCapsule)
    }

    private func handleInvocation(_ url: URL?) {
        cancelFetchAndCleanUpCapsule()

        guard let url, let recordName = CapsuleShareService.recordName(fromInvocationURL: url)
        else {
            phase = .failed("This capsule link isn't valid.")
            return
        }

        phase = .loading
        fetchTask = Task {
            do {
                let capsule = try await CapsuleShareService.fetchCapsule(recordName: recordName)
                guard !Task.isCancelled else {
                    CapsuleShareCodec.removePersistedMedia(for: capsule)
                    return
                }
                phase = .ready(capsule)
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(CapsuleShareService.userMessage(for: error))
            }
        }
    }

    private func cancelFetchAndCleanUpCapsule() {
        fetchTask?.cancel()
        fetchTask = nil
        if case .ready(let capsule) = phase {
            CapsuleShareCodec.removePersistedMedia(for: capsule)
        }
    }
}
