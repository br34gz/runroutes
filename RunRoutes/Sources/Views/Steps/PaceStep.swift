import SwiftUI

struct PaceStep: View {
    @Environment(PlannerModel.self) private var planner
    @State private var distanceText: String = ""
    @State private var hours: Int = 0
    @State private var minutes: Int = 30
    @State private var seconds: Int = 0

    var body: some View {
        VStack(spacing: 28) {
            StepHeader(
                icon: "figure.run",
                eyebrow: "Step 2 of 3",
                title: "Your last run",
                subtitle: "We'll use this to gauge your pace and match today's target distance."
            )

            GlassCard {
                VStack(spacing: 18) {
                    // Distance
                    VStack(spacing: 6) {
                        Text("Distance")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 6) {
                            TextField("5.0", text: $distanceText)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 32, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .tint(Color.accentColor)
                                .onChange(of: distanceText) { _, new in
                                    if let d = Double(new.replacingOccurrences(of: ",", with: ".")) {
                                        planner.lastRunDistanceKm = d
                                    }
                                }
                            Text("km")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(.white.opacity(0.06))
                        )
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    // Time (hours / minutes / seconds pickers)
                    VStack(spacing: 8) {
                        Text("Time")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 0) {
                            TimePickerColumn(range: 0..<10, value: $hours,   label: "h")
                            TimePickerColumn(range: 0..<60, value: $minutes, label: "m")
                            TimePickerColumn(range: 0..<60, value: $seconds, label: "s")
                        }
                        .frame(height: 130)
                    }

                    // Live pace read-back
                    HStack {
                        Text("Your pace:")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.55))
                        Spacer()
                        Text(paceLabel)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .contentTransition(.numericText())
                    }
                }
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 0)
        }
        .onAppear {
            if distanceText.isEmpty && planner.lastRunDistanceKm > 0 {
                distanceText = String(format: "%.1f", planner.lastRunDistanceKm)
            }
            let secs = Int(planner.lastRunDuration)
            hours = secs / 3600
            minutes = (secs % 3600) / 60
            seconds = secs % 60
        }
        .onChange(of: hours)   { _, _ in commitDuration() }
        .onChange(of: minutes) { _, _ in commitDuration() }
        .onChange(of: seconds) { _, _ in commitDuration() }
    }

    private func commitDuration() {
        planner.lastRunDuration = TimeInterval(hours * 3600 + minutes * 60 + seconds)
    }

    private var paceLabel: String {
        let pace = planner.request.paceMinPerKm
        guard pace.isFinite && pace > 0 else { return "—" }
        let m = Int(pace)
        let s = Int((pace - Double(m)) * 60)
        return String(format: "%d:%02d /km", m, s)
    }
}

// MARK: - Time picker column

private struct TimePickerColumn: View {
    let range: Range<Int>
    @Binding var value: Int
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Picker("", selection: $value) {
                ForEach(range, id: \.self) { v in
                    Text(String(format: "%02d", v)).tag(v)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 110)
            .clipped()
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.5))
                .textCase(.uppercase)
        }
        .frame(maxWidth: .infinity)
    }
}
