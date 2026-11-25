import SwiftUI

struct UtilityModuleView: View {
    let route: String

    @ViewBuilder var body: some View {
        switch route {
        case "calculator": FieldCalculatorView()
        case "stopwatch": FieldStopwatchView()
        case "timer": FieldCountdownView()
        case "worldTime": FieldWorldTimeView()
        default: Text("Utility unavailable.")
        }
    }
}

private struct FieldCalculatorView: View {
    @State private var left = ""
    @State private var right = ""
    @State private var operation = ArithmeticOperation.add
    @State private var result = ""
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            PipGoDetailPanel(title: "CALCULATOR") {
                TextField("First number", text: $left)
                HStack(spacing: 1) {
                    ForEach(ArithmeticOperation.allCases, id: \.self) { op in
                        Button(op.rawValue) { operation = op }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .foregroundStyle(operation == op ? PipGoDesignSystem.screen : PipGoDesignSystem.phosphor)
                            .background(operation == op ? PipGoDesignSystem.selection : .clear)
                            .accessibilityAddTraits(operation == op ? .isSelected : [])
                    }
                }
                TextField("Second number", text: $right)
                PipGoSelectionRow(title: "Calculate", value: "=", selected: true) {
                    do {
                        let value = try FieldArithmetic.evaluate(left, operation, right, locale: locale)
                        result = NSDecimalNumber(decimal: value).description(withLocale: locale)
                    } catch { result = error.localizedDescription }
                }
                if !result.isEmpty { Text(result).monospacedDigit() }
            }
        }
        .onChange(of: left) { _, _ in result = "" }
        .onChange(of: right) { _, _ in result = "" }
        .onChange(of: operation) { _, _ in result = "" }
    }
}

private struct FieldStopwatchView: View {
    @AppStorage("pipgo.timer.started") private var started = 0.0
    @AppStorage("pipgo.timer.accumulated") private var accumulated = 0.0
    @AppStorage("pipgo.timer.rope") private var ropeMode = false

    var body: some View {
        ScrollView {
            PipGoDetailPanel(title: "CHRONOMETER") {
                if started == 0 {
                    reading(at: .now)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in reading(at: tick.date) }
                }
                Toggle("Jump-rope session", isOn: $ropeMode).disabled(started != 0)
                PipGoSelectionRow(title: started == 0 ? "Start" : "Stop", selected: true) {
                    if started == 0 {
                        started = Date.now.timeIntervalSince1970
                    } else {
                        accumulated = FieldTime.stopwatch(started: started, accumulated: accumulated, now: .now)
                        started = 0
                    }
                }
                PipGoSelectionRow(title: "Reset") { started = 0; accumulated = 0 }
            }
        }
    }

    private func reading(at date: Date) -> some View {
        Text(FieldTime.duration(FieldTime.stopwatch(started: started, accumulated: accumulated, now: date)))
            .font(TerminalRole.title.font).monospacedDigit()
    }
}

private struct FieldWorldTimeView: View {
    @AppStorage("pipgo.worldTime.zone") private var selected = "Etc/UTC"
    @State private var chooseZone = false
    @State private var filter = ""
    private let zones = TimeZone.knownTimeZoneIdentifiers.sorted()
    private var zone: TimeZone { TimeZone(identifier: selected) ?? .gmt }

    var body: some View {
        ScrollView {
            PipGoDetailPanel(title: "WORLD TIME") {
                TimelineView(.everyMinute) { tick in
                    VStack(alignment: .leading) {
                        Text(FieldTime.worldDate(tick.date, zone: zone, style: .dateTime.hour().minute()))
                            .font(TerminalRole.title.font).monospacedDigit()
                        Text(FieldTime.worldDate(tick.date, zone: zone, style: .dateTime.weekday().month().day()))
                        Text(zone.abbreviation(for: tick.date) ?? zone.identifier)
                            .font(TerminalRole.caption.font)
                    }
                }
                PipGoSelectionRow(title: selected.replacingOccurrences(of: "_", with: " "), value: "›") {
                    filter = ""
                    chooseZone = true
                }.accessibilityHint("Choose a time zone")
            }
        }
        .sheet(isPresented: $chooseZone) {
            ScrollView {
                LazyVStack(alignment: .leading) {
                    TextField("Find city or zone", text: $filter)
                    ForEach(zones.filter {
                        filter.isEmpty || $0.replacingOccurrences(of: "_", with: " ").localizedCaseInsensitiveContains(filter)
                    }, id: \.self) { id in
                        PipGoSelectionRow(title: id.replacingOccurrences(of: "_", with: " "), selected: id == selected) {
                            selected = id
                            chooseZone = false
                        }
                    }
                }
            }
        }
    }
}
