import Foundation
import CoreLocation
import MapKit

/// Generates loop-route candidates seeded on a fan of waypoints around the
/// user's start point, requests walking directions for each, scores by
/// distance/terrain/diversity, and returns the top three.
enum RouteGenerator {

    struct ProgressUpdate {
        let phase: String
        let completedFraction: Double
    }

    /// Generate up to 3 route options for a request from a start coordinate.
    /// `onProgress` is called back on the main actor.
    @MainActor
    static func generate(request: RunRequest,
                         start: CLLocationCoordinate2D,
                         onProgress: (ProgressUpdate) -> Void = { _ in }) async -> [RouteOption] {
        let targetKm = request.targetDistanceKm
        onProgress(.init(phase: "Sketching candidate loops…", completedFraction: 0.05))

        // Fudge factor — streets rarely follow bearings exactly, so the raw
        // 'radius = circumference / 2π' underestimates. 0.55 is empirical
        // starting point; tune per city later.
        let seedRadiusMeters = (targetKm * 1000.0 / (2 * .pi)) * 0.55

        // Fan out three-waypoint sets at rotating start bearings.
        let bearingSets = candidateBearingSets(count: 6)
        var candidates: [RouteOption] = []
        let totalCandidates = Double(bearingSets.count)

        for (i, bearings) in bearingSets.enumerated() {
            onProgress(.init(
                phase: "Requesting route \(i+1) of \(bearingSets.count)…",
                completedFraction: 0.05 + (Double(i) / totalCandidates) * 0.55
            ))
            let waypoints = bearings.map { moveCoordinate(start, distanceMeters: seedRadiusMeters, bearingDegrees: $0) }
            if let route = await routeThrough(start: start, waypoints: waypoints) {
                candidates.append(route)
            }
            // Throttle: MKDirections rate-limits about 1/sec sustained.
            try? await Task.sleep(nanoseconds: 800_000_000)
        }

        onProgress(.init(phase: "Reading the hills…", completedFraction: 0.65))

        // Prefer candidates within 25% distance error, but if that leaves
        // fewer than 3 (dense sub-optimal street layout, coastal edge, etc.)
        // widen to whatever we have — user gets some routes rather than none.
        let strict = candidates.filter { $0.distanceErrorRatio(target: targetKm) < 0.25 }
        let byDistance = strict.count >= 3 ? strict : candidates

        // Attach elevation profiles to the top-6 by distance fit, then score.
        let topByDistance = Array(byDistance.sorted { $0.distanceErrorRatio(target: targetKm) < $1.distanceErrorRatio(target: targetKm) }.prefix(6))
        var scored: [(route: RouteOption, score: Double)] = []
        for (i, cand) in topByDistance.enumerated() {
            onProgress(.init(
                phase: "Scoring elevation \(i+1) of \(topByDistance.count)…",
                completedFraction: 0.65 + (Double(i) / Double(max(topByDistance.count, 1))) * 0.25
            ))
            let profile = await ElevationService.sampleElevation(along: cand.coordinates)
            let gain = ElevationService.totalGain(profile: profile)
            let enriched = RouteOption(
                id: cand.id,
                coordinates: cand.coordinates,
                distanceKm: cand.distanceKm,
                estimatedDuration: cand.distanceKm * request.paceMinPerKm * 60,
                elevationGainM: profile.isEmpty ? nil : gain,
                elevationProfile: profile,
                character: cand.character
            )
            scored.append((enriched, score(enriched, target: targetKm, terrain: request.terrain)))
        }

        // Pick top 3 with geographic diversity.
        onProgress(.init(phase: "Picking your three…", completedFraction: 0.95))
        let picked = pickDiverse(scored: scored.sorted { $0.score > $1.score }.map(\.route))
        return picked
    }

    // MARK: - Bearing sets

    private static func candidateBearingSets(count: Int) -> [[Double]] {
        // Each set = 3 waypoints, roughly triangulating the start.
        // Rotate the set by increments to explore different sides.
        let step = 360.0 / Double(count)
        var sets: [[Double]] = []
        for i in 0..<count {
            let base = Double(i) * step
            sets.append([base, base + 120, base + 240])
        }
        return sets
    }

