import SwiftUI

struct PipGoInventoryView: View {
    @State private var selectedTool = "SELECT A TOOL"

    private let tools: [(String, String)] = [
        ("TIMER", "timer"),
        ("STOPWATCH", "stopwatch"),
        ("ALARMS", "alarm"),
        ("WALLET", "wallet.pass")
    ]

    var body: some View {
        VStack(spacing: 4) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 3) {
                ForEach(tools.indices, id: \.self) { index in
                    let tool = tools[index]
                    Button {
                        selectedTool = "\(tool.0) QUEUED"
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: tool.1)
                                .font(.system(size: 10))
                            Text(tool.0)
                                .font(PipGoDesignSystem.terminalFont(7, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .foregroundStyle(PipGoDesignSystem.phosphor)
                        .pipGoPanel(highlighted: selectedTool.hasPrefix(tool.0))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(selectedTool)
                .font(PipGoDesignSystem.terminalFont(7, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.phosphorBright)
                .frame(maxWidth: .infinity)

            Text("UI TEST ONLY · SYSTEM LINKS PENDING DEVICE BUILD")
                .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.warning)
                .multilineTextAlignment(.center)
        }
    }
}
