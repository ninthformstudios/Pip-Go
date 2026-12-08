import EventKit
import MapKit
import SwiftUI

/// Search on the watch, let the wearer disambiguate, then give Apple Maps the map item.
struct AppleMapsDestination: View {
    var onSelect: ((MKMapItem) -> Void)? = nil
    var region: MKCoordinateRegion? = nil
    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var message = ""
    @State private var requestID = UUID()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                TextField("Place or address", text: $query)
                Button("Find destination") { search() }
                    .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Text(message).font(.caption2)
                ForEach(results.indices, id: \.self) { index in
                    let item = results[index]
                    Button {
                        if let onSelect { onSelect(item) } else { launch(item) }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.name ?? "Destination")
                            Text(item.placemark.title ?? "").font(.caption2)
                        }
                    }
                }
            }
        }.onChange(of: query) { _, _ in
            requestID = UUID(); results = []; message = ""
        }
    }

    private func search() {
        let token = UUID()
        requestID = token
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let region { request.region = region }
        results = []; message = "Searching…"
        Task { @MainActor in
            do {
                let response = try await MKLocalSearch(request: request).start()
                guard requestID == token else { return }
                results = Array(response.mapItems.prefix(8))
                message = results.isEmpty ? "No places found" : (onSelect == nil ? "Tap for walking directions" : "Select a map marker")
            } catch {
                if requestID == token { message = "Search unavailable. Check the connection or try another address." }
            }
        }
    }

    private func launch(_ item: MKMapItem) {
        let options = [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking]
        if !item.openInMaps(launchOptions: options) { message = "Apple Maps could not open." }
    }
}

struct WatchAgenda: View {
    let reminders: Bool
    @State private var store = EKEventStore()
    @State private var lines: [String] = []
    @State private var status = "Loading…"
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(reminders ? "REMINDERS" : "AGENDA · 7 DAYS").bold()
                Text(status).font(.caption2)
                ForEach(lines.indices, id: \.self) { i in Text(lines[i]) }
            }
        }.task(id: phase) { if phase == .active { await refresh() } }
    }

    @MainActor private func refresh() async {
        lines = []
        do {
            let granted: Bool
            if reminders { granted = try await store.requestFullAccessToReminders() }
            else { granted = try await store.requestFullAccessToEvents() }
            guard !Task.isCancelled else { return }
            guard granted else { status = "Access is off. Allow PIP-GO in the watch's Settings › Privacy & Security."; return }
            store.reset()          // a store made before access was granted can return nothing until reset
            if reminders {
                let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
                let items: [EKReminder] = await withCheckedContinuation { continuation in
                    store.fetchReminders(matching: predicate) { continuation.resume(returning: $0 ?? []) }
                }
                guard !Task.isCancelled else { return }
                lines = items.sorted { ($0.dueDateComponents?.date ?? .distantFuture) < ($1.dueDateComponents?.date ?? .distantFuture) }
                    .prefix(20).map { $0.title ?? "Untitled reminder" }
            } else {
                let now = Date.now
                let end = Calendar.current.date(byAdding: .day, value: 7, to: now)!
                let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
                lines = store.events(matching: predicate).sorted { $0.startDate < $1.startDate }.prefix(20).map {
                    let date = $0.startDate.formatted(date: .abbreviated, time: $0.isAllDay ? .omitted : .shortened)
                    return date + " · " + ($0.title ?? "Untitled event")
                }
            }
            status = lines.isEmpty ? "No items" : "\(lines.count) shown"
        } catch { status = "Unavailable. Check Calendar or Reminders permissions." }
    }
}
