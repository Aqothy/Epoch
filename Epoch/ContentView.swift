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
            Tab("Capsules", systemImage: "gift", value: .capsules) {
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
    case unopened = "Waiting"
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
    @State private var capsulePendingDeletion: TimeCapsule?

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

    private var nextCapsule: TimeCapsule? {
        unopenedCapsules.min { $0.unlockDate < $1.unlockDate }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                EpochMeshBackground()
                    .ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 36) {
                        LibraryHeader(
                            sealedCount: unopenedCapsules.count,
                            hasSavedCapsules: !savedCapsules.isEmpty
                        )

                        if capsules.isEmpty {
                            CapsuleEmptyState(onCreateCapsule: onCreateCapsule)
                        } else {
                            if let nextCapsule {
                                NextCapsuleHero(capsule: nextCapsule) {
                                    handleCapsuleSelection(nextCapsule)
                                }
                            }

                            if !draftCapsules.isEmpty {
                                CapsuleDraftShelf(
                                    capsules: draftCapsules,
                                    onEditDraft: onEditDraft,
                                    onDelete: { capsulePendingDeletion = $0 }
                                )
                            }

                            if savedCapsules.isEmpty {
                                CapsuleNoSavedCapsulesState()
                            } else {
                                VStack(spacing: 24) {
                                    CapsuleFilterTabs(
                                        selection: $selectedFilter,
                                        sealedCount: unopenedCapsules.count,
                                        openedCount: openedCapsules.count
                                    )

                                    if filteredCapsules.isEmpty {
                                        CapsuleFilterEmptyState(
                                            message: selectedFilter == .unopened
                                                ? "Nothing waiting right now — seal something new!"
                                                : "No capsule has come home yet."
                                        )
                                    } else {
                                        CapsuleCollage(
                                            capsules: filteredCapsules,
                                            onSelect: handleCapsuleSelection,
                                            onDelete: { capsulePendingDeletion = $0 }
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .frame(maxWidth: 1100)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 48)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("About Epoch", systemImage: "info.circle") {
                        Link(destination: EpochLinks.privacyPolicy) {
                            Label("Privacy Policy", systemImage: "hand.raised")
                        }
                        Link(destination: EpochLinks.support) {
                            Label("Help & Support", systemImage: "questionmark.circle")
                        }
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button("Create a capsule", systemImage: "plus", action: onCreateCapsule)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $selectedCapsuleTarget) { selectedCapsuleTarget in
                CapsuleDetailView(
                    capsule: selectedCapsuleTarget.capsule,
                    launchAction: selectedCapsuleTarget.launchAction
                )
            }
            .capsuleDeletion(capsule: $capsulePendingDeletion)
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

private struct LibraryHeader: View {
    let sealedCount: Int
    /// Before anything is sealed, the empty states below speak for the library.
    let hasSavedCapsules: Bool

    private var summary: String {
        switch sealedCount {
        case 0: "Every memory has come home. Time to seal a new one."
        case 1: "One memory is on its way back to you."
        default: "\(sealedCount) memories are on their way back to you."
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            EpochEyebrow(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))

            Text("Epoch")
                .font(.epochDisplay(.largeTitle))
                .foregroundStyle(EpochPalette.ink)

            if hasSavedCapsules {
                Text(summary)
                    .font(.epochWhisper)
                    .foregroundStyle(EpochPalette.cocoa)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct NextCapsuleHero: View {
    let capsule: TimeCapsule
    let onSelect: () -> Void

    private var isReady: Bool { capsule.isDateUnlocked }

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    EpochEyebrow(
                        isReady ? "Ready to open" : "Next to return",
                        tint: EpochPalette.rose
                    )

                    Group {
                        if isReady {
                            Text("Today's the day!")
                        } else if capsule.daysUntilUnlock == 0 {
                            Text("Today")
                        } else if capsule.daysUntilUnlock == 1 {
                            Text("Tomorrow")
                        } else {
                            Text("\(capsule.daysUntilUnlock) days")
                        }
                    }
                    .font(.epochDisplay(.largeTitle))
                    .foregroundStyle(EpochPalette.ink)
                }

                CapsulePolaroidTile(capsule: capsule, showsStatus: false)
                    .frame(maxWidth: 320)
                    .rotationEffect(.degrees(-1.6))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(CapsulePressStyle())
    }
}

private struct CapsuleCoverPlate: View {
    let capsule: TimeCapsule

    var body: some View {
        Color.clear
            .overlay {
                CapsuleCoverThumbnail(capsule: capsule) {
                    EpochPaperCanvasFill()
                        .overlay {
                            Text(String(capsule.displayTitle.prefix(1)).uppercased())
                                .font(.epochDisplay(.largeTitle))
                                .foregroundStyle(EpochPalette.rose.opacity(0.65))
                                .accessibilityHidden(true)
                        }
                }
                .temporalVeil(progress: capsule.developmentProgress)
            }
    }
}

private struct CapsuleFilterTabs: View {
    @Binding var selection: CapsuleFilter
    let sealedCount: Int
    let openedCount: Int

    var body: some View {
        HStack(spacing: 28) {
            ForEach(CapsuleFilter.allCases, id: \.self) { filter in
                let isSelected = selection == filter
                let count = filter == .unopened ? sealedCount : openedCount

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        selection = filter
                    }
                } label: {
                    VStack(spacing: 7) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(filter.rawValue)
                                .font(.epochSectionTitle)
                                .foregroundStyle(
                                    isSelected ? EpochPalette.ink : EpochPalette.cocoa)

                            Text("\(count)")
                                .font(.epochCaption)
                                .foregroundStyle(EpochPalette.cocoa.opacity(0.75))
                        }

                        Capsule()
                            .fill(isSelected ? EpochPalette.rose : .clear)
                            .frame(width: 30, height: 3)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct CapsuleCollage: View {
    let capsules: [TimeCapsule]
    let onSelect: (TimeCapsule) -> Void
    let onDelete: (TimeCapsule) -> Void

    @State private var availableWidth: CGFloat = 0

    private let columnSpacing: CGFloat = 20

    private var columnCount: Int {
        guard availableWidth > 0 else { return 2 }
        return min(4, max(2, Int(availableWidth / 215)))
    }

    private var columnWidth: CGFloat? {
        guard availableWidth > 0 else { return nil }
        let totalSpacing = columnSpacing * CGFloat(columnCount - 1)
        return max(0, (availableWidth - totalSpacing) / CGFloat(columnCount))
    }

    private var columns: [[TimeCapsule]] {
        var result: [[TimeCapsule]] = Array(repeating: [], count: columnCount)
        for (index, capsule) in capsules.enumerated() {
            result[index % columnCount].append(capsule)
        }
        return result
    }

    var body: some View {
        HStack(alignment: .top, spacing: columnSpacing) {
            ForEach(columns.indices, id: \.self) { columnIndex in
                LazyVStack(spacing: 28) {
                    ForEach(columns[columnIndex]) { capsule in
                        Button {
                            onSelect(capsule)
                        } label: {
                            CapsulePolaroidTile(capsule: capsule)
                        }
                        .buttonStyle(CapsulePressStyle())
                        .contextMenu {
                            Button("Delete capsule", systemImage: "trash", role: .destructive) {
                                onDelete(capsule)
                            }
                        }
                    }
                }
                .padding(.top, columnIndex.isMultiple(of: 2) ? 0 : 30)
                .frame(width: columnWidth)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            availableWidth = newWidth
        }
    }
}

private struct CapsulePolaroidTile: View {
    let capsule: TimeCapsule
    var showsStatus = true

    private var seed: Int {
        capsule.id.uuidString.utf8.reduce(0) { ($0 &* 31) &+ Int($1) } & Int.max
    }

    private var jitterSeed: Double {
        Double(seed % 1000) / 1000.0
    }

    private var rotation: Double {
        (jitterSeed - 0.5) * 4.4
    }

    private var coverAspect: CGFloat {
        let aspects: [CGFloat] = [1.0, 4.0 / 5.0, 5.0 / 4.0]
        return aspects[seed % aspects.count]
    }

    private var tapeTint: Color {
        let tints: [Color] = [
            EpochPalette.peach, EpochPalette.rose.opacity(0.55), EpochPalette.gold.opacity(0.55),
        ]
        return tints[(seed / 7) % tints.count]
    }

    private var statusLine: String {
        if capsule.isOpened { return "Opened" }
        if capsule.isDateUnlocked { return "Ready to open!" }

        let percent = Int((capsule.developmentProgress * 100).rounded())
        let days = capsule.daysUntilUnlock
        if days == 0 { return "Back today!" }
        if days == 1 { return "Back tomorrow · \(percent)%" }
        return "\(days) days · \(percent)%"
    }

    private var statusColor: Color {
        if !capsule.isOpened, capsule.isDateUnlocked { return EpochPalette.rose }
        return EpochPalette.cocoa
    }

    var body: some View {
        VStack(spacing: 10) {
            CapsuleCoverPlate(capsule: capsule)
                .aspectRatio(coverAspect, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(spacing: 3) {
                Text(capsule.displayTitle)
                    .font(.system(.subheadline, design: .serif).italic())
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(1)

                if showsStatus {
                    Text(statusLine)
                        .font(.epochCaption)
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .polaroidChrome()
        .overlay(alignment: .top) {
            WashiTape(tint: tapeTint)
                .rotationEffect(.degrees((jitterSeed - 0.5) * 16))
                .offset(y: -9)
        }
        .rotationEffect(.degrees(rotation))
    }
}

private struct WashiTape: View {
    let tint: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(tint.opacity(0.62))
            .frame(width: 62, height: 17)
            .overlay {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(.white.opacity(0.22))
            }
            .shadow(color: .black.opacity(0.06), radius: 1, y: 1)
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

private struct CapsuleDraftShelf: View {
    let capsules: [TimeCapsule]
    let onEditDraft: (TimeCapsule) -> Void
    let onDelete: (TimeCapsule) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Still gathering")
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                Text("pick up where you left off")
                    .font(.epochWhisper)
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
                        .contextMenu {
                            Button("Delete draft", systemImage: "trash", role: .destructive) {
                                onDelete(capsule)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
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
        guard savedPieceCount > 0 else { return "Empty so far" }
        let noun = savedPieceCount == 1 ? "piece" : "pieces"
        return "\(savedPieceCount) \(noun) gathered"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            CapsuleDraftThumbnail(capsule: capsule)
                .frame(width: 160, height: 112)
                .clipShape(RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: EpochMetrics.tile, style: .continuous)
                        .strokeBorder(
                            EpochPalette.peach.opacity(0.7),
                            style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                        )
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(capsule.displayTitle)
                    .font(.system(.subheadline, design: .serif).weight(.medium))
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(1)

                Text(progressSummary)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
        .frame(width: 160)
    }
}

private struct CapsuleDraftThumbnail: View {
    let capsule: TimeCapsule

    var body: some View {
        CapsuleCoverThumbnail(capsule: capsule, maxPixelSize: 480) {
            EpochPaperMeshFill()
                .overlay {
                    EpochCapsuleArtwork()
                        .padding(18)
                        .opacity(0.9)
                }
        }
    }
}

private struct CapsuleEmptyState: View {
    let onCreateCapsule: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            EpochCapsuleArtwork()
                .frame(width: 180, height: 180)
                .shadow(color: EpochPalette.coral.opacity(0.22), radius: 20, y: 12)

            VStack(spacing: 10) {
                Text("Nothing sealed yet.")
                    .font(.epochDisplay(.title))
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.center)

                Text(
                    "Tuck away a few photos, notes, and voices — future you will be so glad you did."
                )
                .font(.epochWhisper)
                .foregroundStyle(EpochPalette.cocoa)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 420)

            Button("Seal your first capsule", systemImage: "plus", action: onCreateCapsule)
                .buttonStyle(EpochPrimaryButtonStyle())
                .frame(maxWidth: 300)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 32)
        .padding(.bottom, 24)
    }
}

private struct CapsuleFilterEmptyState: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(EpochPalette.gold)

            Text(message)
                .font(.epochWhisper)
                .foregroundStyle(EpochPalette.cocoa)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}

private struct CapsuleNoSavedCapsulesState: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(EpochPalette.gold)

            Text("Seal a draft to start the wait — it's the fun part.")
                .font(.epochWhisper)
                .foregroundStyle(EpochPalette.cocoa)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

#Preview("Library") {
    let container = try! ModelContainer(
        for: TimeCapsule.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    )

    let calendar = Calendar.autoupdatingCurrent
    let sealed = TimeCapsule(
        title: "Summer of 2025",
        creationDate: calendar.date(byAdding: .day, value: -140, to: .now)!,
        unlockDate: calendar.date(byAdding: .day, value: 85, to: .now)!,
        capsuleDescription: "A jar of golden afternoons."
    )
    let sealedFar = TimeCapsule(
        title: "Letters to thirty-year-old me",
        creationDate: calendar.date(byAdding: .day, value: -20, to: .now)!,
        unlockDate: calendar.date(byAdding: .year, value: 3, to: .now)!
    )
    let ready = TimeCapsule(
        title: "Graduation day",
        creationDate: calendar.date(byAdding: .day, value: -300, to: .now)!,
        unlockDate: calendar.date(byAdding: .day, value: -2, to: .now)!
    )
    let opened = TimeCapsule(
        title: "New Year's Eve",
        creationDate: calendar.date(byAdding: .day, value: -400, to: .now)!,
        unlockDate: calendar.date(byAdding: .day, value: -30, to: .now)!,
        isOpened: true
    )
    let draft = TimeCapsule(
        title: "For our tenth anniversary",
        unlockDate: calendar.date(byAdding: .year, value: 1, to: .now)!,
        isDraft: true,
        textNotes: ["Started this one early."]
    )
    container.mainContext.insert(sealed)
    container.mainContext.insert(sealedFar)
    container.mainContext.insert(ready)
    container.mainContext.insert(opened)
    container.mainContext.insert(draft)

    return ContentView()
        .modelContainer(container)
        .preferredColorScheme(.light)
}

#Preview("Collage wall") {
    let calendar = Calendar.autoupdatingCurrent
    let titles = [
        "New Year's Eve", "Road trip mixtape", "First apartment", "Backyard bonfire",
        "Letters from camp", "The big move",
    ]
    let capsules = titles.enumerated().map { index, title in
        TimeCapsule(
            title: title,
            creationDate: calendar.date(byAdding: .day, value: -100 - index * 31, to: .now)!,
            unlockDate: calendar.date(byAdding: .day, value: 40 + index * 90, to: .now)!
        )
    }

    return ZStack {
        EpochMeshBackground()
            .ignoresSafeArea()

        ScrollView {
            CapsuleCollage(capsules: capsules, onSelect: { _ in }, onDelete: { _ in })
                .padding(20)
        }
    }
    .preferredColorScheme(.light)
}
