import SwiftUI

struct PipGoMeter: View {
    let label: String
    let value: Double
    let displayValue: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack {
                Text(label)
                Spacer(minLength: 2)
                Text(displayValue)
            }
            .font(PipGoDesignSystem.terminalFont(7, weight: .semibold))
            .foregroundStyle(PipGoDesignSystem.phosphor)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(PipGoDesignSystem.phosphorDim.opacity(0.35))
                    Rectangle()
                        .fill(PipGoDesignSystem.phosphor)
                        .frame(width: proxy.size.width * min(max(value, 0), 1))
                }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(displayValue)")
    }
}
