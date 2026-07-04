import Foundation
import CoreLocation

/// Look up elevation samples along a polyline via the free Open-Elevation
/// API. Batches 100+ points per request and caches by rounded coordinate.
enum ElevationService {

    private static let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
            .appendingPathComponent("RunRoutes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("elev.json")
    }()

    private static var cache: [String: Double] = loadCache()

    /// Sample the polyline every `spacingMeters` and return elevation for
    /// each. Non-blocking on network; returns empty on failure.
    static func sampleElevation(along coordinates: [CLLocationCoordinate2D],
                                spacingMeters: Double = 100.0) async -> [ElevationSample] {
        guard coordinates.count > 1 else { return [] }
        let sampled = sampleCoordinates(coordinates, spacingMeters: spacingMeters)

        // Split into cached vs uncached.
        var cachedByIndex: [Int: Double] = [:]
        var toQueryIndexes: [Int] = []
        var toQueryCoords: [CLLocationCoordinate2D] = []
        for (i, c) in sampled.enumerated() {
            let key = cacheKey(for: c)
            if let cached = cache[key] {
                cachedByIndex[i] = cached
            } else {
                toQueryIndexes.append(i)
                toQueryCoords.append(c)
            }
        }

        var fetched: [Double] = []
        if !toQueryCoords.isEmpty {
            fetched = await postBatch(coords: toQueryCoords)
        }

        // Merge cached + fetched by original index order.
        var out: [ElevationSample] = []
        var runningKm: Double = 0
        var prev: CLLocation?
        var fetchedCursor = 0
        for (i, c) in sampled.enumerated() {
            let cl = CLLocation(latitude: c.latitude, longitude: c.longitude)
            if let p = prev {
                runningKm += cl.distance(from: p) / 1000.0
            }
            prev = cl
            let alt: Double
            if let cached = cachedByIndex[i] {
                alt = cached
            } else if fetchedCursor < fetched.count {
                alt = fetched[fetchedCursor]
                fetchedCursor += 1
                cache[cacheKey(for: c)] = alt
            } else {
                alt = 0
            }
            out.append(ElevationSample(distanceKm: runningKm, altitudeM: alt))
        }
        saveCache()
        return out
    }

    /// Sum only positive deltas between adjacent samples — that's the
    /// standard "total elevation gain" for a route.
    static func totalGain(profile: [ElevationSample]) -> Double {
        guard profile.count > 1 else { return 0 }
        var gain: Double = 0
        for i in 1..<profile.count {
            let d = profile[i].altitudeM - profile[i-1].altitudeM
            if d > 0 { gain += d }
        }
        return gain
    }

    // MARK: - Internals

    private static func sampleCoordinates(_ coords: [CLLocationCoordinate2D],
                                          spacingMeters: Double) -> [CLLocationCoordinate2D] {
        var out: [CLLocationCoordinate2D] = [coords[0]]
        var carry: Double = 0
        for i in 1..<coords.count {
            let a = CLLocation(latitude: coords[i-1].latitude, longitude: coords[i-1].longitude)
            let b = CLLocation(latitude: coords[i].latitude,   longitude: coords[i].longitude)
            let segLen = b.distance(from: a)
            var t = (spacingMeters - carry) / segLen
            while t <= 1.0 {
                let lat = coords[i-1].latitude  + (coords[i].latitude  - coords[i-1].latitude)  * t
                let lon = coords[i-1].longitude + (coords[i].longitude - coords[i-1].longitude) * t
                out.append(CLLocationCoordinate2D(latitude: lat, longitude: lon))
                t += spacingMeters / segLen
            }
            carry = (1.0 - (t - spacingMeters/segLen)) * segLen
        }
        if let last = coords.last, out.last?.latitude != last.latitude { out.append(last) }
        return out
    }

    private static func postBatch(coords: [CLLocationCoordinate2D]) async -> [Double] {
        // Open-Elevation caps at ~500 points; slice if needed.
        let chunks = coords.chunked(into: 400)
        var out: [Double] = []
        for chunk in chunks {
            let payload: [String: Any] = [
                "locations": chunk.map { ["latitude": $0.latitude, "longitude": $0.longitude] }
            ]
            guard let body = try? JSONSerialization.data(withJSONObject: payload) else {
                out.append(contentsOf: Array(repeating: 0.0, count: chunk.count))
                continue
            }
            var req = URLRequest(url: URL(string: "https://api.open-elevation.com/api/v1/lookup")!)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body
            req.timeoutInterval = 15
            do {
                let (data, _) = try await URLSession.shared.data(for: req)
                if let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let results = root["results"] as? [[String: Any]] {
                    out.append(contentsOf: results.map { ($0["elevation"] as? Double) ?? 0 })
                } else {
                    out.append(contentsOf: Array(repeating: 0.0, count: chunk.count))
                }
            } catch {
                out.append(contentsOf: Array(repeating: 0.0, count: chunk.count))
            }
        }
        return out
    }

    private static func cacheKey(for c: CLLocationCoordinate2D) -> String {
        // 4-decimal rounding ≈ 11 m grid — same coord reuses lookup between routes.
        let lat = Int(round(c.latitude  * 10_000))
        let lon = Int(round(c.longitude * 10_000))
        return "\(lat)_\(lon)"
    }

    private static func loadCache() -> [String: Double] {
        guard let data = try? Data(contentsOf: cacheURL) else { return [:] }
        return (try? JSONDecoder().decode([String: Double].self, from: data)) ?? [:]
    }

    private static func saveCache() {
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
