import SwiftUI

struct PipGoDataView: View {
    private let sampleEvents: [(String, String, String)] = [
        ("09:00", "SYSTEM CHECK", "WORK"),
        ("13:30", "SUPPLY RUN", "PERSONAL"),
        ("18:00", "RECOVERY", "REMINDER")
    ]

    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Text("TODAY")
                    .font(PipGoDesignSystem.terminalFont(8, weight: .bold))
                Spacer()
                Text("3 ITEMS")
                    .font(PipGoDesignSystem.terminalFont(6, weight: .medium))
            }
            .foregroundStyle(PipGoDesignSystem.phosphor)

            ScrollView {
                VStack(spacing: 3) {
                    ForEach(sampleEvents.indices, id: \.self) { index in
                        let event = sampleEvents[index]
                        HStack(spacing: 4) {
                            Text(event.0)
                                .font(PipGoDesignSystem.terminalFont(7, weight: .bold))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(event.1)
                                    .font(PipGoDesignSystem.terminalFont(7, weight: .semibold))
                                Text(event.2)
                                    .font(PipGoDesignSystem.terminalFont(6))
                                    .foregroundStyle(PipGoDesignSystem.phosphorDim)
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(PipGoDesignSystem.phosphorBright)
                        .frame(maxWidth: .infinity)
                        .pipGoPanel()
                    }
                }
            }

            Text("SAMPLE EVENTS · EVENTKIT PERMISSION NOT REQUESTED")
                .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.warning)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}
