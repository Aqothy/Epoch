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
                EpochHaptics.tap()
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
        .tint(EpochPalette.rose)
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
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 18) {
                        CapsuleLibraryHero(onCreateCapsule: onCreateCapsule)

                        if capsules.isEmpty {
                            CapsuleEmptyState(onCreateCapsule: onCreateCapsule)
                        } else {
                            ForEach(capsules) { capsule in
                                NavigationLink {
                                    CapsuleDetailView(capsule: capsule)
                                } label: {
                                    CapsuleRow(capsule: capsule)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }
            }
            .navigationTitle("Epoch")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct CapsuleLibraryHero: View {
    let onCreateCapsule: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TIME CAPSULES")
                            .font(.caption.weight(.bold))
                            .tracking(2)
                            .foregroundStyle(EpochPalette.rose)

                        Text("Warm little boxes for future feelings")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)
                    }

                    Spacer()

                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [EpochPalette.peach, EpochPalette.coral],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 92, height: 92)

                        Image(systemName: "shippingbox.circle.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(.white.opacity(0.95))
                    }
                    .rotationEffect(.degrees(-7))
                    .shadow(color: EpochPalette.coral.opacity(0.22), radius: 20, y: 14)
                }

                Text(
                    "Seal notes, polaroids, videos, voice memos, stickers, and a place in the world into something that feels worth opening."
                )
                .font(.system(.body, design: .rounded))
                .foregroundStyle(EpochPalette.cocoa)

                Button("Create a capsule", action: onCreateCapsule)
                    .buttonStyle(EpochPrimaryButtonStyle())
            }
        }
    }
}

private struct CapsuleEmptyState: View {
    let onCreateCapsule: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your shelf is empty")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text(
                    "Start with one capsule. Give it a title, bury it where you stand, and make the opening feel like a reward."
                )
                .font(.system(.body, design: .rounded))
                .foregroundStyle(EpochPalette.cocoa)

                Button("Start the first one", action: onCreateCapsule)
                    .buttonStyle(EpochSecondaryButtonStyle())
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

    private var statusColor: Color {
        switch statusSummary {
        case "Opened":
            return Color.green
        case "Ready":
            return EpochPalette.rose
        default:
            return EpochPalette.cocoa
        }
    }

    var body: some View {
        EpochCard(padding: 14) {
            HStack(alignment: .top, spacing: 14) {
                CapsuleRowCoverThumbnail(capsule: capsule)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(capsule.title)
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .foregroundStyle(EpochPalette.ink)

                            Text(
                                "Unlocks \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))"
                            )
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(EpochPalette.cocoa)
                        }

                        Spacer(minLength: 10)

                        Text(statusSummary)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(statusColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(statusColor.opacity(0.12))
                            .clipShape(Capsule())
                    }

                    if let locationSummary = capsule.locationSummary {
                        Label(locationSummary, systemImage: "location.fill")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(EpochPalette.cocoa)
                            .lineLimit(1)
                    }

                    if let firstNote = capsule.textNotes.first {
                        Text(firstNote)
                            .font(.system(.footnote, design: .serif))
                            .foregroundStyle(EpochPalette.ink.opacity(0.82))
                            .lineLimit(2)
                    } else if !capsule.capsuleDescription.isEmpty {
                        Text(capsule.capsuleDescription)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(EpochPalette.ink.opacity(0.82))
                            .lineLimit(2)
                    }

                    HStack(spacing: 8) {
                        EpochPill(
                            title: "\(capsule.textNotes.count) notes", systemImage: "note.text")
                        EpochPill(
                            title: "\(capsule.polaroidData.count) polaroids", systemImage: "photo")
                        if !capsule.videoPaths.isEmpty {
                            EpochPill(
                                title: "\(capsule.videoPaths.count) videos",
                                systemImage: "video.fill"
                            )
                        }
                    }
                }
            }
        }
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
        ZStack {
            Group {
                if let coverImage {
                    Image(uiImage: coverImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [
                            EpochPalette.peach, EpochPalette.cream,
                            EpochPalette.coral.opacity(0.85),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .overlay {
                        Image(systemName: "shippingbox.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(EpochPalette.rose)
                    }
                }
            }
            .frame(width: 96, height: 116)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .shadow(color: EpochPalette.coral.opacity(0.18), radius: 18, y: 12)
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}
