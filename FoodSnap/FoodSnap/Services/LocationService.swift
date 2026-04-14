import Foundation
import CoreLocation

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {

    static let shared = LocationService()

    private let manager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation, Error>?

    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var currentLocation: CLLocation?

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        authorizationStatus = manager.authorizationStatus
    }

    // MARK: - Request permission

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    // MARK: - Fetch current location (async/await)

    func fetchCurrentLocation() async throws -> CLLocation {
        if authorizationStatus == .notDetermined {
            requestPermission()
        }
        return try await withCheckedThrowingContinuation { continuation in
            locationContinuation = continuation
            manager.requestLocation()
        }
    }

    // MARK: - Reverse geocode to PostLocationDTO

    func reverseGeocode(_ location: CLLocation) async -> PostLocationDTO {
        let geocoder = CLGeocoder()
        var dto = PostLocationDTO(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let pm = placemarks.first {
                dto.cityName    = pm.locality
                dto.stateName   = pm.administrativeArea
                dto.countryName = pm.country
            }
        } catch {
            print("[LocationService] Reverse geocode failed: \(error)")
        }
        return dto
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            self.currentLocation = loc
            self.locationContinuation?.resume(returning: loc)
            self.locationContinuation = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.locationContinuation?.resume(throwing: error)
            self.locationContinuation = nil
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = manager.authorizationStatus
        }
    }
}
