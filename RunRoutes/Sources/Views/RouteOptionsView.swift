import SwiftUI
import MapKit

struct RouteOptionsView: View {
    @Environment(PlannerModel.self) private var planner

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                headerSummary
                    .padding(.horizontal, 20)
                    .padding(.top, 6)

                LazyVStack(spacing: 16) {
                    ForEach(Array(planner.routes.enumerated()), id: \.element.id) { idx, route in
                        NavigationLink {
                            RouteDetailView(route: route)
                        } label: {
                            RouteCard(route: route, index: idx)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)

                Button {
                    planner.routes = []
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.uturn.left")
                        Text("Change my run")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(.ultraThinMaterial))
                    .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Your routes")
        .navigationBarTitleDisplayMode(.large)
    }

    private var headerSummary: some View {
        HStack(spacing: 12) {
            SummaryPill(icon: "clock.fill",      value: "\(planner.targetDurationMinutes) min")
            SummaryPill(icon: "figure.run",      value: paceLabel)
            SummaryPill(icon: planner.terrain.iconName, value: planner.terrain.label)
        }
    }

    private var paceLabel: String {
        let p = planner.request.paceMinPerKm
        let m = Int(p)
        let s = Int((p - Double(m)) * 60)
        return String(format: "%d:%02d/km", m, s)
    }
}

private struct SummaryPill: View {
    let icon: String
    let value: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Capsule().fill(.ultraThinMaterial))
        .overlay(Capsule().stroke(.white.opacity(0.08), lineWidth: 0.5))
    }
}

// MARK: - Route card

private struct RouteCard: View {
    let route: RouteOption
    let index: Int

    @State private var snapshot: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                Group {
                    if let img = snapshot {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        LinearGradient(
                            colors: [Color.white.opacity(0.05), Color.black.opacity(0.3)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .overlay(ProgressView().tint(.white))
                    }
                }
                .frame(height: 190)
                .clipped()
                .overlay(alignment: .bottomLeading) {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.55)],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: 90)
                }

                Text("Option \(index + 1)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Color.accentColor))
                    .padding(14)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text(route.character)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                HStack(spacing: 14) {
                    Stat(icon: "point.topleft.down.to.point.bottomright.filled.curvepath", value: String(format: "%.1f km", route.distanceKm))
                    Stat(icon: "clock",                    value: formatDuration(route.estimatedDuration))
                    Stat(icon: "arrow.up.right",           value: elevationLabel)
                }
            }
            .padding(16)
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 0.6)
        )
        .shadow(color: .black.opacity(0.5), radius: 26, y: 14)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .task { await renderSnapshot() }
    }

    private var elevationLabel: String {
        if let g = route.elevationGainM {
            return String(format: "%.0f m ↑", g)
        }
        return "—"
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let mins = Int((interval / 60).rounded())
        let h = mins / 60
        let m = mins % 60
        if h > 0 { return String(format: "%dh %02dm", h, m) }
        return "\(m) min"
    }

    @MainActor
    private func renderSnapshot() async {
        guard snapshot == nil else { return }
        let opts = MKMapSnapshotter.Options()
        opts.region = route.region
        opts.size = CGSize(width: 500, height: 260)
        opts.showsBuildings = false
        opts.pointOfInterestFilter = .excludingAll
        opts.mapType = .mutedStandard
        opts.traitCollection = UITraitCollection(userInterfaceStyle: .dark)

        let snap = MKMapSnapshotter(options: opts)
        guard let out = try? await snap.start() else { return }

        // Draw polyline over the map image.
        let img = out.image
        let renderer = UIGraphicsImageRenderer(size: img.size)
        let final = renderer.image { ctx in
            img.draw(at: .zero)
            let path = UIBezierPath()
            for (i, coord) in route.coordinates.enumerated() {
                let point = out.point(for: coord)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.lineJoinStyle = .round
            path.lineCapStyle  = .round
            path.lineWidth = 6
            UIColor(red: 1.0, green: 0.42, blue: 0.21, alpha: 0.95).setStroke()
            path.stroke()

            // Start/end marker
            if let start = route.coordinates.first {
                let sp = out.point(for: start)
                let dot = UIBezierPath(ovalIn: CGRect(x: sp.x - 8, y: sp.y - 8, width: 16, height: 16))
                UIColor.white.setFill(); dot.fill()
                UIColor(red: 1.0, green: 0.42, blue: 0.21, alpha: 1.0).setStroke()
                dot.lineWidth = 3; dot.stroke()
            }
        }
        snapshot = final
    }
}

private struct Stat: View {
    let icon: String
    let value: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
    }
}
