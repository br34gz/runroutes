import Foundation
import CoreLocation

/// Wraps CLLocationManager into an async-friendly single-shot fetcher for the
/// "starting coordinate" query, plus continuous authorization status tracking.
final class LocationService: NSObject, CLLocationManagerDelegate {

    static let shared = LocationService()

    private let manager = CLLocationManager()
    private var oneShotContinuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.delegate = self
    }

    /// Current authorization status.
    var authorizationStatus: CLAuthorizationStatus { manager.authorizationStatus }

    /// Ask for when-in-use authorization if we haven't already. Idempotent.
    func requestWhenInUse() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    /// Ask the OS for a single, fresh location fix.
    func currentLocation() async throws -> CLLocation {
        // If we already have a recent fix, return it.
        if let cached = manager.location, cached.timestamp.timeIntervalSinceNow > -30 {
            return cached
        }
        return try await withCheckedThrowingContinuation { cont in
            self.oneShotContinuation = cont
            manager.startUpdatingLocation()
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last {
            manager.stopUpdatingLocation()
            oneShotContinuation?.resume(returning: loc)
            oneShotContinuation = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        manager.stopUpdatingLocation()
        oneShotContinuation?.resume(throwing: error)
        oneShotContinuation = nil
    }
}
