import CoreLocation
import Foundation

struct CapsuleBurialLocation: Equatable {
    let latitude: Double
    let longitude: Double
    let displayName: String
}

@MainActor
class CapsuleLocationManager: NSObject, ObservableObject {
    @Published private(set) var capturedLocation: CapsuleBurialLocation?
    @Published private(set) var isRequestingLocation = false
    @Published private(set) var errorMessage: String?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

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
        geocoder.cancelGeocode()
        capturedLocation = nil
        errorMessage = nil
        isRequestingLocation = false
    }

    private func resolveLocationName(for location: CLLocation) async -> String {
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                let components = [
                    placemark.locality,
                    placemark.administrativeArea,
                    placemark.country,
                ]
                .compactMap { $0 }
                .filter { !$0.isEmpty }

                if !components.isEmpty {
                    return components.joined(separator: ", ")
                }
            }
        } catch {
            // Fall back to coordinates when reverse geocoding is unavailable.
        }

        return TimeCapsule.formattedCoordinates(for: location.coordinate)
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

        Task {
            let displayName = await resolveLocationName(for: location)
            capturedLocation = CapsuleBurialLocation(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                displayName: displayName
            )
            errorMessage = nil
            isRequestingLocation = false
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        isRequestingLocation = false
        errorMessage = "Unable to capture your current location."
    }
}
