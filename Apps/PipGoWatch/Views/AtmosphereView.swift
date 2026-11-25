import SwiftUI
#if PIPGO_WEATHER
import CoreLocation
import WeatherKit

struct AtmosphereView: View {
    @StateObject private var location = FieldLocation()
    @Environment(\.scenePhase) private var phase
    @State private var weather: CurrentWeather?
    @State private var credit: WeatherAttribution?
    @State private var message = ""
    @State private var waitingForFix = false
    @State private var request: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PipGoSelectionRow(title: "Get current weather") {
                cancel()
                weather = nil; credit = nil; message = ""
                waitingForFix = true
                location.start(compass: false)
            }
            if !message.isEmpty { Text(message).font(.caption2) }
            else if waitingForFix { Text(location.message).font(.caption2) }
            if let weather, let credit {
                Text(weather.temperature.formatted()).font(TerminalRole.value.font)
                Text(weather.condition.description).font(.caption)
                Text(weather.date.formatted(date: .abbreviated, time: .shortened)).font(.caption2)
                Link(destination: credit.legalPageURL) {
                    VStack(alignment: .leading) {
                        AsyncImage(url: credit.combinedMarkLightURL) { image in
                            image.resizable().scaledToFit()
                        } placeholder: { Text("Apple Weather") }
                        .frame(height: 15)
                        Text("Weather data sources").font(.caption2)
                    }
                }
            }
        }
        .onReceive(location.$fix) { fix in
            guard waitingForFix, let fix, abs(fix.timestamp.timeIntervalSinceNow) < 120 else { return }
            waitingForFix = false
            request = Task { await fetch(fix) }
        }
        .onDisappear(perform: cancel)
        .onChange(of: phase) { _, next in if next == .background { cancel() } }
    }

    private func cancel() {
        waitingForFix = false
        location.stop()
        request?.cancel()
        request = nil
    }

    @MainActor private func fetch(_ fix: CLLocation) async {
        message = "Reading weather…"
        do {
            let service = WeatherService.shared
            let result = try await service.weather(for: fix, including: .current)
            let attribution = try await service.attribution
            try Task.checkCancellation()
            weather = result; credit = attribution; message = ""
        } catch {
            guard !Task.isCancelled else { return }
            message = "Weather unavailable. Check the connection and WeatherKit access."
        }
    }
}
#else
struct AtmosphereView: View {
    var body: some View {
        Text("Use Weather from the watch app list. In-app forecasts require a WeatherKit-enabled build.")
            .font(.caption)
    }
}
#endif
