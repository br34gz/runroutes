import Foundation
import CoreLocation

/// Wraps CLLocationManager with an async-friendly "wait for authorization,
/// then return a location fix" flow. Correctly waits through the
/// system permission prompt instead of racing it.
final class LocationService: NSObject, CLLocationManagerDelegate {

    static let shared = LocationService()

    private let manager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation, Error>?
    private var authContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.delegate = self
    }

    var authorizationStatus: CLAuthorizationStatus { manager.authorizationStatus }

    /// Ensure the user has granted (or denied) permission. Blocks the async
    /// caller until the delegate callback fires; safe to call repeatedly.
    @discardableResult
    func ensureAuthorization() async -> CLAuthorizationStatus {
        switch manager.authorizationStatus {
        case .notDetermined:
            return await withCheckedContinuation { cont in
                self.authContinuation = cont
                manager.requestWhenInUseAuthorization()
            }
        default:
            return manager.authorizationStatus
        }
    }

    /// Ask the OS for a single, fresh location fix. Requires authorization
    /// to already be granted.
    func currentLocation() async throws -> CLLocation {
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            throw LocationError.notAuthorized(status)
        }
        if let cached = manager.location, cached.timestamp.timeIntervalSinceNow > -30 {
            return cached
        }
        // Time-cap so a broken locationd doesn't hang generation forever.
        return try await withThrowingTaskGroup(of: CLLocation.self) { group in
            group.addTask {
                try await withCheckedThrowingContinuation { cont in
                    self.locationContinuation = cont
                    self.manager.startUpdatingLocation()
                }
            }
            group.addTask {
                try await Task.sleep(nanoseconds: 12_000_000_000)
                throw LocationError.timedOut
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }

    // MARK: - Delegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if let cont = authContinuation {
            authContinuation = nil
            cont.resume(returning: manager.authorizationStatus)
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        manager.stopUpdatingLocation()
        locationContinuation?.resume(returning: loc)
        locationContinuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        manager.stopUpdatingLocation()
        locationContinuation?.resume(throwing: error)
        locationContinuation = nil
    }

    enum LocationError: LocalizedError {
        case notAuthorized(CLAuthorizationStatus)
        case timedOut

        var errorDescription: String? {
            switch self {
            case .notAuthorized(let s):
                switch s {
                case .denied:     return "Location access denied. Enable it in Settings → RunRoutes → Location."
                case .restricted: return "Location access is restricted on this device."
                default:          return "Location access wasn't granted."
                }
            case .timedOut:
                return "Couldn't get a location fix. Move somewhere with a clearer sky and try again."
            }
        }
    }
}
