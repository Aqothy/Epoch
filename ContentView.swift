import SwiftData
import SwiftUI
import UIKit

struct ContentView: View {
    private enum AppTab: Hashable {
        case capsules
        case worldMap
    }

    private enum ContentSheet: String, Identifiable {
        case createCapsule

        var id: String { rawValue }
    }

    @Query(sort: \TimeCapsule.creationDate, order: .reverse) private var capsules: [TimeCapsule]
    @State private var selectedTab: AppTab = .capsules
    @State private var presentedSheet: ContentSheet?

    var body: some View {
        TabView(selection: $selectedTab) {
            CapsuleLibraryView(capsules: capsules) {
                presentedSheet = .createCapsule
            }
            .tabItem {
                Label("Capsules", systemImage: "shippingbox")
            }
            .tag(AppTab.capsules)

            CapsuleWorldMapView(capsules: capsules)
                .tabItem {
                    Label("World Map", systemImage: "map")
                }
                .tag(AppTab.worldMap)
        }
        .sheet(item: $presentedSheet) { destination in
            switch destination {
            case .createCapsule:
                CreateCapsuleView()
            }
        }
    }
}

private struct CapsuleLibraryView: View {
    let capsules: [TimeCapsule]
    let onCreateCapsule: () -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(capsules) { capsule in
                    NavigationLink {
                        CapsuleDetailView(capsule: capsule)
                    } label: {
                        CapsuleRow(capsule: capsule)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .overlay {
                if capsules.isEmpty {
                    ContentUnavailableView(
                        "No Capsules Yet",
                        systemImage: "hourglass",
                        description: Text(
                            "Create your first time capsule with notes, photos, and a personal voice recording."
                        )
                    )
                }
            }
            .navigationTitle("Epoch")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        onCreateCapsule()
                    } label: {
                        Label("New Capsule", systemImage: "plus")
                    }
                }
            }
        }
    }
}

private struct CapsuleRow: View {
    let capsule: TimeCapsule

    private var statusSummary: String {
        if capsule.isOpened {
            return "Opened"
        }

        if capsule.unlockDate <= Date() {
            return "Ready"
        }

        return "Sealed"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            CapsuleRowCoverThumbnail(capsule: capsule)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 8) {
                    Text(capsule.title)
                        .font(.headline)

                    if capsule.isLocationLocked {
                        Image(systemName: "location.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .padding(.top, 4)
                    }

                    Spacer(minLength: 8)

                    Text(statusSummary)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(capsule.isOpened ? .green : .orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background((capsule.isOpened ? Color.green : Color.orange).opacity(0.12))
                        .clipShape(Capsule())
                }

                Text("Unlocks \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if let locationSummary = capsule.locationSummary, capsule.isLocationLocked {
                    Text(locationSummary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let firstNote = capsule.textNotes.first {
                    Text(firstNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct CapsuleRowCoverThumbnail: View {
    let capsule: TimeCapsule
    @State private var coverImage: UIImage?

    init(capsule: TimeCapsule) {
        self.capsule = capsule
        _coverImage = State(initialValue: capsule.coverImageData.flatMap(UIImage.init(data:)))
    }

    var body: some View {
        Group {
            if let coverImage {
                Image(uiImage: coverImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [Color.orange.opacity(0.28), Color.yellow.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    Image(systemName: "shippingbox.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
        .frame(width: 76, height: 76)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}
