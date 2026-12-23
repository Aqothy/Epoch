import CoreLocation
import Foundation
import Observation

struct CapsuleBurialLocation: Equatable {
    let latitude: Double
    let longitude: Double
    /// Nil until the place name is looked up.
    let displayName: String?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(coordinate: CLLocationCoordinate2D, displayName: String? = nil) {
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        self.displayName = displayName
    }
}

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
        capturedLocation = nil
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

    /// Drops the current request, so a late result can't replace a spot chosen since.
    func cancelRequest() {
        capturedLocation = nil
        errorMessage = nil
        isRequestingLocation = false
    }

    private func handleAuthorizationChange(_ authorizationStatus: CLAuthorizationStatus) {
        // Core Location also reports the status on launch, before anyone asked.
        guard isRequestingLocation else { return }
        switch authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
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

    private func handleLocationUpdate(_ coordinate: CLLocationCoordinate2D) {
        guard isRequestingLocation else { return }
        capturedLocation = CapsuleBurialLocation(coordinate: coordinate)
        errorMessage = nil
        isRequestingLocation = false
    }

    private func handleLocationFailure() {
        guard isRequestingLocation else { return }
        errorMessage = "Unable to capture your current location."
        isRequestingLocation = false
    }
}

extension CapsuleLocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let authorizationStatus = manager.authorizationStatus

        Task { [weak self] in
            await self?.handleAuthorizationChange(authorizationStatus)
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.last else {
            Task { [weak self] in
                await self?.handleLocationFailure()
            }
            return
        }

        let coordinate = location.coordinate

        Task { [weak self] in
            await self?.handleLocationUpdate(coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { [weak self] in
            await self?.handleLocationFailure()
        }
    }
}
