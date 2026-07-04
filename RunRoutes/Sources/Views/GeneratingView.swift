import SwiftUI

struct GeneratingView: View {
    @Environment(PlannerModel.self) private var planner
    @State private var rotation: Double = 0
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 40) {
            Spacer()

            ZStack {
                // Slow orbiting glow
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [Color.accentColor.opacity(0.9), Color.accentColor.opacity(0.05)],
                                startPoint: .top, endPoint: .bottom
                            ),
                            lineWidth: 2
                        )
                        .frame(width: 220 - CGFloat(i * 30), height: 220 - CGFloat(i * 30))
                        .rotationEffect(.degrees(rotation + Double(i * 90)))
                        .opacity(0.85 - Double(i) * 0.25)
                }

                VStack(spacing: 8) {
                    Image(systemName: "figure.run")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: Color.accentColor.opacity(0.7), radius: 20)
                        .scaleEffect(pulse ? 1.05 : 0.95)
                        .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: pulse)
                }
            }
            .onAppear {
                pulse = true
                withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            }

            VStack(spacing: 6) {
                Text("Building your routes")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text(planner.generationStatus.isEmpty ? "Warming up…" : planner.generationStatus)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.3), value: planner.generationStatus)
            }

            Spacer()

            if let err = planner.lastError {
                VStack(spacing: 8) {
                    Text("Something went wrong")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(err)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
        }
        .padding()
    }
}
