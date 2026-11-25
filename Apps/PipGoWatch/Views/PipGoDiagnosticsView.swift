import SwiftUI
import WatchKit

struct PipGoDiagnosticsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var recorder: PipGoLifecycleRecorder

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("FRONTMOST TEST")
                        .font(PipGoDesignSystem.terminalFont(9, weight: .bold))
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close diagnostics")
                }
                .foregroundStyle(PipGoDesignSystem.phosphorBright)

                statusPanel
                procedurePanel

                Button("MARK WRIST-RAISE CHECK") {
                    recorder.checkpoint(note: "Manual wrist-raise observation")
                }
                .font(PipGoDesignSystem.terminalFont(7, weight: .bold))
                .buttonStyle(.bordered)
                .tint(PipGoDesignSystem.phosphor)

                Text("RECENT LIFECYCLE EVENTS")
                    .font(PipGoDesignSystem.terminalFont(7, weight: .bold))
                    .foregroundStyle(PipGoDesignSystem.phosphor)

                ForEach(recorder.records.suffix(12).reversed()) { record in
                    VStack(alignment: .leading, spacing: 1) {
                        HStack {
                            Text(record.event.rawValue.uppercased())
                            Spacer(minLength: 2)
                            Text(record.timestamp, format: .dateTime.hour().minute().second())
                        }
                        .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
                        if let note = record.note {
                            Text(note)
                                .font(PipGoDesignSystem.terminalFont(6))
                                .foregroundStyle(PipGoDesignSystem.phosphorDim)
                        }
                    }
                    .foregroundStyle(PipGoDesignSystem.phosphorBright)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pipGoPanel()
                }

                Text("This log records app lifecycle changes, not proof that watchOS kept the app frontmost. Record observations separately after each physical-watch test.")
                    .font(PipGoDesignSystem.terminalFont(6))
                    .foregroundStyle(PipGoDesignSystem.warning)
            }
            .padding(.horizontal, 3)
        }
        .background(PipGoDesignSystem.screen)
    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 2) {
            field("DEVICE", value: WKInterfaceDevice.current().model)
            field("WATCHOS", value: WKInterfaceDevice.current().systemVersion)
            field("LAUNCH", value: String(recorder.launchCount))
            field("SESSION", value: String(recorder.sessionID.uuidString.prefix(8)))
            if let latest = recorder.latestActiveRecord {
                field("LAST ACTIVE", value: latest.timestamp.formatted(.dateTime.hour().minute().second()))
            }
        }
        .pipGoPanel(highlighted: true)
    }

    private var procedurePanel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("DEVICE PROCEDURE")
                .font(PipGoDesignSystem.terminalFont(7, weight: .bold))
            Text("1. Set Return to Clock for PIP-GO to After 1 Hour.")
            Text("2. Open PIP-GO, lower wrist, wait 30 seconds.")
            Text("3. Repeat after several minutes and one hour.")
            Text("4. Test Crown, Wallet, and a notification separately.")
        }
        .font(PipGoDesignSystem.terminalFont(6))
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .pipGoPanel()
    }

    private func field(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer(minLength: 2)
            Text(value)
        }
        .font(PipGoDesignSystem.terminalFont(7, weight: .semibold))
        .foregroundStyle(PipGoDesignSystem.phosphorBright)
    }
}
