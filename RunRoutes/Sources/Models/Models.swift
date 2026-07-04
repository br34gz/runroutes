import Foundation
import CoreLocation
import MapKit

// MARK: - Setup inputs

enum TerrainPreference: String, CaseIterable, Codable, Identifiable {
    case flat, rolling, hilly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .flat:    return "Flat"
        case .rolling: return "Rolling"
        case .hilly:   return "Hilly"
        }
    }

    var subtitle: String {
        switch self {
        case .flat:    return "Under 10 m gain per km"
        case .rolling: return "10 – 25 m gain per km"
        case .hilly:   return "More than 25 m per km"
        }
    }

    var iconName: String {
        switch self {
        case .flat:    return "arrow.left.and.right"
        case .rolling: return "waveform.path"
        case .hilly:   return "mountain.2.fill"
        }
    }

    /// Grams-per-km bounds used for candidate scoring. Nil-open means unbounded.
    var gainRangePerKm: ClosedRange<Double> {
        switch self {
        case .flat:    return 0...10
        case .rolling: return 10...25
        case .hilly:   return 25...500
        }
    }
}

struct RunRequest: Codable, Hashable {
    var targetDurationMinutes: Int
    var lastRunDistanceKm: Double
    var lastRunDuration: TimeInterval
    var terrain: TerrainPreference

    /// Pace derived from the user's most recent run, in minutes per km.
    var paceMinPerKm: Double {
        guard lastRunDistanceKm > 0 else { return 6.0 } // 6 min/km fallback
        return (lastRunDuration / 60.0) / lastRunDistanceKm
    }

    /// Target distance the generator aims for.
    var targetDistanceKm: Double {
        max(0.5, Double(targetDurationMinutes) / max(paceMinPerKm, 0.1))
    }

    static let sample = RunRequest(
        targetDurationMinutes: 30,
        lastRunDistanceKm: 5.0,
        lastRunDuration: 30 * 60,
        terrain: .rolling
    )
}

// MARK: - Route options

struct ElevationSample: Hashable {
    let distanceKm: Double
    let altitudeM: Double
}

struct RouteOption: Identifiable, Hashable {
    let id: UUID
    let coordinates: [CLLocationCoordinate2D]
    let distanceKm: Double
    let estimatedDuration: TimeInterval
    let elevationGainM: Double?
    let elevationProfile: [ElevationSample]
    /// Short human-readable character label — "Park loop", "Neighbourhood circuit" etc.
    let character: String

    var polyline: MKPolyline {
        MKPolyline(coordinates: coordinates, count: coordinates.count)
    }

    var region: MKCoordinateRegion {
        MKCoordinateRegion(polyline.boundingMapRect).paddedForRoute()
    }

    /// Distance error vs a target — used by the generator to sort candidates.
    func distanceErrorRatio(target: Double) -> Double {
        guard target > 0 else { return .infinity }
        return abs(distanceKm - target) / target
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (a: RouteOption, b: RouteOption) -> Bool { a.id == b.id }
}

extension CLLocationCoordinate2D: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(latitude)
        hasher.combine(longitude)
    }
    public static func == (a: CLLocationCoordinate2D, b: CLLocationCoordinate2D) -> Bool {
        a.latitude == b.latitude && a.longitude == b.longitude
    }
}

extension MKCoordinateRegion {
    /// Adds a bit of padding around a fitted region so the polyline sits inside.
    func paddedForRoute(factor: Double = 1.3) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(
                latitudeDelta: max(0.003, span.latitudeDelta * factor),
                longitudeDelta: max(0.003, span.longitudeDelta * factor)
            )
        )
    }
}
