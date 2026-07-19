import CoreLocation
import Foundation
import Observation

struct CapsuleBurialLocation: Equatable {
    let latitude: Double
    let longitude: Double
    let displayName: String

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(coordinate: CLLocationCoordinate2D, displayName: String? = nil) {
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        self.displayName = displayName ?? TimeCapsule.formattedCoordinates(for: coordinate)
    }
}

@MainActor
@Observable
final class CapsuleLocationManager: NSObject {
    private(set) var capturedLocation: CapsuleBurialLocation?
    private(set) var isRequestingLocation = false
    private(set) var errorMessage: String?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    func requestCurrentLocation() {
        errorMessage = nil

        isRequestingLocation = true

        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            errorMessage = "Allow location access to place this capsule here."
            isRequestingLocation = false
        @unknown default:
            errorMessage = "This device reported an unknown location permission state."
            isRequestingLocation = false
        }
    }

    func clearCapturedLocation() {
        capturedLocation = nil
        errorMessage = nil
        isRequestingLocation = false
    }
}

extension CapsuleLocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let authorizationStatus = manager.authorizationStatus

        Task { @MainActor [weak self] in
            guard let self else { return }

            switch authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                self.manager.requestLocation()
            case .denied, .restricted:
                errorMessage = "Allow location access to place this capsule here."
                isRequestingLocation = false
            case .notDetermined:
                break
            @unknown default:
                errorMessage = "This device reported an unknown location permission state."
                isRequestingLocation = false
            }
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.last else {
            Task { @MainActor [weak self] in
                self?.errorMessage = "Unable to capture your current location."
                self?.isRequestingLocation = false
            }
            return
        }

        let coordinate = location.coordinate

        Task { @MainActor [weak self] in
            let capturedLocation = CapsuleBurialLocation(coordinate: coordinate)
            self?.capturedLocation = capturedLocation
            self?.errorMessage = nil
            self?.isRequestingLocation = false
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.errorMessage = "Unable to capture your current location."
            self?.isRequestingLocation = false
        }
    }
}
