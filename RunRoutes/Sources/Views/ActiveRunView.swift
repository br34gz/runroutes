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
        self._camera = State(initialValue: .region(route.region))
    }

    var body: some View {
        ZStack {
            Map(position: $camera) {
                MapPolyline(coordinates: route.coordinates)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.35)],
                            startPoint: .top, endPoint: .bottom
                        ),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                    )
                if model.trackPoints.count > 1 {
                    MapPolyline(coordinates: model.trackPoints.map(\.coordinate))
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                }
                UserAnnotation()
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .ignoresSafeArea()

            VStack {
                topHUD
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                Spacer()
                if model.showingOffRouteBanner {
                    offRouteBanner
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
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
