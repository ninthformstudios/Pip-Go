import SwiftUI

@MainActor
final class PipGoLifecycleRecorder: ObservableObject {
    @Published private(set) var records: [PipGoLifecycleRecord] = []
    @Published private(set) var launchCount = 0

    let sessionID = UUID()
    let launchedAt = Date()

    private let defaults: UserDefaults
    private let recordsKey = "pipgo.lifecycle.records.v1"
    private let launchCountKey = "pipgo.lifecycle.launchCount.v1"
    private let maximumRecordCount = 80

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.records = Self.loadRecords(from: defaults, key: recordsKey)
        self.launchCount = defaults.integer(forKey: launchCountKey) + 1
        defaults.set(launchCount, forKey: launchCountKey)
        append(.launched, note: "Launch \(launchCount)")
    }

    func handle(_ phase: ScenePhase) {
        switch phase {
        case .active:
            append(.becameActive)
        case .inactive:
            append(.becameInactive)
        case .background:
            append(.enteredBackground)
        @unknown default:
            append(.checkpoint, note: "Unknown scene phase")
        }
    }

    func recordDiagnosticsOpened() {
        append(.openedDiagnostics)
    }

    func checkpoint(note: String = "Manual checkpoint") {
        append(.checkpoint, note: note)
    }

    var latestActiveRecord: PipGoLifecycleRecord? {
        records.last { $0.event == .becameActive || $0.event == .launched }
    }

    private func append(_ event: PipGoLifecycleEvent, note: String? = nil) {
        let record = PipGoLifecycleRecord(
            event: event,
            sessionID: sessionID,
            secondsSinceLaunch: Date().timeIntervalSince(launchedAt),
            note: note
        )
        records.append(record)
        records = Array(records.suffix(maximumRecordCount))
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: recordsKey)
    }

    private static func loadRecords(from defaults: UserDefaults, key: String) -> [PipGoLifecycleRecord] {
        guard
            let data = defaults.data(forKey: key),
            let decoded = try? JSONDecoder().decode([PipGoLifecycleRecord].self, from: data)
        else {
            return []
        }
        return decoded
    }
}
