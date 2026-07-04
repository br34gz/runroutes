import SwiftUI
import MapKit
import Charts

struct RouteDetailView: View {
    let route: RouteOption

    @State private var camera: MapCameraPosition
    @State private var showStartConfirmation = false

    init(route: RouteOption) {
        self.route = route
        self._camera = State(initialValue: .region(route.region))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $camera) {
                MapPolyline(coordinates: route.coordinates)
                    .stroke(
                        LinearGradient(
                            colors: [Color.accentColor, Color.accentColor.opacity(0.6)],
                            startPoint: .top, endPoint: .bottom
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                    )
                if let start = route.coordinates.first {
                    Annotation("Start", coordinate: start) {
                        Circle()
                            .fill(.white)
                            .overlay(Circle().stroke(Color.accentColor, lineWidth: 3))
                            .frame(width: 18, height: 18)
                            .shadow(color: .black.opacity(0.5), radius: 4)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
            .ignoresSafeArea()

            VStack(spacing: 12) {
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        HeroStat(label: "Distance",  value: String(format: "%.1f", route.distanceKm), unit: "km")
                        Divider().frame(height: 44).overlay(Color.white.opacity(0.15))
                        HeroStat(label: "Time",      value: heroTimeValue, unit: heroTimeUnit)
                        Divider().frame(height: 44).overlay(Color.white.opacity(0.15))
                        HeroStat(label: "Climbing",  value: heroClimbValue, unit: "m")
                    }
                    if !route.elevationProfile.isEmpty {
                        elevationChart
                    }
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 0.6)
                )
                .shadow(color: .black.opacity(0.5), radius: 30, y: 12)

                Button {
                    showStartConfirmation = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                        Text("Start run")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Capsule().fill(Color.accentColor))
                    .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .navigationTitle(route.character)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Live tracking is coming in v2", isPresented: $showStartConfirmation) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("For now, open your preferred running app and follow the route on the map. Live pace + off-route alerts are on the v2 roadmap.")
        }
    }

    private var elevationChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Elevation profile")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.55))
            Chart(route.elevationProfile, id: \.self) { sample in
                AreaMark(
                    x: .value("km", sample.distanceKm),
                    y: .value("m", sample.altitudeM)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.accentColor.opacity(0.65), Color.accentColor.opacity(0.05)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                LineMark(
                    x: .value("km", sample.distanceKm),
                    y: .value("m", sample.altitudeM)
                )
                .foregroundStyle(Color.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel().foregroundStyle(.white.opacity(0.55))
                    AxisGridLine().foregroundStyle(.white.opacity(0.08))
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                    AxisValueLabel().foregroundStyle(.white.opacity(0.55))
                    AxisGridLine().foregroundStyle(.white.opacity(0.08))
                }
            }
            .frame(height: 80)
        }
    }

    private var heroTimeValue: String {
        let mins = Int((route.estimatedDuration / 60).rounded())
        let h = mins / 60
        let m = mins % 60
        return h > 0 ? String(format: "%d:%02d", h, m) : "\(m)"
    }
    private var heroTimeUnit: String {
        let mins = Int((route.estimatedDuration / 60).rounded())
        return mins >= 60 ? "h:m" : "min"
    }
    private var heroClimbValue: String {
        if let g = route.elevationGainM { return String(format: "%.0f", g) }
        return "—"
    }
}

private struct HeroStat: View {
    let label: String
    let value: String
    let unit: String

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)
                .tracking(0.8)
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(unit)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity)
    }
}