    private static func moveCoordinate(_ c: CLLocationCoordinate2D, distanceMeters d: Double, bearingDegrees b: Double) -> CLLocationCoordinate2D {
        let R = 6_378_137.0
        let bearing = b * .pi / 180
        let lat1 = c.latitude  * .pi / 180
        let lon1 = c.longitude * .pi / 180
        let dR = d / R
        let lat2 = asin(sin(lat1) * cos(dR) + cos(lat1) * sin(dR) * cos(bearing))
        let lon2 = lon1 + atan2(sin(bearing) * sin(dR) * cos(lat1),
                                cos(dR) - sin(lat1) * sin(lat2))
        return CLLocationCoordinate2D(latitude: lat2 * 180 / .pi, longitude: lon2 * 180 / .pi)
    }

    // MARK: - Directions request

    private static func routeThrough(start: CLLocationCoordinate2D, waypoints: [CLLocationCoordinate2D]) async -> RouteOption? {
        var full: [CLLocationCoordinate2D] = [start]
        var totalMeters: Double = 0
        var stops: [CLLocationCoordinate2D] = waypoints + [start]  // close the loop
        var previous = start

        for stop in stops {
            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: previous))
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: stop))
            req.transportType = .walking
            req.requestsAlternateRoutes = false

            do {
                let resp = try await MKDirections(request: req).calculate()
                guard let leg = resp.routes.first else { return nil }
                totalMeters += leg.distance
                let coordCount = leg.polyline.pointCount
                var coords = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: coordCount)
                leg.polyline.getCoordinates(&coords, range: NSRange(location: 0, length: coordCount))
                // Drop the first (duplicate of previous stop) to avoid dupes.
                if !full.isEmpty && coords.first != nil { coords.removeFirst() }
                full.append(contentsOf: coords)
                previous = stop
            } catch {
                return nil
            }
        }
        _ = stops

        return RouteOption(
            id: UUID(),
            coordinates: full,
            distanceKm: totalMeters / 1000.0,
            estimatedDuration: 0,   // filled in later with user pace
            elevationGainM: nil,
            elevationProfile: [],
            character: describeCharacter(distance: totalMeters / 1000.0)
        )
    }

    // MARK: - Scoring + diversity

    private static func score(_ r: RouteOption, target: Double, terrain: TerrainPreference) -> Double {
        // 0..1, higher is better.
        let distFit = 1.0 - min(r.distanceErrorRatio(target: target), 1.0)
        var terrainFit = 0.5
        if let gain = r.elevationGainM {
            let perKm = gain / max(r.distanceKm, 0.1)
            let range = terrain.gainRangePerKm
            if range.contains(perKm) { terrainFit = 1.0 }
            else {
                // Soft edge — closer to range = better.
                let distance = min(abs(perKm - range.lowerBound), abs(perKm - range.upperBound))
                terrainFit = max(0.0, 1.0 - distance / 25.0)
            }
        }
        return 0.6 * distFit + 0.4 * terrainFit
    }

    private static func pickDiverse(scored: [RouteOption]) -> [RouteOption] {
        var picked: [RouteOption] = []
        for r in scored {
            if picked.count >= 3 { break }
            if picked.allSatisfy({ geographicOverlapRatio($0, r) < 0.5 }) {
                picked.append(r)
            }
        }
        // Fallback: if diversity check drops us to <3, top up with the highest-scoring remaining.
        if picked.count < 3 {
            for r in scored where !picked.contains(r) {
                picked.append(r)
                if picked.count >= 3 { break }
            }
        }
        return picked
    }

    /// Cheap overlap heuristic — fraction of coarsely-binned coordinates that
    /// both routes share.
    private static func geographicOverlapRatio(_ a: RouteOption, _ b: RouteOption) -> Double {
        func binned(_ coords: [CLLocationCoordinate2D]) -> Set<String> {
            Set(coords.map { c in
                let lat = Int(round(c.latitude  * 5_000))  // ~22 m grid
                let lon = Int(round(c.longitude * 5_000))
                return "\(lat)_\(lon)"
            })
        }
        let A = binned(a.coordinates)
        let B = binned(b.coordinates)
        guard !A.isEmpty, !B.isEmpty else { return 0 }
        let inter = A.intersection(B).count
        return Double(inter) / Double(min(A.count, B.count))
    }

    private static func describeCharacter(distance: Double) -> String {
        // Placeholder — future work: reverse-geocode the centroid and label
        // by nearby POI ("Park loop by X"), for v1 a distance-shape label.
        switch distance {
        case ..<3.5:   return "Neighbourhood loop"
        case 3.5..<7:  return "Local circuit"
        case 7..<12:   return "Mid-length loop"
        default:       return "Longer explorer"
        }
    }
}
