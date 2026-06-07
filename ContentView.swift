import SwiftData
import SwiftUI
import UIKit

struct ContentView: View {
    private enum AppTab: Hashable {
        case capsules
        case worldMap
    }

    private enum ContentSheet: Identifiable {
        case createCapsule
        case editDraft(TimeCapsule)

        var id: String {
            switch self {
            case .createCapsule:
                return "createCapsule"
            case .editDraft(let capsule):
                return "editDraft-\(capsule.id)"
            }
        }
    }

    @Query(sort: \TimeCapsule.creationDate, order: .reverse) private var capsules: [TimeCapsule]
    @State private var selectedTab: AppTab = .capsules
    @State private var presentedSheet: ContentSheet?

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Boxes", systemImage: "shippingbox", value: .capsules) {
                CapsuleLibraryView(
                    capsules: capsules,
                    onCreateCapsule: {
                        EpochHaptics.tap()
                        presentedSheet = .createCapsule
                    },
                    onEditDraft: { capsule in
                        EpochHaptics.tap()
                        presentedSheet = .editDraft(capsule)
                    }
                )
            }

            Tab("Map", systemImage: "map", value: .worldMap) {
                CapsuleWorldMapView(capsules: capsules)
            }
        }
        .tint(EpochPalette.rose)
        .sheet(item: $presentedSheet) { destination in
            switch destination {
            case .createCapsule:
                CreateCapsuleView()
                    .presentationSizing(.page)
            case .editDraft(let capsule):
                CreateCapsuleView(capsule: capsule)
                    .presentationSizing(.page)
            }
        }
    }
}

private struct CapsuleLibraryView: View {
    let capsules: [TimeCapsule]
    let onCreateCapsule: () -> Void
    let onEditDraft: (TimeCapsule) -> Void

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

    private var draftCapsules: [TimeCapsule] {
        capsules
            .filter(\.isDraft)
            .sorted { $0.modifiedDate > $1.modifiedDate }
    }

    private var savedCapsules: [TimeCapsule] {
        capsules.filter { !$0.isDraft }
    }

    private var openedCapsules: [TimeCapsule] {
        savedCapsules.filter { $0.isOpened }
    }

    private var unopenedCapsules: [TimeCapsule] {
        savedCapsules.filter { !$0.isOpened }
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
                            CapsuleEmptyState()
                        } else {
                            if !draftCapsules.isEmpty {
                                CapsuleDraftShelf(capsules: draftCapsules, onEditDraft: onEditDraft)
                            }

                            if savedCapsules.isEmpty {
                                CapsuleNoSavedBoxesState()
                            } else {
                                Picker(
                                    "Box filter",
                                    selection: $selectedFilter.animation(
                                        .spring(response: 0.3, dampingFraction: 0.8))
                                ) {
                                    ForEach(CapsuleFilter.allCases, id: \.self) { filter in
                                        Text(filter.rawValue)
                                            .tag(filter)
                                    }
                                }
                                .pickerStyle(.segmented)

                                if filteredCapsules.isEmpty {
                                    VStack(spacing: 12) {
                                        Image(
                                            systemName: selectedFilter == .unopened
                                                ? "lock.fill" : "shippingbox.fill"
                                        )
                                        .font(.system(size: 36))
                                        .foregroundStyle(EpochPalette.rose.opacity(0.5))
                                        Text(
                                            selectedFilter == .unopened
                                                ? "No sealed boxes" : "No opened boxes yet"
                                        )
                                        .font(.system(.body, design: .rounded))
                                        .foregroundStyle(EpochPalette.cocoa)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 32)
                                } else {
                                    LazyVGrid(
                                        columns: [GridItem(.adaptive(minimum: 300), spacing: 16)],
                                        spacing: 16
                                    ) {
                                        ForEach(filteredCapsules) { capsule in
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
            .lockedCapsuleAlert(capsule: $lockedCapsulePendingConfirmation) { capsule in
                presentCapsule(capsule, launchAction: .forceOpenImmediately)
            }
        }
    }

    private func handleCapsuleSelection(_ capsule: TimeCapsule) {
        EpochHaptics.tap()

        if capsule.isDraft {
            onEditDraft(capsule)
            return
        }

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
        selectedCapsuleTarget = CapsuleNavigationTarget(
            capsule: capsule, launchAction: launchAction)
    }
}

private struct CapsuleLibraryHero: View {
    let onCreateCapsule: () -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Epoch")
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
                                    .clipShape(
                                        RoundedRectangle(cornerRadius: 26, style: .continuous))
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

                Button("Create a box", action: onCreateCapsule)
                    .buttonStyle(EpochPrimaryButtonStyle())
            }
        }
    }
}

