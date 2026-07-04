import SwiftUI
import CoreLocation

/// Terminal state when generation failed. Shows the reason and gives the
/// user two ways forward: retry (same inputs) or reconfigure (back to
/// the wizard). Also links to Settings when location was denied.
struct GenerationErrorView: View {
    let message: String
    @Environment(PlannerModel.self) private var planner

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.1), lineWidth: 0.5))
                    .frame(width: 84, height: 84)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Color.accentColor)
            }

            VStack(spacing: 10) {
                Text("No routes yet")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
            }

            Spacer()

            VStack(spacing: 10) {
                if isLocationDenied {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        primaryButtonLabel(text: "Open Settings", systemImage: "gear")
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    planner.lastError = nil
                    Task { await retry() }
                } label: {
                    primaryButtonLabel(text: "Try again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.plain)

                Button {
                    planner.lastError = nil
                    planner.routes = []
                } label: {
                    Text("Change my run")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(.ultraThinMaterial))
                        .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
    }

    private var isLocationDenied: Bool {
        message.localizedCaseInsensitiveContains("location") &&
            (message.localizedCaseInsensitiveContains("denied") || message.localizedCaseInsensitiveContains("granted"))
    }

    private func primaryButtonLabel(text: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage).font(.body.weight(.semibold))
            Text(text).font(.body.weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Capsule().fill(Color.accentColor))
        .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 0.5))
    }

    private func retry() async {
        planner.routes = []
        planner.lastError = nil
        planner.isGenerating = true
        planner.generationStatus = "Getting your location…"
        defer { planner.isGenerating = false }
        do {
            let status = await LocationService.shared.ensureAuthorization()
            guard status == .authorizedWhenInUse || status == .authorizedAlways else {
                throw LocationService.LocationError.notAuthorized(status)
            }
            let loc = try await LocationService.shared.currentLocation()
            let routes = await RouteGenerator.generate(request: planner.request, start: loc.coordinate) { u in
                planner.generationStatus = u.phase
            }
            if routes.isEmpty {
                planner.lastError = "Still couldn't find any routes here. Try shorter, or move to somewhere with a denser street network."
            } else {
                planner.routes = routes
            }
        } catch {
            planner.lastError = error.localizedDescription
        }
    }
}
