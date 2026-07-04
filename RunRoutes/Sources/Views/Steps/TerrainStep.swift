import SwiftUI

struct TerrainStep: View {
    @Environment(PlannerModel.self) private var planner

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(
                icon: "mountain.2.fill",
                eyebrow: "Step 3 of 3",
                title: "How much climbing?",
                subtitle: "We'll rank routes by how well the elevation fits."
            )

            VStack(spacing: 12) {
                ForEach(TerrainPreference.allCases) { t in
                    TerrainRow(
                        terrain: t,
                        isSelected: planner.terrain == t,
                        onSelect: { planner.terrain = t }
                    )
                }
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 0)
        }
    }
}

private struct TerrainRow: View {
    let terrain: TerrainPreference
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(isSelected ? Color.accentColor.opacity(0.85) : Color.white.opacity(0.06))
                        .frame(width: 48, height: 48)
                    Image(systemName: terrain.iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.7))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(terrain.label)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(terrain.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.55) : .white.opacity(0.1), lineWidth: isSelected ? 1.2 : 0.6)
            )
            .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isSelected)
        }
        .buttonStyle(.plain)
    }
}
