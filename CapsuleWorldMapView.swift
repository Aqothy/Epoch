import MapKit
import SwiftUI
import UIKit

struct CapsuleWorldMapView: View {
    let capsules: [TimeCapsule]

    private struct CapsuleSheetTarget: Identifiable {
        let capsule: TimeCapsule
        let launchAction: CapsuleDetailLaunchAction

        var id: UUID { capsule.id }
    }

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var selectedLocationGroup: BuriedCapsuleGroup?
    @State private var selectedCapsuleTarget: CapsuleSheetTarget?
    @State private var lockedCapsulePendingConfirmation: TimeCapsule?

    private var buriedCapsules: [TimeCapsule] {
        capsules.filter(\.hasBurialLocation)
    }

    private var buriedCapsuleGroups: [BuriedCapsuleGroup] {
        let groupedCapsules = Dictionary(grouping: buriedCapsules) { capsule in
            BuriedCapsuleGroup.Key(coordinate: capsule.coordinate!)
        }

        return
            groupedCapsules
            .compactMap { key, capsulesAtLocation in
                BuriedCapsuleGroup(key: key, capsules: capsulesAtLocation)
            }
            .sorted { left, right in
                left.primaryCapsule.creationDate > right.primaryCapsule.creationDate
            }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Map(position: $cameraPosition) {
                    ForEach(buriedCapsuleGroups) { group in
                        Annotation(group.pinTitle, coordinate: group.coordinate, anchor: .bottom) {
                            Button {
                                selectedLocationGroup =
                                    selectedLocationGroup?.id == group.id ? nil : group
                            } label: {
                                CapsuleMapPin(
                                    title: group.pinTitle,
                                    count: group.capsules.count,
                                    isSelected: selectedLocationGroup?.id == group.id
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if buriedCapsuleGroups.isEmpty {
                    BuriedCapsulesEmptyState()
                    .padding()
                }
            }
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: buriedCapsuleGroups.map(\.id)) {
                updateCameraPosition()
            }
            .safeAreaInset(edge: .top) {
                CapsuleMapSummaryCard(
                    buriedCount: buriedCapsules.count,
                    locationCount: buriedCapsuleGroups.count
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .safeAreaInset(edge: .bottom) {
                if let selectedLocationGroup {
                    CapsuleMapSelectionPanel(
                        group: selectedLocationGroup,
                        onSelectCapsule: { capsule in
                            handleCapsuleSelection(capsule)
                        },
                        onClose: {
                            self.selectedLocationGroup = nil
                        }
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
            }
            .sheet(item: $selectedCapsuleTarget) { target in
                NavigationStack {
                    CapsuleDetailView(capsule: target.capsule, launchAction: target.launchAction)
                }
                .presentationSizing(.page)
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
        selectedCapsuleTarget = CapsuleSheetTarget(capsule: capsule, launchAction: launchAction)
    }

    private func updateCameraPosition() {
        guard !buriedCapsuleGroups.isEmpty else {
            cameraPosition = .automatic
            return
        }

        let coordinates = buriedCapsuleGroups.map(\.coordinate)
        guard let firstCoordinate = coordinates.first else {
            cameraPosition = .automatic
            return
        }

        guard coordinates.count > 1 else {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: firstCoordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
                )
            )
            return
        }

        let latitudes = coordinates.map(\.latitude)
        let longitudes = coordinates.map(\.longitude)

        let center = CLLocationCoordinate2D(
            latitude: (latitudes.min()! + latitudes.max()!) / 2,
            longitude: (longitudes.min()! + longitudes.max()!) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max(0.08, (latitudes.max()! - latitudes.min()!) * 1.6),
            longitudeDelta: max(0.08, (longitudes.max()! - longitudes.min()!) * 1.6)
        )

        cameraPosition = .region(MKCoordinateRegion(center: center, span: span))
    }
}

private struct BuriedCapsulesEmptyState: View {
    var body: some View {
        VStack(spacing: 18) {
            moleArtwork
            copyBlock
        }
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var moleArtwork: some View {
        Image("mole")
            .resizable()
            .scaledToFit()
            .frame(width: 168, height: 168)
            .shadow(color: Color.black.opacity(0.08), radius: 16, y: 8)
    }

    private var copyBlock: some View {
        VStack(spacing: 10) {
            Text("No Buried Capsules Yet")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(EpochPalette.ink)
                .multilineTextAlignment(.center)

            Text(
                "The mole is still waiting for its first delivery. Create a capsule with a burial location to drop the first pin here."
            )
            .font(.system(.body, design: .rounded))
            .foregroundStyle(EpochPalette.cocoa)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct BuriedCapsuleGroup: Identifiable {
    struct Key: Hashable {
        private static let bucketSizeInMeters: CLLocationDistance = 100

        let xBucket: Int
        let yBucket: Int

        init(coordinate: CLLocationCoordinate2D) {
            let mapPoint = MKMapPoint(coordinate)
            let mapPointsPerBucket =
                Self.bucketSizeInMeters / MKMetersPerMapPointAtLatitude(coordinate.latitude)

            xBucket = Int((mapPoint.x / mapPointsPerBucket).rounded())
            yBucket = Int((mapPoint.y / mapPointsPerBucket).rounded())
        }
    }

    let key: Key
    let coordinate: CLLocationCoordinate2D
    let capsules: [TimeCapsule]

    init?(key: Key, capsules: [TimeCapsule]) {
        guard !capsules.isEmpty else { return nil }

        self.key = key
        self.capsules = capsules.sorted { $0.creationDate > $1.creationDate }

        let coordinates = capsules.compactMap(\.coordinate)
        guard !coordinates.isEmpty else { return nil }

        coordinate = CLLocationCoordinate2D(
            latitude: coordinates.map(\.latitude).reduce(0, +) / Double(coordinates.count),
            longitude: coordinates.map(\.longitude).reduce(0, +) / Double(coordinates.count)
        )
    }

    var id: String {
        "\(key.xBucket):\(key.yBucket)"
    }

    var primaryCapsule: TimeCapsule {
        capsules[0]
    }

    var pinTitle: String {
        capsules.count == 1 ? primaryCapsule.title : "\(capsules.count) Capsules"
    }

    var locationSummary: String {
        primaryCapsule.locationSummary ?? TimeCapsule.formattedCoordinates(for: coordinate)
    }
}

private struct CapsuleMapPin: View {
    let title: String
    let count: Int
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.thinMaterial)
                .clipShape(Capsule())

            Image(systemName: "mappin.circle.fill")
                .font(.title)
                .foregroundStyle(isSelected ? .orange : .red)
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                .overlay(alignment: .topTrailing) {
                    if count > 1 {
                        Text("\(count)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.orange)
                            .clipShape(Capsule())
                            .offset(x: 10, y: -6)
                    }
                }
        }
    }
}

private struct CapsuleMapSelectionPanel: View {
    let group: BuriedCapsuleGroup
    let onSelectCapsule: (TimeCapsule) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        group.capsules.count == 1
                            ? group.primaryCapsule.title : "\(group.capsules.count) Capsules Here"
                    )
                    .font(.headline)

                    Text(group.locationSummary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close map preview")
            }

            CapsuleMapOfflinePreview(group: group)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(group.capsules) { capsule in
                        Button {
                            onSelectCapsule(capsule)
                        } label: {
                            CapsuleMapSelectionRow(capsule: capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 220)
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.08), radius: 20, y: 8)
    }
}

private struct CapsuleMapOfflinePreview: View {
    let group: BuriedCapsuleGroup

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.clear)
                    .overlay {
                        EpochCoralMeshFill()
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .frame(width: 108, height: 108)

                Image(systemName: "location.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Offline Burial Spot")
                    .font(.headline)
                    .foregroundStyle(EpochPalette.ink)

                Text(group.locationSummary)
                    .font(.subheadline)
                    .foregroundStyle(EpochPalette.cocoa)
                    .lineLimit(3)

                Label(
                    group.capsules.count == 1
                        ? "1 capsule pinned here" : "\(group.capsules.count) capsules pinned here",
                    systemImage: "shippingbox.fill"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(EpochPalette.rose)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180, alignment: .leading)
        .padding(.horizontal, 18)
        .background(
            EpochPaperMeshFill()
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CapsuleMapSummaryCard: View {
    let buriedCount: Int
    let locationCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Buried Memories")
                .font(.caption.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(EpochPalette.rose)

            Text("\(buriedCount) capsules across \(locationCount) spots")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.48), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.06), radius: 14, y: 8)
    }
}

private struct CapsuleMapSelectionRow: View {
    let capsule: TimeCapsule

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CapsuleMapRowThumbnail(capsule: capsule)

            VStack(alignment: .leading, spacing: 4) {
                Text(capsule.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                Label(
                    capsule.unlockDate.formatted(date: .abbreviated, time: .omitted),
                    systemImage: "calendar"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(EpochPalette.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(EpochPalette.peach.opacity(0.34), in: Capsule())
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(EpochPalette.cocoa.opacity(0.82))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            EpochPalette.peach.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct CapsuleMapRowThumbnail: View {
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
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.clear)
                        .overlay {
                            EpochCoralMeshFill()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                    Image(systemName: capsule.isOpened ? "shippingbox.fill" : "lock.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(0.96))
                }
            }
        }
        .frame(width: 42, height: 42)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}
