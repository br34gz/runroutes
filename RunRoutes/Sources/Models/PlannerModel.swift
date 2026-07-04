import Foundation
import CoreLocation
import Observation

@Observable
final class PlannerModel {

    // MARK: - Persisted setup inputs

    var targetDurationMinutes: Int {
        didSet { UserDefaults.standard.set(targetDurationMinutes, forKey: "rr.duration") }
    }
    var lastRunDistanceKm: Double {
        didSet { UserDefaults.standard.set(lastRunDistanceKm, forKey: "rr.lastdistance") }
    }
    var lastRunDuration: TimeInterval {
        didSet { UserDefaults.standard.set(lastRunDuration, forKey: "rr.lastduration") }
    }
    var terrain: TerrainPreference {
        didSet { UserDefaults.standard.set(terrain.rawValue, forKey: "rr.terrain") }
    }

    // MARK: - Runtime state

    var routes: [RouteOption] = []
    var isGenerating = false
    var generationStatus: String = ""
    var lastError: String?
    var selectedRoute: RouteOption?

    var request: RunRequest {
        RunRequest(
            targetDurationMinutes: targetDurationMinutes,
            lastRunDistanceKm: lastRunDistanceKm,
            lastRunDuration: lastRunDuration,
            terrain: terrain
        )
    }

    /// True when the user has completed the setup wizard at least once — we
    /// use this to decide whether to jump straight to Generate on next launch.
    var hasCompletedSetup: Bool {
        get { UserDefaults.standard.bool(forKey: "rr.setup_done") }
        set { UserDefaults.standard.set(newValue, forKey: "rr.setup_done") }
    }

    init() {
        let d = UserDefaults.standard
        self.targetDurationMinutes = d.object(forKey: "rr.duration") as? Int ?? 30
        self.lastRunDistanceKm     = d.object(forKey: "rr.lastdistance") as? Double ?? 5.0
        self.lastRunDuration       = d.object(forKey: "rr.lastduration") as? TimeInterval ?? 30 * 60
        let terrainRaw             = d.string(forKey: "rr.terrain") ?? TerrainPreference.rolling.rawValue
        self.terrain               = TerrainPreference(rawValue: terrainRaw) ?? .rolling
    }
}
