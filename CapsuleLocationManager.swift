import CoreLocation
import Foundation
import Observation

struct CapsuleBurialLocation: Equatable {
    let latitude: Double
    let longitude: Double
    let displayName: String
}

@MainActor
@Observable
class CapsuleLocationManager: NSObject {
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

        guard CLLocationManager.locationServicesEnabled() else {
            isRequestingLocation = false
            errorMessage = "Location Services are disabled."
            return
        }

        isRequestingLocation = true

        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            isRequestingLocation = false
            errorMessage = "Allow location access to bury this capsule here."
        @unknown default:
            isRequestingLocation = false
            errorMessage = "This device reported an unknown location permission state."
        }
    }

    func clearCapturedLocation() {
        capturedLocation = nil
        errorMessage = nil
        isRequestingLocation = false
    }
}

extension CapsuleLocationManager: @MainActor CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            isRequestingLocation = false
            errorMessage = "Allow location access to bury this capsule here."
        case .notDetermined:
            break
        @unknown default:
            isRequestingLocation = false
            errorMessage = "This device reported an unknown location permission state."
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            isRequestingLocation = false
            errorMessage = "Unable to capture your current location."
            return
        }

        capturedLocation = CapsuleBurialLocation(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            displayName: TimeCapsule.formattedCoordinates(for: location.coordinate)
        )
        errorMessage = nil
        isRequestingLocation = false
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        isRequestingLocation = false
        errorMessage = "Unable to capture your current location."
    }
}
