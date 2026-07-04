import Foundation
import CoreLocation
import Observation
import UIKit

/// State + logic for a live run session. Owns its own CLLocationManager
/// (independent of the one-shot LocationService) so it can subscribe to
/// continuous updates with background delivery enabled.
@Observable
final class ActiveRunModel: NSObject, CLLocationManagerDelegate {

    let route: RouteOption

    // Public observable state
    var isRunning: Bool = false
    var startedAt: Date?
    var elapsedSeconds: TimeInterval = 0
    var distanceMeters: Double = 0
    /// Rolling pace over the last ~90 seconds. Nil until we have >= 15s of data.
    var currentPacePerKm: TimeInterval?
    var trackPoints: [CLLocation] = []
    var isOffRoute: Bool = false
    var showingOffRouteBanner: Bool = false

    // Internals
    private let manager = CLLocationManager()
    private var timer: Timer?
    private var offRouteConsecutiveSamples = 0
    private let offRouteMeters: Double = 35
    private let offRouteConsecutiveThreshold = 6      // ~6 sec at 1 fix/sec
    private var recentSegments: [(distance: Double, at: Date)] = []

    init(route: RouteOption) {
        self.route = route
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 5
        manager.activityType = .fitness
        // Background delivery — sideload builds can carry this entitlement.
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
    }

    var distanceRemainingMeters: Double {
        max(0, route.distanceKm * 1000 - distanceMeters)
    }

    var fractionComplete: Double {
        min(1, distanceMeters / max(1, route.distanceKm * 1000))
    }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        startedAt = Date()
        elapsedSeconds = 0
        distanceMeters = 0
        trackPoints = []
        recentSegments = []
        currentPacePerKm = nil
        offRouteConsecutiveSamples = 0
        isOffRoute = false
        isRunning = true

        manager.startUpdatingLocation()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, let s = self.startedAt else { return }
            self.elapsedSeconds = Date().timeIntervalSince(s)
        }
    }

    func stop() {
        UIApplication.shared.isIdleTimerDisabled = false
        manager.stopUpdatingLocation()
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    // MARK: - Delegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for loc in locations where loc.horizontalAccuracy > 0 && loc.horizontalAccuracy < 40 {
            append(loc)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Don't stop — transient errors are common outdoors; the manager retries.
    }

    private func append(_ loc: CLLocation) {
        if let last = trackPoints.last {
            let d = loc.distance(from: last)
            if d < 200 {                // reject teleport jumps
                distanceMeters += d
                recentSegments.append((d, loc.timestamp))
                // Trim rolling window to last 90 seconds.
                let cutoff = loc.timestamp.addingTimeInterval(-90)
                recentSegments.removeAll { $0.at < cutoff }
                let totalRecentM = recentSegments.reduce(0.0) { $0 + $1.distance }
                let totalRecentS = loc.timestamp.timeIntervalSince(recentSegments.first?.at ?? loc.timestamp)
                if totalRecentM > 25 && totalRecentS > 15 {
                    // seconds per km
                    currentPacePerKm = totalRecentS / (totalRecentM / 1000.0)
                } else {
                    currentPacePerKm = nil
                }
            }
        }
        trackPoints.append(loc)

        // Off-route detection.
        let offset = distanceFromPolyline(loc.coordinate)
        if offset > offRouteMeters {
            offRouteConsecutiveSamples += 1
            if offRouteConsecutiveSamples >= offRouteConsecutiveThreshold {
                if !isOffRoute {
                    isOffRoute = true
                    showingOffRouteBanner = true
                }
            }
        } else {
            offRouteConsecutiveSamples = 0
            if isOffRoute {
                isOffRoute = false
                showingOffRouteBanner = false
            }
        }
    }

    /// Metres from a point to the nearest segment of the planned polyline.
    private func distanceFromPolyline(_ c: CLLocationCoordinate2D) -> Double {
        guard route.coordinates.count > 1 else { return .infinity }
        var best: Double = .infinity
        let p = CLLocation(latitude: c.latitude, longitude: c.longitude)
        for i in 1..<route.coordinates.count {
            let a = route.coordinates[i-1]
            let b = route.coordinates[i]
            let closest = closestPointOnSegment(from: c, a: a, b: b)
            let d = p.distance(from: CLLocation(latitude: closest.latitude, longitude: closest.longitude))
            if d < best { best = d }
        }
        return best
    }

    private func closestPointOnSegment(from p: CLLocationCoordinate2D,
                                       a: CLLocationCoordinate2D,
                                       b: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        // Approximate as flat plane at these scales (m-level accuracy is fine).
        let ax = a.longitude, ay = a.latitude
        let bx = b.longitude, by = b.latitude
        let px = p.longitude, py = p.latitude
        let dx = bx - ax, dy = by - ay
        let lenSq = dx*dx + dy*dy
        if lenSq == 0 { return a }
        var t = ((px - ax) * dx + (py - ay) * dy) / lenSq
        t = max(0, min(1, t))
        return CLLocationCoordinate2D(latitude: ay + t*dy, longitude: ax + t*dx)
    }
}
