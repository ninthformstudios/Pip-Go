import SwiftUI

struct PipGoStatView: View {
    let decision: PipGoAnimationDecision

    var body: some View {
        VStack(spacing: 3) {
            HStack(alignment: .center, spacing: 5) {
                PipGoCharacterView(decision: decision)
                    .frame(width: 58)

                VStack(spacing: 4) {
                    PipGoMeter(label: "HP", value: 0.82, displayValue: "82")
                    PipGoMeter(label: "AP", value: 0.64, displayValue: "64")
                    PipGoMeter(label: "RAD", value: 0.08, displayValue: "08")
                }
                .pipGoPanel(highlighted: true)
            }

            HStack(spacing: 3) {
                statTile("STEPS", "4,812")
                statTile("HEART", "-- BPM")
                statTile("MOVE", "42%")
            }

            Text("SAMPLE DATA · HEALTHKIT NOT CONNECTED")
                .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.warning)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
    }

    private func statTile(_ title: String, _ value: String) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .font(PipGoDesignSystem.terminalFont(6, weight: .bold))
                .foregroundStyle(PipGoDesignSystem.phosphorDim)
            Text(value)
                .font(PipGoDesignSystem.terminalFont(8, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.phosphorBright)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .pipGoPanel()
        .accessibilityElement(children: .combine)
    }
}
