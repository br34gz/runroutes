import SwiftUI

struct SetupFlowView: View {
    @Environment(PlannerModel.self) private var planner
    @State private var step: Step = .duration

    enum Step: Int, CaseIterable { case duration, pace, terrain }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 20)

            content
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: step)

            Spacer(minLength: 12)

            continueButton
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 12) {
            if step != .duration {
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        step = Step(rawValue: step.rawValue - 1) ?? .duration
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(.ultraThinMaterial))
                }
            }
            ProgressDots(active: step.rawValue, total: Step.allCases.count)
                .frame(maxWidth: .infinity)
            // Reserve space to keep the dots centred.
            Color.clear.frame(width: 40, height: 40)
                .opacity(step == .duration ? 0 : 1)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .duration: DurationStep()
        case .pace:     PaceStep()
        case .terrain:  TerrainStep()
        }
    }

    private var continueButton: some View {
        Button {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                if let next = Step(rawValue: step.rawValue + 1) {
                    step = next
                } else {
                    planner.hasCompletedSetup = true
                    Task { await runGeneration() }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(step == .terrain ? "Find my routes" : "Continue")
                    .font(.body.weight(.semibold))
                Image(systemName: step == .terrain ? "sparkles" : "arrow.right")
                    .font(.body.weight(.semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.accentColor)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(.white.opacity(0.15), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func runGeneration() async {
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
            let start = loc.coordinate
            planner.generationStatus = "Sketching candidate loops…"
            let routes = await RouteGenerator.generate(request: planner.request, start: start) { update in
                planner.generationStatus = update.phase
            }
            if routes.isEmpty {
                planner.lastError = "We couldn't find any routes that fit — try a different duration or terrain, or move somewhere with more streets nearby."
            } else {
                planner.routes = routes
            }
        } catch {
            planner.lastError = error.localizedDescription
        }
    }
}

// MARK: - Progress dots

private struct ProgressDots: View {
    let active: Int
    let total: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { i in
                Capsule()
                    .fill(i == active ? Color.accentColor : Color.white.opacity(0.25))
                    .frame(width: i == active ? 24 : 8, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: active)
            }
        }
    }
}
