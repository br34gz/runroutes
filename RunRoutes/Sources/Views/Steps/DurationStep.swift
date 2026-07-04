import SwiftUI

struct DurationStep: View {
    @Environment(PlannerModel.self) private var planner

    private let presets: [Int] = [20, 30, 45, 60]
    private let customRange: [Int] = Array(stride(from: 10, through: 180, by: 5))

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(
                icon: "clock.fill",
                eyebrow: "Step 1 of 3",
                title: "How long today?",
                subtitle: "Pick a target duration and we'll match distance to your pace."
            )

            GlassCard {
                VStack(spacing: 20) {
                    // Preset chips
                    HStack(spacing: 10) {
                        ForEach(presets, id: \.self) { m in
                            PresetChip(
                                label: "\(m) min",
                                isSelected: planner.targetDurationMinutes == m
                            ) {
                                planner.targetDurationMinutes = m
                            }
                        }
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    VStack(spacing: 6) {
                        Text("Custom")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Picker("Duration", selection: Binding(
                            get: { planner.targetDurationMinutes },
                            set: { planner.targetDurationMinutes = $0 }
                        )) {
                            ForEach(customRange, id: \.self) { m in
                                Text("\(m) min").tag(m)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 130)
                        .clipped()
                    }
                }
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 0)
        }
    }
}

// MARK: - Reusable header

struct StepHeader: View {
    let icon: String
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.1), lineWidth: 0.5))
                    .frame(width: 64, height: 64)
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
            }
            Text(eyebrow)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)
                .tracking(1.2)
            Text(title)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
    }
}

// MARK: - Glass card container

struct GlassCard<Content: View>: View {
    var contentPadding: CGFloat = 20
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(contentPadding)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.35), .white.opacity(0.06)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.6
                    )
            )
            .shadow(color: .black.opacity(0.45), radius: 30, y: 14)
    }
}

// MARK: - Preset chip

struct PresetChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? .white : .white.opacity(0.7))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.ultraThinMaterial))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(.white.opacity(isSelected ? 0.25 : 0.12), lineWidth: 0.6)
                )
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isSelected)
    }
}
