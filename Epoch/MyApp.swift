import SwiftData
import SwiftUI

@main
struct MyApp: App {
    private let sharedModelContainer: ModelContainer = {
        let schema = Schema([TimeCapsule.self])
        // The iCloud entitlement exists only for capsule share links; without
        // an explicit .none, SwiftData's .automatic default would try to
        // CloudKit-mirror this store and fail to load it.
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.light)
                .handlesSharedCapsuleLinks()
        }
        .modelContainer(sharedModelContainer)
    }
}
