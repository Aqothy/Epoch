import SwiftUI

@main
struct EpochClipApp: App {
    init() {
        // The clip only stores copies of shared capsule media, which a previous
        // launch may have left behind when the clip was closed.
        CapsuleMediaStorage.removeAllFiles()
    }

    var body: some Scene {
        WindowGroup {
            ClipRootView()
                .preferredColorScheme(.light)
        }
    }
}
