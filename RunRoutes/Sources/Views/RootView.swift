import SwiftUI

struct RootView: View {
    @Environment(PlannerModel.self) private var planner

    var body: some View {
        ZStack {
            BackdropGradient()
                .ignoresSafeArea()

            NavigationStack {
                if planner.isGenerating {
                    GeneratingView()
                } else if !planner.routes.isEmpty {
                    RouteOptionsView()
                } else if let err = planner.lastError {
                    GenerationErrorView(message: err)
                } else {
                    SetupFlowView()
                }
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: planner.isGenerating)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: planner.routes.isEmpty)
    }
}

// MARK: - Backdrop gradient

/// Deep-navy → warm ember gradient behind every screen. Sits under the glass.
struct BackdropGradient: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.05, green: 0.06, blue: 0.11),
                Color(red: 0.08, green: 0.06, blue: 0.10),
                Color(red: 0.14, green: 0.06, blue: 0.06),
            ],
            startPoint: .top, endPoint: .bottom
        )
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(Color.accentColor.opacity(0.25))
                .frame(width: 320, height: 320)
                .blur(radius: 100)
                .offset(x: 120, y: -100)
        }
        .overlay(alignment: .bottomLeading) {
            Circle()
                .fill(Color.blue.opacity(0.18))
                .frame(width: 300, height: 300)
                .blur(radius: 120)
                .offset(x: -110, y: 140)
        }
    }
}
