import SwiftData
import SwiftUI

struct ContentView: View {
    @Query(sort: \TimeCapsule.creationDate, order: .reverse) private var capsules: [TimeCapsule]
    @State private var isPresentingCreate = false

    var body: some View {
        NavigationStack {
            Group {
                if capsules.isEmpty {
                    ContentUnavailableView(
                        "No Capsules Yet",
                        systemImage: "hourglass",
                        description: Text(
                            "Create your first time capsule with journaling suggestions and ambient audio."
                        )
                    )
                } else {
                    List {
                        ForEach(capsules) { capsule in
                            CapsuleRow(capsule: capsule)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Epoch")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingCreate = true
                    } label: {
                        Label("New Capsule", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingCreate) {
                CreateCapsuleView()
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
            if let notes = capsule.textNotes, let firstNote = notes.first {
                Text(firstNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}
