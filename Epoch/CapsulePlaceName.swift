import CoreLocation

/// Looks up a short, human name for a spot, such as "Central Park, New York".
enum CapsulePlaceName {
    /// Nil when offline or nowhere near a named place; callers show
    /// coordinates instead.
    static func lookUp(_ coordinate: CLLocationCoordinate2D) async -> String? {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let placemark = try? await CLGeocoder().reverseGeocodeLocation(location).first
        guard let placemark else { return nil }

        // The street address is left out on purpose: names travel with
        // capsules that are shared with their location.
        let city = placemark.locality ?? placemark.administrativeArea ?? placemark.country
        let parts = [placemark.areasOfInterest?.first ?? placemark.subLocality, city].compactMap(\.self)
        if parts.isEmpty { return placemark.ocean ?? placemark.inlandWater }
        return parts.first == parts.last ? parts.first : parts.joined(separator: ", ")
    }
}
