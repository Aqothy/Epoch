import CoreLocation
import MapKit
import SwiftUI

struct CapsuleLocationPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSelect: (CapsuleBurialLocation) -> Void

    @State private var cameraPosition: MapCameraPosition
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var placeName: String?

    init(
        initialCoordinate: CLLocationCoordinate2D? = nil,
        onSelect: @escaping (CapsuleBurialLocation) -> Void
    ) {
        self.onSelect = onSelect
        _selectedCoordinate = State(initialValue: initialCoordinate)
        _cameraPosition = State(
            initialValue: initialCoordinate.map {
                .region(
                    MKCoordinateRegion(
                        center: $0, latitudinalMeters: 8_000, longitudinalMeters: 8_000
                    )
                )
            } ?? .automatic
        )
    }

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    if let selectedCoordinate {
                        Annotation(
                            "Capsule spot", coordinate: selectedCoordinate, anchor: .bottom
                        ) {
                            EpochMapPin()
                        }
                    }
                }
                .onTapGesture { tapLocation in
                    guard let coordinate = proxy.convert(tapLocation, from: .local) else {
                        return
                    }
                    EpochHaptics.tap()
                    selectedCoordinate = coordinate
                    placeName = nil
                }
            }
            .task(id: selectedCoordinate.map { [$0.latitude, $0.longitude] }) {
                guard let selectedCoordinate else { return }
                let name = await CapsulePlaceName.lookUp(selectedCoordinate)
                guard !Task.isCancelled else { return }
                placeName = name
            }
            .navigationTitle("Choose a Spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                LocationPickerConfirmationPanel(
                    selectedCoordinate: selectedCoordinate,
                    placeName: placeName,
                    onConfirm: confirmSelection
                )
            }
        }
    }

    private func confirmSelection() {
        guard let selectedCoordinate else { return }
        EpochHaptics.tap()
        onSelect(CapsuleBurialLocation(coordinate: selectedCoordinate, displayName: placeName))
        dismiss()
    }
}

private struct LocationPickerConfirmationPanel: View {
    let selectedCoordinate: CLLocationCoordinate2D?
    let placeName: String?
    let onConfirm: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(
                placeName ?? selectedCoordinate.map(TimeCapsule.formattedCoordinates(for:))
                    ?? "Tap anywhere on the map to drop a pin."
            )
            .font(.epochFootnote)
            .foregroundStyle(EpochPalette.cocoa)

            Button("Plant it here", systemImage: "mappin.and.ellipse", action: onConfirm)
                .buttonStyle(EpochPrimaryButtonStyle())
                .disabled(selectedCoordinate == nil)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }
}

#Preview("Location picker") {
    CapsuleLocationPickerSheet(
        initialCoordinate: CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060)
    ) { _ in }
}
