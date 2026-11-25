import SwiftUI
import CoreMotion

struct ServiceModuleView: View {
    let route: String

    var body: some View {
        ScrollView {
            content.frame(maxWidth: .infinity, alignment: .leading)
        }.foregroundStyle(PipGoDesignSystem.phosphor)
    }

    @ViewBuilder private var content: some View {
        switch route {
        case "recordings": LocalRecordingsView()
        case "contacts": FieldContactsView()
        case "weather": AtmosphereView()
        case "activity": StepReading()
        default:
            #if PIPGO_HEALTH
            HealthReading(route: route).id(route)
            #else
            Text("This build has Health access disabled. Use the watch’s own app for this reading.")
                .font(.caption)
            #endif
        }
    }
}

private struct StepReading: View {
    @State private var sensor: CMPedometer?  // created on tap so opening the screen never prompts
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading) {
            PipGoSelectionRow(title: "Read today's steps", action: read).disabled(busy)
            if !message.isEmpty { Text(message).font(.caption2).privacySensitive() }
        }
    }

    private func read() {
        guard CMPedometer.isStepCountingAvailable() else { message = "Step counter unavailable."; return }
        let now = Date.now
        busy = true
        message = "Reading…"
        let pedometer = sensor ?? CMPedometer()
        sensor = pedometer
        pedometer.queryPedometerData(from: Calendar.current.startOfDay(for: now), to: now) { sample, _ in
            let result = sample.map { "\($0.numberOfSteps) steps · " + $0.endDate.formatted(date: .abbreviated, time: .shortened) }
            DispatchQueue.main.async {
                busy = false
                message = result ?? "No readable step data. Check Motion access."
            }
        }
    }
}
