import SwiftUI
import MapKit

struct ActiveRunView: View {
    let route: RouteOption

    @State private var model: ActiveRunModel
    @State private var camera: MapCameraPosition
    @State private var confirmStop = false
    @Environment(\.dismiss) private var dismiss

    init(route: RouteOption) {
        self.route = route
        self._model = State(initialValue: ActiveRunModel(route: route))
        // Start zoomed to the whole route so the user sees the shape; the
        // first location fix will re-centre on the user tightly.
        self._camera = State(initialValue: .region(route.region))
    }

    @State private var pulseScale: CGFloat = 1

    var body: some View {
        ZStack {
            Map(position: $camera) {
                // Planned route — dimmed white, sits underneath.
                MapPolyline(coordinates: route.coordinates)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.35)],
                            startPoint: .top, endPoint: .bottom
                        ),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                    )
                // Traveled path — accent, thick, on top.
                if model.trackPoints.count > 1 {
                    MapPolyline(coordinates: model.trackPoints.map(\.coordinate))
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                }
                // Custom "You are here" dot — driven by our tracked fixes so
                // it shows immediately once we get our first fix, without
                // waiting on the Map's internal user-location plumbing.
                if let here = model.trackPoints.last?.coordinate {
                    Annotation("", coordinate: here) {
                        HereDot(pulse: pulseScale)
                    }
                }
                // Start marker on the planned route.
                if let start = route.coordinates.first {
                    Annotation("Start", coordinate: start) {
                        Circle()
                            .fill(.white)
                            .overlay(Circle().stroke(.black.opacity(0.4), lineWidth: 1))
                            .frame(width: 12, height: 12)
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .mapControls {
                MapCompass()
            }
            .ignoresSafeArea()
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    pulseScale = 1.7
                }
            }
            .onChange(of: model.trackPoints.count) { old, new in
                // First fix — zoom in so you can actually see yourself.
                // Subsequent fixes — pan without changing zoom so the user
                // can still pinch out to see the whole route if they want.
                followUser(zoomed: old == 0)
            }

            VStack {
                topHUD
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                if model.showingOffRouteBanner {
                    offRouteBanner
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        followUser(zoomed: true)
                    } label: {
                        Image(systemName: "location.fill")
                            .font(.body.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(14)
                            .background(Circle().fill(.ultraThinMaterial))
                            .overlay(Circle().stroke(.white.opacity(0.15), lineWidth: 0.6))
                            .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                bottomControls
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: model.showingOffRouteBanner)
        .alert("Finish run?", isPresented: $confirmStop) {
            Button("Cancel", role: .cancel) { }
            Button("Finish", role: .destructive) {
                model.stop()
                dismiss()
            }
        } message: {
            Text("Your run so far: \(distanceLabel) in \(elapsedLabel).")
        }
    }

    // MARK: - HUD

    private var topHUD: some View {
        HStack(spacing: 12) {
            StatBlock(label: "Time",     value: elapsedLabel, unit: "")
            Divider().frame(height: 44).overlay(.white.opacity(0.15))
            StatBlock(label: "Distance", value: distanceLabel, unit: "km")
            Divider().frame(height: 44).overlay(.white.opacity(0.15))
            StatBlock(label: "Pace",     value: paceLabel, unit: "/km")
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 0.6)
        )
        .shadow(color: .black.opacity(0.5), radius: 24, y: 12)
    }

    private var offRouteBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "location.slash.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text("Off route").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                Text("Head back to the highlighted line.")
                    .font(.caption).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.accentColor.opacity(0.9))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.2), lineWidth: 0.6)
        )
    }

    private var bottomControls: some View {
        HStack(spacing: 12) {
            // Progress ring around the route
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.15), lineWidth: 6)
                    .frame(width: 54, height: 54)
                Circle()
                    .trim(from: 0, to: model.fractionComplete)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .frame(width: 54, height: 54)
                    .rotationEffect(.degrees(-90))
                Text("\(Int(model.fractionComplete * 100))%")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            .animation(.easeOut(duration: 0.4), value: model.fractionComplete)

            Button {
                confirmStop = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "stop.fill")
                    Text("Finish run")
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
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 0.6)
        )
        .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
    }

    // MARK: - Formatting

    /// Auto-follow: pan the camera to the latest fix. `zoomed=true` snaps
    /// to a tight around-you region (used by the recenter button); default
    /// pan preserves the current zoom.
    private func followUser(zoomed: Bool = false) {
        guard let last = model.trackPoints.last?.coordinate else { return }
        if zoomed {
            withAnimation(.easeOut(duration: 0.4)) {
                camera = .region(MKCoordinateRegion(
                    center: last,
                    span: MKCoordinateSpan(latitudeDelta: 0.006, longitudeDelta: 0.006)
                ))
            }
        } else {
            withAnimation(.easeOut(duration: 0.5)) {
                camera = .camera(MapCamera(centerCoordinate: last, distance: 900, heading: 0, pitch: 0))
            }
        }
    }

    private var elapsedLabel: String {
        let s = Int(model.elapsedSeconds)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, sec) }
        return String(format: "%d:%02d", m, sec)
    }

    private var distanceLabel: String {
        String(format: "%.2f", model.distanceMeters / 1000.0)
    }

    private var paceLabel: String {
        guard let p = model.currentPacePerKm else { return "—" }
        let mins = Int(p) / 60
        let secs = Int(p) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

// MARK: - Here-dot (pulsing user annotation)

private struct HereDot: View {
    let pulse: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.accentColor.opacity(0.25))
                .frame(width: 42, height: 42)
                .scaleEffect(pulse)
                .opacity(2 - Double(pulse))
            Circle()
                .fill(Color.accentColor.opacity(0.4))
                .frame(width: 30, height: 30)
            Circle()
                .fill(Color.accentColor)
                .frame(width: 18, height: 18)
                .overlay(Circle().stroke(.white, lineWidth: 3))
                .shadow(color: Color.accentColor.opacity(0.7), radius: 6)
        }
    }
}

// MARK: - Stat block

private struct StatBlock: View {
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
                    .contentTransition(.numericText())
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
