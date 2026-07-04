# RunRoutes

Generates three personalised loop-route options for a run based on how long you want to be out, your current pace, and how much climbing you want. iOS 26, SwiftUI, Liquid Glass.

## What it does

1. Answer three quick questions: **duration**, **your most recent run** (for pace), and **terrain** (flat / rolling / hilly).
2. RunRoutes fans out candidate loops around your location, requests walking directions for each, samples elevation along every route, and picks the three that fit your target distance and terrain profile best.
3. Each route surfaces as a card with a mini map, distance, estimated time at your pace, and total climb.
4. Tap through for a full map, elevation profile chart, and a Start button (live tracking lands in v1.1).

## Install

Public repo, unsigned IPA — sideload via **LiveContainer**, **TrollStore**, **AltStore**, or **Sideloadly**. Grab the latest from [Releases](../../releases/latest).

Requires iOS 26 or later.

## Architecture

- SwiftUI, iOS 26 deployment target
- `@Observable` `PlannerModel` coordinates the three wizard steps, generation state, and results
- **Route engine**: `RouteGenerator` fans out three-waypoint loops at 6 rotating bearings around the start; requests each leg via `MKDirections` (`.walking` transport); scores by distance-fit + terrain-fit + geographic diversity; returns the top three
- **Elevation**: [Open-Elevation](https://open-elevation.com/) — sampled every ~100 m along each polyline, cached by rounded coordinate (routes near each other reuse lookups)
- **Persistence**: `UserDefaults` for wizard inputs so returning users skip retyping
- **Location**: `CoreLocation` when-in-use only

## Known limits

- Routes follow pedestrian directions — may include stairs / paths poorly suited to running
- Distance accuracy ±15%
- Generation takes 5–15 s (MKDirections is rate-limited to ~1/sec; six candidate loops sequentially)
- Open-Elevation is a free community service; slow or unavailable elevation falls back to no-terrain-score routes

## Roadmap

- **v1.1**: live tracking, off-route alerts, HealthKit import for last-run pre-fill
- **v1.2**: route history, sharing routes, character labelling via reverse-geocoded POIs
- **v1.3**: weather-aware suggestions, audio cues

## License

MIT.
