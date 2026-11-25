import SwiftUI

struct PipGoAdaptiveClock: View {
    let isActive: Bool

    var body: some View {
        Group {
            if isActive {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    clockText(context.date, includesSeconds: true)
                }
            } else {
                TimelineView(.everyMinute) { context in
                    clockText(context.date, includesSeconds: false)
                }
            }
        }
        .accessibilityLabel("Current time")
    }

    private func clockText(_ date: Date, includesSeconds: Bool) -> some View {
        Text(
            includesSeconds
                ? date.formatted(.dateTime.hour().minute().second())
                : date.formatted(.dateTime.hour().minute())
        )
        .font(PipGoDesignSystem.terminalFont(9, weight: .semibold))
        .foregroundStyle(PipGoDesignSystem.phosphorBright)
        .monospacedDigit()
    }
}
