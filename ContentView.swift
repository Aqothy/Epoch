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
            Tab("Capsules", systemImage: "shippingbox", value: .capsules) {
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

private enum CapsuleFilter: String, CaseIterable {
    case unopened = "Sealed"
    case opened = "Opened"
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

    private var librarySummary: String {
        let sealed = unopenedCapsules.count
        if sealed == 0 {
            return "Every capsule is open."
        }
        let noun = sealed == 1 ? "capsule" : "capsules"
        return "\(sealed) \(noun) sealed, waiting for the right day."
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 28) {
                        if capsules.isEmpty {
                            CapsuleEmptyState(onCreateCapsule: onCreateCapsule)
                        } else {
                            Text(librarySummary)
                                .font(.epochCallout)
                                .foregroundStyle(EpochPalette.cocoa)
                                .fixedSize(horizontal: false, vertical: true)

                            if !draftCapsules.isEmpty {
                                CapsuleDraftShelf(capsules: draftCapsules, onEditDraft: onEditDraft)
                            }

                            if savedCapsules.isEmpty {
                                CapsuleNoSavedCapsulesState()
                            } else {
                                Picker(
                                    "Capsule filter",
                                    selection: $selectedFilter.animation(
                                        .spring(response: 0.3, dampingFraction: 0.85))
                                ) {
                                    ForEach(CapsuleFilter.allCases, id: \.self) { filter in
                                        Text(filter.rawValue)
                                            .tag(filter)
                                    }
                                }
                                .pickerStyle(.segmented)

                                if filteredCapsules.isEmpty {
                                    CapsuleFilterEmptyState(
                                        systemImage: selectedFilter == .unopened
                                            ? "lock" : "shippingbox",
                                        message: selectedFilter == .unopened
                                            ? "Nothing sealed right now."
                                            : "No capsules opened yet."
                                    )
                                } else {
                                    CapsuleGrid(
                                        capsules: filteredCapsules,
                                        onSelect: handleCapsuleSelection
                                    )
                                }
                            }
                        }
                    }
                    .frame(maxWidth: 1100)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 36)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("Capsules")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Create a capsule", systemImage: "plus", action: onCreateCapsule)
                }
            }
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

// MARK: - Collection grid

private struct CapsuleGrid: View {
    let capsules: [TimeCapsule]
    let onSelect: (TimeCapsule) -> Void

    private let columns = [GridItem(.adaptive(minimum: 165, maximum: 260), spacing: 16)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
            ForEach(capsules) { capsule in
                Button {
                    onSelect(capsule)
                } label: {
                    CapsuleCard(capsule: capsule)
                }
                .buttonStyle(CapsulePressStyle())
            }
        }
    }
}

/// A gallery item: a cover plate with the title and status sitting underneath,
/// like a shelf of keepsakes rather than a stack of slabs.
private struct CapsuleCard: View {
    let capsule: TimeCapsule
    @State private var coverImage: UIImage?

    init(capsule: TimeCapsule) {
        self.capsule = capsule
        _coverImage = State(initialValue: capsule.coverImageData.flatMap(UIImage.init(data:)))
    }

    private var statusKind: EpochStatusTag.Kind {
        if capsule.isOpened { return .opened }
        if capsule.isDateUnlocked { return .ready }
        return .sealed
    }

    private var statusLine: String {
        switch statusKind {
        case .opened: "Opened"
        case .ready: "Ready to open"
        case .sealed: "Opens \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))"
        case .draft: "Draft"
        }
    }

    private var statusColor: Color {
        switch statusKind {
        case .opened: EpochPalette.cocoa.opacity(0.55)
        case .ready: EpochPalette.rose
        case .sealed: EpochPalette.coral
        case .draft: EpochPalette.cocoa
        }
    }

    @ViewBuilder
    private var cover: some View {
        if let coverImage {
            Image(uiImage: coverImage)
                .resizable()
                .scaledToFill()
        } else {
            EpochCoralMeshFill()
                .overlay {
                    EpochCapsuleArtwork()
                        .padding(18)
                }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Color.clear
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .overlay {
                    cover.blur(radius: capsule.isSealed ? 18 : 0)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    if capsule.isSealed {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(.ultraThinMaterial, in: .circle)
                            .overlay {
                                Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1)
                            }
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(EpochPalette.ink.opacity(0.06), lineWidth: 1)
                }
                .shadow(color: EpochPalette.cocoa.opacity(0.16), radius: 11, y: 7)

            VStack(alignment: .leading, spacing: 4) {
                Text(capsule.displayTitle)
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)

                    Text(statusLine)
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)
        }
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}

/// A gentle press feedback used across tappable cards.
private struct CapsulePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(
                .spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

// MARK: - Drafts

private struct CapsuleDraftShelf: View {
    let capsules: [TimeCapsule]
    let onEditDraft: (TimeCapsule) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Drafts")
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                Text("pick up where you left off")
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
            }

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(capsules) { capsule in
                        Button {
                            onEditDraft(capsule)
                        } label: {
                            CapsuleDraftCard(capsule: capsule)
                        }
                        .buttonStyle(CapsulePressStyle())
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 2)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct CapsuleDraftCard: View {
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
        guard savedPieceCount > 0 else { return "Ready for details" }
        let noun = savedPieceCount == 1 ? "part" : "parts"
        return "\(savedPieceCount) \(noun) saved"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            CapsuleDraftThumbnail(capsule: capsule)
                .frame(width: 172, height: 122)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topLeading) {
                    Label("Draft", systemImage: "pencil.line")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(EpochPalette.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: .capsule)
                        .padding(8)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(EpochPalette.ink.opacity(0.06), lineWidth: 1)
                }
                .shadow(color: EpochPalette.cocoa.opacity(0.14), radius: 9, y: 6)

            VStack(alignment: .leading, spacing: 2) {
                Text(capsule.displayTitle)
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(1)

                Text(progressSummary)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
        .frame(width: 172)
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
                        EpochCapsuleArtwork()
                            .padding(20)
                            .opacity(0.9)
                    }
            }
        }
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}

// MARK: - Empty states

private struct CapsuleEmptyState: View {
    let onCreateCapsule: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            EpochCapsuleArtwork()
                .frame(width: 190, height: 190)
                .shadow(color: EpochPalette.coral.opacity(0.22), radius: 20, y: 12)

            VStack(spacing: 10) {
                Text("Start your first capsule")
                    .font(.epochTitle)
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.center)

                Text(
                    "Gather a few photos, notes, and voices, seal them, and let time hand them back to you."
                )
                .font(.epochBody)
                .foregroundStyle(EpochPalette.cocoa)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 420)

            Button("Create a capsule", systemImage: "plus", action: onCreateCapsule)
                .buttonStyle(EpochPrimaryButtonStyle())
                .frame(maxWidth: 300)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 36)
        .padding(.bottom, 24)
    }
}

private struct CapsuleFilterEmptyState: View {
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(EpochPalette.rose.opacity(0.55))

            Text(message)
                .font(.epochCallout)
                .foregroundStyle(EpochPalette.cocoa)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 52)
    }
}

private struct CapsuleNoSavedCapsulesState: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.open")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(EpochPalette.rose.opacity(0.7))

            Text("No sealed capsules yet")
                .font(.epochCallout.weight(.semibold))
                .foregroundStyle(EpochPalette.cocoa)

            Text("Seal a draft to start your collection.")
                .font(.epochFootnote)
                .foregroundStyle(EpochPalette.cocoa.opacity(0.85))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

#Preview("Library") {
    ContentView()
        .epochPreviewData()
}
