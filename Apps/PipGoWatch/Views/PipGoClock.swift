import SwiftUI
import WatchKit

struct PipGoClock: View {
    let enter: () -> Void
    let settings: () -> Void
    @Environment(\.scenePhase) private var phase
    @State private var battery: Float = -1

    var body: some View {
        TimelineView(.everyMinute) { tick in
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("PIP-GO").font(TerminalRole.header.font)
                        Spacer()
                        Button(action: settings) { Image(systemName: "gearshape").padding(3) }
                            .buttonStyle(.plain).accessibilityLabel("Display and diagnostics")
                    }
                    PipGoDivider()
                    Text(tick.date.formatted(.dateTime.hour().minute()))
                        .font(.system(size: 41, weight: .heavy).width(.compressed)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(tick.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()).uppercased())
                        .font(TerminalRole.label.font)
                    PipGoStatusIndicator(name: "POWER", value: battery < 0 ? "—" : "\(Int((battery * 100).rounded()))%")
                    if battery >= 0 { PipGoProgressBar(value: Double(battery)) }
                    PipGoSelectionRow(title: "Enter terminal", value: "›", selected: true, action: enter)
                }
            }
            .onChange(of: tick.date, initial: true) { _, _ in readPower() }
            .onChange(of: phase) { _, _ in readPower() }
        }.onDisappear { WKInterfaceDevice.current().isBatteryMonitoringEnabled = false }
    }

    private func readPower() {
        let watch = WKInterfaceDevice.current()
        watch.isBatteryMonitoringEnabled = phase == .active
        battery = phase == .active ? watch.batteryLevel : -1
    }
}
