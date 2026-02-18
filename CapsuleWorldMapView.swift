import MapKit
import SwiftUI

struct CapsuleWorldMapView: View {
    let capsules: [TimeCapsule]

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var selectedCapsule: TimeCapsule?

    private var buriedCapsules: [TimeCapsule] {
        capsules.filter { $0.isLocationLocked && $0.hasBurialLocation }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Map(position: $cameraPosition) {
                    ForEach(buriedCapsules) { capsule in
                        if let coordinate = capsule.coordinate {
                            Annotation(capsule.title, coordinate: coordinate, anchor: .bottom) {
                                Button {
                                    selectedCapsule = capsule
                                } label: {
                                    CapsuleMapPin(
                                        title: capsule.title,
                                        isSelected: selectedCapsule?.id == capsule.id
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if buriedCapsules.isEmpty {
                    ContentUnavailableView(
                        "No Buried Capsules Yet",
                        systemImage: "globe.americas",
                        description: Text(
                            "Turn on digital burying while creating a capsule to drop pins here.")
                    )
                    .padding()
                }
            }
            .navigationTitle("World Map")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: buriedCapsules.map(\.id)) {
                updateCameraPosition()
            }
            .sheet(item: $selectedCapsule) { capsule in
                NavigationStack {
                    CapsuleDetailView(capsule: capsule)
                }
            }
        }
    }

    private func updateCameraPosition() {
        guard !buriedCapsules.isEmpty else {
            cameraPosition = .automatic
            return
        }

        let coordinates = buriedCapsules.compactMap(\.coordinate)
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

private struct CapsuleMapPin: View {
    let title: String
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
        }
    }
}
