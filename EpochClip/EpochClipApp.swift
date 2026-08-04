import SwiftUI

@main
struct EpochClipApp: App {
    var body: some Scene {
        WindowGroup {
            ClipRootView()
                .preferredColorScheme(.light)
        }
    }
}
