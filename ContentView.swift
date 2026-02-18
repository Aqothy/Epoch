import SwiftData
import SwiftUI

struct ContentView: View {
    private enum ContentSheet: String, Identifiable {
        case createCapsule

        var id: String { rawValue }
    }

    @Query(sort: \TimeCapsule.creationDate, order: .reverse) private var capsules: [TimeCapsule]
    @State private var presentedSheet: ContentSheet?

    var body: some View {
        NavigationStack {
            List {
                ForEach(capsules) { capsule in
                    CapsuleRow(capsule: capsule)
                }
            }
            .listStyle(.insetGrouped)
            .overlay {
                if capsules.isEmpty {
                    ContentUnavailableView(
                        "No Capsules Yet",
                        systemImage: "hourglass",
                        description: Text(
                            "Create your first time capsule with journaling suggestions and ambient audio."
                        )
                    )
                }
            }
            .navigationTitle("Epoch")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        presentedSheet = .createCapsule
                    } label: {
                        Label("New Capsule", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $presentedSheet) { destination in
                switch destination {
                case .createCapsule:
                    CreateCapsuleView()
                }
            }
        }
    }
}

struct CapsuleRow: View {
    let capsule: TimeCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(capsule.title)
                .font(.headline)
            Text("Unlocks \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let firstNote = capsule.textNotes.first {
                Text(firstNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}
