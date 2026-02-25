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
                    Label("Map", systemImage: "map")
                }
                .tag(AppTab.worldMap)
        }
        .tint(EpochPalette.rose)
        .sheet(item: $presentedSheet) { destination in
            switch destination {
            case .createCapsule:
                CreateCapsuleView()
                    .presentationSizing(.page)
            }
        }
    }
}

private struct CapsuleLibraryView: View {
    let capsules: [TimeCapsule]
    let onCreateCapsule: () -> Void

    private struct CapsuleNavigationTarget: Hashable, Identifiable {
        let capsule: TimeCapsule
        let launchAction: CapsuleDetailLaunchAction

        var id: UUID { capsule.id }

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.capsule.id == rhs.capsule.id && lhs.launchAction == rhs.launchAction
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(capsule.id)
            hasher.combine(launchAction)
        }
    }

    private enum CapsuleFilter: String, CaseIterable {
        case unopened = "Unopened"
        case opened = "Opened"
    }

    @State private var selectedFilter: CapsuleFilter = .unopened
    @State private var selectedCapsuleTarget: CapsuleNavigationTarget?
    @State private var lockedCapsulePendingConfirmation: TimeCapsule?

    private var openedCapsules: [TimeCapsule] {
        capsules.filter { $0.isOpened }
    }

    private var unopenedCapsules: [TimeCapsule] {
        capsules.filter { !$0.isOpened }
    }

    private var filteredCapsules: [TimeCapsule] {
        selectedFilter == .unopened ? unopenedCapsules : openedCapsules
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 24) {
                        CapsuleLibraryHero(onCreateCapsule: onCreateCapsule)

                        if capsules.isEmpty {
                            CapsuleEmptyState(onCreateCapsule: onCreateCapsule)
                        } else {
                            Picker("Capsule filter", selection: $selectedFilter.animation(.spring(response: 0.3, dampingFraction: 0.8))) {
                                ForEach(CapsuleFilter.allCases, id: \.self) { filter in
                                    Text(filter.rawValue)
                                        .tag(filter)
                                }
                            }
                            .pickerStyle(.segmented)

                            if filteredCapsules.isEmpty {
                                VStack(spacing: 12) {
                                    Image(systemName: selectedFilter == .unopened ? "lock.fill" : "shippingbox.fill")
                                        .font(.system(size: 36))
                                        .foregroundStyle(EpochPalette.rose.opacity(0.5))
                                    Text(selectedFilter == .unopened ? "No sealed capsules" : "No opened capsules yet")
                                        .font(.system(.body, design: .rounded))
                                        .foregroundStyle(EpochPalette.cocoa)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                            } else {
                                let leftCapsules = filteredCapsules.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
                                let rightCapsules = filteredCapsules.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element)
                                HStack(alignment: .top, spacing: 12) {
                                    VStack(spacing: 12) {
                                        ForEach(leftCapsules) { capsule in
                                            Button {
                                                handleCapsuleSelection(capsule)
                                            } label: {
                                                CapsuleRow(capsule: capsule)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    VStack(spacing: 12) {
                                        ForEach(rightCapsules) { capsule in
                                            Button {
                                                handleCapsuleSelection(capsule)
                                            } label: {
                                                CapsuleRow(capsule: capsule)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Epoch")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $selectedCapsuleTarget) { selectedCapsuleTarget in
                CapsuleDetailView(
                    capsule: selectedCapsuleTarget.capsule,
                    launchAction: selectedCapsuleTarget.launchAction
                )
            }
            .alert(
                "Capsule not ready",
                isPresented: Binding(
                    get: { lockedCapsulePendingConfirmation != nil },
                    set: { isPresented in
                        if !isPresented {
                            lockedCapsulePendingConfirmation = nil
                        }
                    }
                ),
                presenting: lockedCapsulePendingConfirmation
            ) { capsule in
                Button("Open Anyway", role: .destructive) {
                    presentCapsule(capsule, launchAction: .forceOpenImmediately)
                }
                Button("Cancel", role: .cancel) {}
            } message: { capsule in
                Text(
                    "\"\(capsule.title)\" is locked until \(capsule.unlockDate.formatted(date: .complete, time: .omitted)). Are you sure you want to open it now?"
                )
            }
        }
    }

    private func handleCapsuleSelection(_ capsule: TimeCapsule) {
        EpochHaptics.tap()

        if capsule.isOpened {
            presentCapsule(capsule, launchAction: .none)
        } else if capsule.unlockDate <= Date() {
            presentCapsule(capsule, launchAction: .openImmediately)
        } else {
            lockedCapsulePendingConfirmation = capsule
        }
    }

    private func presentCapsule(_ capsule: TimeCapsule, launchAction: CapsuleDetailLaunchAction) {
        lockedCapsulePendingConfirmation = nil
        selectedCapsuleTarget = CapsuleNavigationTarget(capsule: capsule, launchAction: launchAction)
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

                        Text("A box for every version of you")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(EpochPalette.ink)
                    }

                    Spacer()

                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Color.clear)
                            .overlay {
                                EpochCoralMeshFill()
                                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            }
                            .frame(width: 92, height: 92)

                        Image(systemName: "shippingbox.circle.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(.white.opacity(0.95))
                    }
                    .rotationEffect(.degrees(-7))
                    .shadow(color: Color.black.opacity(0.08), radius: 8, y: 4)
                }

                Text(
                    "Pack memories into a box, seal it, and let time do the rest."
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
                    .font(.system(size: 22, weight: .bold, design: .rounded))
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
    @State private var coverImage: UIImage?

    init(capsule: TimeCapsule) {
        self.capsule = capsule
        _coverImage = State(initialValue: capsule.coverImageData.flatMap(UIImage.init(data:)))
    }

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
        ZStack(alignment: .bottom) {
            Group {
                if let coverImage {
                    Image(uiImage: coverImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                } else {
                    EpochCoralMeshFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .overlay {
                            Image(systemName: "shippingbox.fill")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundStyle(EpochPalette.rose.opacity(0.5))
                        }
                }
            }
            .blur(radius: !capsule.isOpened && capsule.unlockDate > Date() ? 20 : 0)
            .clipped()

            EpochShadeMeshFill()
                .frame(height: 110)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(capsule.title)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        
                        Text(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    Spacer()
                    
                    if statusSummary == "Sealed" {
                        Image(systemName: "lock.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(EpochPalette.cocoa)
                            .padding(7)
                            .background(Color.white)
                            .clipShape(Circle())
                    }
                }
            }
            .padding(14)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 12, y: 8)
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}