private struct CapsuleEmptyState: View {
    var body: some View {
        EpochCard(padding: 24) {
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(EpochPalette.peach.opacity(0.18))
                        .frame(width: 88, height: 88)

                    Image(systemName: "shippingbox.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(EpochPalette.rose.opacity(0.85))
                }

                VStack(spacing: 8) {
                    Text("No boxes yet")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(EpochPalette.ink)

                    Text("A tiny shelf for future memories, still waiting for its first keepsake.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(EpochPalette.cocoa)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

private struct CapsuleDraftShelf: View {
    let capsules: [TimeCapsule]
    let onEditDraft: (TimeCapsule) -> Void

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                EpochSectionHeader(
                    eyebrow: "Drafts",
                    title: "Continue filling a box",
                    detail: "Saved progress stays editable until you seal it."
                )

                LazyVStack(spacing: 12) {
                    ForEach(capsules) { capsule in
                        Button {
                            onEditDraft(capsule)
                        } label: {
                            CapsuleDraftRow(capsule: capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct CapsuleDraftRow: View {
    let capsule: TimeCapsule

    private var savedPieceCount: Int {
        capsule.textNotes.count
            + capsule.polaroidData.count
            + capsule.stickerData.count
            + capsule.audioFileNames.count
            + capsule.videoFileNames.count
            + (capsule.coverImageData == nil ? 0 : 1)
            + (capsule.eventSummary == nil ? 0 : 1)
            + (capsule.hasBurialLocation ? 1 : 0)
    }

    private var progressSummary: String {
        savedPieceCount == 0 ? "Ready for details" : "\(savedPieceCount) parts saved"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            CapsuleDraftThumbnail(capsule: capsule)

            VStack(alignment: .leading, spacing: 6) {
                Text(capsule.displayTitle)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                Text(progressSummary)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)

                Label(
                    "Saved \(capsule.modifiedDate.formatted(date: .abbreviated, time: .shortened))",
                    systemImage: "clock"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(EpochPalette.rose)
            }

            Spacer(minLength: 10)

            Label("Continue", systemImage: "pencil")
                .font(.caption.weight(.bold))
                .foregroundStyle(EpochPalette.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(EpochPalette.cream.opacity(0.95), in: Capsule())
        }
        .padding(14)
        .background(EpochPalette.peach.opacity(0.16))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct CapsuleDraftThumbnail: View {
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
                EpochPaperMeshFill()
                    .overlay {
                        Image(systemName: "pencil.and.outline")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(EpochPalette.rose)
                    }
            }
        }
        .frame(width: 68, height: 68)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}

private struct CapsuleNoSavedBoxesState: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.open.fill")
                .font(.title2.weight(.bold))
                .foregroundStyle(EpochPalette.rose.opacity(0.72))

            Text("No sealed boxes yet")
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(EpochPalette.cocoa)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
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
        if capsule.isDateUnlocked {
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
            .blur(radius: capsule.isSealed ? 20 : 0)
            .clipped()

            EpochShadeMeshFill()
                .frame(height: 110)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(capsule.displayTitle)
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
