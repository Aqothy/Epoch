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
        capsules.filter { !$0.isDraft && $0.hasBurialLocation }
    }

    private var buriedCapsuleGroups: [BuriedCapsuleGroup] {
        let keyedCapsules = buriedCapsules.compactMap {
            capsule -> (BuriedCapsuleGroup.Key, TimeCapsule)? in
            guard let coordinate = capsule.coordinate else { return nil }
            return (BuriedCapsuleGroup.Key(coordinate: coordinate), capsule)
        }
        let groupedCapsules = Dictionary(grouping: keyedCapsules, by: \.0)

        return
            groupedCapsules
            .compactMap { key, keyedCapsulesAtLocation in
                BuriedCapsuleGroup(key: key, capsules: keyedCapsulesAtLocation.map(\.1))
            }
            .sorted { left, right in
                left.primaryCapsule.creationDate > right.primaryCapsule.creationDate
            }
    }

    private var buriedCapsuleCoordinates: [CLLocationCoordinate2D] {
        buriedCapsuleGroups.map(\.coordinate)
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
            .lockedCapsuleAlert(capsule: $lockedCapsulePendingConfirmation) { capsule in
                presentCapsule(capsule, launchAction: .forceOpenImmediately)
            }
        }
    }

    private func handleCapsuleSelection(_ capsule: TimeCapsule) {
        EpochHaptics.tap()

        if capsule.isOpened {
            presentCapsule(capsule, launchAction: .none)
        } else if capsule.isDateUnlocked {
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
        cameraPosition = buriedCapsuleCoordinates.cameraPosition
    }
}

private struct BuriedCapsulesEmptyState: View {
    var body: some View {
        VStack(spacing: 16) {
            moleArtwork
            copyBlock
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 32)
        .frame(maxWidth: 360)
        .background(EpochCardSurface())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private var moleArtwork: some View {
        Image("Mole")
            .resizable()
            .scaledToFit()
            .frame(width: 168, height: 168)
            .shadow(color: Color.black.opacity(0.08), radius: 16, y: 8)
    }

    private var copyBlock: some View {
        VStack(spacing: 10) {
            Text("No capsules planted yet")
                .font(.epochTitle)
                .foregroundStyle(EpochPalette.ink)
                .multilineTextAlignment(.center)

            Text(
                "Seal a capsule and it will drop its pin right here."
            )
            .font(.epochBody)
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
        guard let coordinate = coordinates.averageCoordinate else { return nil }

        self.coordinate = coordinate
    }

    var id: String {
        "\(key.xBucket):\(key.yBucket)"
    }

    var primaryCapsule: TimeCapsule {
        capsules[0]
    }

    var pinTitle: String {
        capsules.count == 1 ? primaryCapsule.displayTitle : "\(capsules.count) capsules"
    }

    var locationSummary: String {
        primaryCapsule.locationSummary ?? TimeCapsule.formattedCoordinates(for: coordinate)
    }
}

extension Collection where Element == CLLocationCoordinate2D {
    fileprivate var averageCoordinate: CLLocationCoordinate2D? {
        guard !isEmpty else { return nil }

        let totals = reduce(into: (latitude: 0.0, longitude: 0.0, count: 0)) { totals, coordinate in
            totals.latitude += coordinate.latitude
            totals.longitude += coordinate.longitude
            totals.count += 1
        }

        return CLLocationCoordinate2D(
            latitude: totals.latitude / Double(totals.count),
            longitude: totals.longitude / Double(totals.count)
        )
    }

    fileprivate var cameraPosition: MapCameraPosition {
        guard let first else { return .automatic }

        if count == 1 {
            return .region(
                MKCoordinateRegion(
                    center: first,
                    latitudinalMeters: 8_000,
                    longitudinalMeters: 8_000
                )
            )
        }

        guard let mapRect else { return .automatic }
        return .rect(mapRect)
    }

    private var mapRect: MKMapRect? {
        guard !isEmpty else { return nil }

        return reduce(into: MKMapRect.null) { rect, coordinate in
            let pointRect = MKMapRect(origin: MKMapPoint(coordinate), size: MKMapSize())
            rect = rect.isNull ? pointRect : rect.union(pointRect)
        }
    }
}

private struct CapsuleMapPin: View {
    let title: String
    let count: Int
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.epochCaption)
                .foregroundStyle(EpochPalette.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.thinMaterial, in: .capsule)
                .overlay {
                    Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 5, y: 3)

            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.white, isSelected ? EpochPalette.rose : EpochPalette.coral)
                .scaleEffect(isSelected ? 1.12 : 1)
                .shadow(color: EpochPalette.rose.opacity(0.4), radius: 6, y: 3)
                .overlay(alignment: .topTrailing) {
                    if count > 1 {
                        Text("\(count)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(EpochPalette.rose, in: .capsule)
                            .overlay {
                                Capsule().strokeBorder(.white.opacity(0.8), lineWidth: 1)
                            }
                            .offset(x: 10, y: -6)
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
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
                            ? group.primaryCapsule.displayTitle
                            : "\(group.capsules.count) capsules here"
                    )
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                    Text(group.locationSummary)
                        .font(.epochFootnote)
                        .foregroundStyle(EpochPalette.cocoa)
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
                Text("Pinned location")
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
        HStack(spacing: 12) {
            Image(systemName: "map.fill")
                .font(.epochCallout.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background { EpochCoralMeshFill().clipShape(.circle) }
                .shadow(color: EpochPalette.coral.opacity(0.3), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 2) {
                EpochEyebrow("Planted Memories")

                Text(
                    "\(buriedCount) capsule\(buriedCount == 1 ? "" : "s") across \(locationCount) spot\(locationCount == 1 ? "" : "s")"
                )
                .font(.epochSubheadline.weight(.semibold))
                .foregroundStyle(EpochPalette.ink)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(EpochPalette.peach.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct CapsuleMapSelectionRow: View {
    let capsule: TimeCapsule

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CapsuleMapRowThumbnail(capsule: capsule)

            VStack(alignment: .leading, spacing: 4) {
                Text(capsule.displayTitle)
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
            EpochPalette.peach.opacity(0.12),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

                    Image(systemName: capsule.isSealed ? "lock.circle.fill" : "shippingbox.fill")
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(0.96))
                }
            }
        }
        .blur(radius: capsule.isSealed ? 20 : 0)
        .frame(width: 42, height: 42)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if capsule.isSealed {
                Image(systemName: "lock.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(EpochPalette.cocoa)
                    .padding(4)
                    .background(Color.white, in: Circle())
                    .offset(x: 4, y: -4)
            }
        }
        .onChange(of: capsule.coverImageData) { _, newValue in
            coverImage = newValue.flatMap(UIImage.init(data:))
        }
    }
}

#Preview("World map") {
    let calendar = Calendar.autoupdatingCurrent
    let buried = TimeCapsule(
        title: "Summer of 2025",
        creationDate: calendar.date(byAdding: .day, value: -140, to: .now)!,
        unlockDate: calendar.date(byAdding: .day, value: 85, to: .now)!,
        latitude: 40.7128,
        longitude: -74.0060
    )

    return CapsuleWorldMapView(capsules: [buried])
        .preferredColorScheme(.dark)
}
