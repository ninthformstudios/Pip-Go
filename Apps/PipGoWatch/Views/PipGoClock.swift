import SwiftUI
import WatchKit

/// The first screen. The time is the largest element and is recomputed from the current date on every
/// minute tick and on every scene activation, so it is correct the instant the wrist is raised.
struct PipGoClock: View {
    let enter: () -> Void
    let settings: () -> Void
    var open: (PipGoTab) -> Void = { _ in }
    var lastTab: PipGoTab = .stat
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
                            .accessibilityIdentifier("pipgo.clock.settings")
                    }
                    PipGoDivider()
                    Text(tick.date.formatted(.dateTime.hour().minute()))
                        .font(.system(size: 41, weight: .heavy).width(.compressed)).monospacedDigit()
                        .foregroundStyle(PipGoDesignSystem.phosphorBright)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .accessibilityIdentifier("pipgo.clock.time")
                    Text(tick.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()).uppercased())
                        .font(TerminalRole.label.font)
                    PipGoStatusIndicator(name: "POWER", value: battery < 0 ? "—" : "\(Int((battery * 100).rounded()))%")
                    if battery >= 0 { PipGoProgressBar(value: Double(battery)) }
                    // Explicit power on: the boot (phosphor reveal + Enclave logo), then STAT › STATUS.
                    PipGoSelectionRow(title: "Power on", value: "STATUS ›", selected: true, action: enter)
                        .accessibilityIdentifier("pipgo.clock.enter")
                    HStack(spacing: 1) {
                        ForEach(PipGoTab.allCases) { tab in
                            Button { open(tab) } label: {
                                Text(tab.title).font(.system(size: 9, weight: .bold).width(.condensed))
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                    .frame(maxWidth: .infinity, minHeight: 28)
                                    .overlay(Rectangle().stroke(PipGoDesignSystem.rule, lineWidth: 1))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel("Open " + tab.accessibilityTitle)
                            .accessibilityIdentifier("pipgo.clock.open." + tab.title)
                        }
                    }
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
