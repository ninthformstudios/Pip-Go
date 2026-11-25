import SwiftUI

#if PIPGO_HEALTH
import HealthKit

/// Reads only the type selected by the wearer. Values stay in view memory.
struct HealthReading: View {
    var route = "heart"
    @Environment(\.scenePhase) private var phase
    @State private var store = HKHealthStore()
    @State private var lines: [String] = []
    @State private var busy = false
    @State private var generation = UUID()

    private var actionTitle: String {
        switch route {
        case "workouts": "Read recent workouts"
        case "sleep": "Read last sleep interval"
        case "mind": "Read last mindful session"
        case "noise": "Read last noise sample"
        case "vitals": "Read respiratory rate"
        case "cycle": "Read last cycle entry"
        default: "Read last heart rate"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PipGoSelectionRow(title: busy ? "Reading…" : actionTitle) {
                Task { await refresh() }
            }.disabled(busy)
            ForEach(lines.indices, id: \.self) { index in Text(lines[index]).font(.caption2) }
        }.privacySensitive()
        .onDisappear(perform: clear)
        .onChange(of: phase) { _, next in if next == .background { clear() } }
    }

    private func clear() {
        generation = UUID(); lines = []; busy = false
    }

    @MainActor private func refresh() async {
        guard HKHealthStore.isHealthDataAvailable() else { lines = ["Health data unavailable."]; return }
        let token = UUID()
        generation = token; busy = true; lines = []
        defer { if token == generation { busy = false } }
        do {
            let result: [String]
            switch route {
            case "workouts":
                try await store.requestAuthorization(toShare: [], read: [HKObjectType.workoutType()])
                let query = HKSampleQueryDescriptor(predicates: [.workout()],
                    sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 3)
                result = try await query.result(for: store).map { workout in
                    let minutes = Int((workout.duration / 60).rounded())
                    return "\(minutes) min workout · " + stamp(workout.endDate)
                }
            case "sleep", "mind", "cycle":
                result = try await category()
            case "heart":
                result = try await quantity(.heartRate, unit: .count().unitDivided(by: .minute()), label: "BPM")
            case "noise":
                result = try await quantity(.environmentalAudioExposure, unit: .decibelAWeightedSoundPressureLevel(), label: "dBA")
            case "vitals":
                result = try await quantity(.respiratoryRate, unit: .count().unitDivided(by: .minute()), label: "breaths/min")
            default:
                result = ["This reading is unavailable."]
            }
            guard token == generation else { return }
            lines = result.isEmpty ? ["No readable samples. Check Health sharing and available records."] : result
        } catch {
            if token == generation { lines = ["Could not read Health data. Check Health sharing and try again."] }
        }
    }

    private func stamp(_ date: Date) -> String { date.formatted(date: .abbreviated, time: .shortened) }

    private func quantity(_ id: HKQuantityTypeIdentifier, unit: HKUnit, label: String) async throws -> [String] {
        let type = HKQuantityType(id)
        try await store.requestAuthorization(toShare: [], read: [type])
        let query = HKSampleQueryDescriptor(predicates: [.quantitySample(type: type)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        guard let sample = try await query.result(for: store).first else { return [] }
        return [sample.quantity.doubleValue(for: unit).formatted(.number.precision(.fractionLength(0...1))) + " " + label,
                stamp(sample.endDate)]
    }

    private func category() async throws -> [String] {
        let type = HKCategoryType(route == "sleep" ? .sleepAnalysis : route == "mind" ? .mindfulSession : .menstrualFlow)
        try await store.requestAuthorization(toShare: [], read: [type])
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: type)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        guard let sample = try await query.result(for: store).first else { return [] }
        if route == "cycle" { return ["Menstrual flow entry", stamp(sample.startDate)] }
        let minutes = Int((sample.endDate.timeIntervalSince(sample.startDate) / 60).rounded())
        let label: String
        if route == "mind" { label = "Mindful session" }
        else {
            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .inBed: label = "In bed"
            case .awake: label = "Awake"
            case .asleepDeep: label = "Deep sleep"
            case .asleepCore: label = "Core sleep"
            case .asleepREM: label = "REM sleep"
            case .asleepUnspecified: label = "Asleep"
            default: label = "Sleep interval"
            }
        }
        return ["\(label) · \(minutes) min", stamp(sample.endDate)]
    }
}
#endif
