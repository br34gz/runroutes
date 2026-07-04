import SwiftUI

struct RootView: View {
    @Environment(PlannerModel.self) private var planner
    @State private var showingRoutes = false

    var body: some View {
        ZStack {
            BackdropGradient()
                .ignoresSafeArea()

            NavigationStack {
                if planner.isGenerating {
                    GeneratingView()
                } else if !planner.routes.isEmpty {
                    RouteOptionsView()
                } else {
                    SetupFlowView()
                }
            }
        }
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
