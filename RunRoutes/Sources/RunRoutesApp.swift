import SwiftUI

@main
struct RunRoutesApp: App {
    @State private var planner = PlannerModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(planner)
                .preferredColorScheme(.dark)
                .tint(.accentColor)
        }
    }
}
