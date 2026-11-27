import SwiftUI
import WatchKit
import os
#if PIPGO_HEALTH
import HealthKit
#endif

/// Activity rings, the daily meditation check and the stand nudge, as inputs to `PipGoAnimationEngine`.
///
/// * Rings (Health build): `HKActivitySummaryQuery` with live updates. `PipGoRingTracker` turns ring closures
///   into one-shot celebrations, once per ring per day, including rings closed while PIP-GO was not open.
/// * Meditation (all builds): a PIP-GO timer that runs in a mindfulness `WKExtendedRuntimeSession`, so it keeps
///   running with the wrist down and ends with a haptic. Finished sessions are kept locally for the daily check
///   and streak. The Health build also saves them as Mindful Minutes and reads sessions from Apple's Mindfulness app.
@MainActor
final class PipGoWellnessStore: NSObject, ObservableObject {
    private static let log = Logger(subsystem: "pipgo", category: "wellness")
    nonisolated static let trackerKey = "pipgo.rings.tracker.v1"
    nonisolated static let sessionsKey = "pipgo.mindful.sessions.v1"
    nonisolated static let timerKey = "pipgo.meditation.timer.v1"

    @Published private(set) var rings: PipGoRingSnapshot?
    @Published private(set) var ringStatus = ""
    @Published private(set) var mindfulness = PipGoMindfulness(sessions: [])
    @Published private(set) var meditation: PipGoMeditationTimer?
    @Published private(set) var queue = PipGoCelebrationQueue(duration: 8)
    /// Whether Health credited the current hour as a stand hour (nil = unknown, e.g. default build).
    @Published private(set) var stoodThisHour: Bool?

    private let defaults: UserDefaults
    private var tracker: PipGoRingTracker
    private var localSessions: [PipGoMindfulness.Session]
    private var healthSessions: [PipGoMindfulness.Session] = []
    private var runtime: WKExtendedRuntimeSession?
    private var endTask: Task<Void, Never>?
    #if PIPGO_HEALTH
    private let health = HKHealthStore()
    private var summaryQuery: HKActivitySummaryQuery?
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tracker = defaults.data(forKey: Self.trackerKey).flatMap { try? JSONDecoder().decode(PipGoRingTracker.self, from: $0) } ?? PipGoRingTracker()
        localSessions = defaults.data(forKey: Self.sessionsKey).flatMap { try? JSONDecoder().decode([PipGoMindfulness.Session].self, from: $0) } ?? []
        meditation = defaults.data(forKey: Self.timerKey).flatMap { try? JSONDecoder().decode(PipGoMeditationTimer.self, from: $0) }
        super.init()
        rebuildMindfulness()
        checkMeditation()
        if let meditation { scheduleEnd(meditation) }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-celebrate"), i + 1 < args.count, let id = PipGoAnimationID(rawValue: args[i + 1]) {
            queue = PipGoCelebrationQueue(duration: 600)  // long enough to screenshot in tests
            queue.enqueue([id], at: .now)
        }
        if let i = args.firstIndex(of: "-pipgo-meditate"), i + 1 < args.count, let seconds = Double(args[i + 1]) {
            startMeditation(seconds: seconds)
        }
        #endif
    }

    // MARK: Engine inputs

    func celebration(at date: Date) -> PipGoAnimationID? { queue.current(at: date) }
    var isMeditating: Bool { meditation != nil }
    func meditatedRecently(at date: Date) -> Bool { mindfulness.recentlyCompleted(at: date) }
    func standReminderDue(at date: Date) -> Bool {
        PipGoRingTracker.standReminderDue(stoodThisHour: stoodThisHour, snapshot: rings, at: date)
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard phase == .active else { return }
        checkMeditation()
        queue.prune(at: .now)
        #if PIPGO_HEALTH
        Task { await refreshHealth(requesting: false) }
        #endif
    }

    // MARK: Rings

    private func received(_ snapshot: PipGoRingSnapshot, at date: Date = .now) {
        rings = snapshot
        #if PIPGO_HEALTH
        Task { await refreshStandHour() }
        #endif
        let events = tracker.update(with: snapshot, at: date)
        if let data = try? JSONEncoder().encode(tracker) { defaults.set(data, forKey: Self.trackerKey) }
        guard !events.isEmpty else { return }
        Self.log.notice("ring celebrations \(events.map(\.rawValue).joined(separator: ","), privacy: .public)")
        celebrate(events)
    }

    private func celebrate(_ events: [PipGoAnimationID]) {
        queue.prune(at: .now)
        queue.enqueue(events, at: .now)
        WKInterfaceDevice.current().play(.success)
    }

    // MARK: Meditation

    func startMeditation(seconds: TimeInterval) {
        let timer = PipGoMeditationTimer(start: .now, length: seconds)
        meditation = timer
        persistTimer()
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        session.start(at: .now)
        runtime = session
        scheduleEnd(timer)
        WKInterfaceDevice.current().play(.start)
        Self.log.notice("meditation started \(Int(seconds), privacy: .public)s")
    }

    func endMeditation(completed: Bool, at date: Date = .now) {
        guard let timer = meditation else { return }
        meditation = nil
        persistTimer()
        endTask?.cancel(); endTask = nil
        runtime?.invalidate(); runtime = nil
        let end = min(date, timer.end)
        guard completed || end.timeIntervalSince(timer.start) >= 60 else { return }  // under a minute and cancelled: not a session
        let session = PipGoMindfulness.Session(start: timer.start, end: end)
        localSessions = Array((localSessions + [session]).suffix(400))
        if let data = try? JSONEncoder().encode(localSessions) { defaults.set(data, forKey: Self.sessionsKey) }
        rebuildMindfulness()
        celebrate([.meditationComplete])
        WKInterfaceDevice.current().play(.notification)
        #if PIPGO_HEALTH
        Task { await saveMindful(session) }
        #endif
    }

    /// Called on activation and every tick while STATUS is visible.
    func checkMeditation(at date: Date = .now) {
        if let timer = meditation, timer.isFinished(at: date) { endMeditation(completed: true, at: timer.end) }
    }

    /// Ends the session on time even when STATUS is not on screen (the mindfulness runtime session keeps PIP-GO running).
    private func scheduleEnd(_ timer: PipGoMeditationTimer) {
        endTask?.cancel()
        endTask = Task { [weak self] in
            let wait = max(0, timer.end.timeIntervalSinceNow)
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            self?.checkMeditation()
        }
    }

    private func persistTimer() {
        if let meditation, let data = try? JSONEncoder().encode(meditation) { defaults.set(data, forKey: Self.timerKey) }
        else { defaults.removeObject(forKey: Self.timerKey) }
    }

    private func rebuildMindfulness() {
        // Health holds PIP-GO's own saved sessions too; drop local copies that overlap a Health session.
        let merged = healthSessions + localSessions.filter { local in
            !healthSessions.contains { abs($0.start.timeIntervalSince(local.start)) < 30 }
        }
        mindfulness = PipGoMindfulness(sessions: merged)
    }

    // MARK: HealthKit (PIPGO_HEALTH build only)

    #if PIPGO_HEALTH
    func refreshHealth(requesting: Bool) async {
        guard HKHealthStore.isHealthDataAvailable() else { ringStatus = "Health unavailable"; return }
        let mindful = HKCategoryType(.mindfulSession)
        if requesting {
            do {
                try await health.requestAuthorization(toShare: [mindful],
                                                      read: [HKObjectType.activitySummaryType(), mindful, HKCategoryType(.appleStandHour)])
            } catch { ringStatus = "Health access not granted"; return }
        }
        startRingQuery()
        await loadMindful()
    }

    private func startRingQuery() {
        guard summaryQuery == nil else { return }
        var components = Calendar.current.dateComponents([.era, .year, .month, .day], from: .now)
        components.calendar = Calendar.current
        let predicate = HKQuery.predicateForActivitySummary(with: components)
        let handler: (HKActivitySummaryQuery, [HKActivitySummary]?, Error?) -> Void = { [weak self] _, summaries, error in
            let snapshot = summaries?.first.map(Self.snapshot)
            Task { @MainActor in
                guard let self else { return }
                if let snapshot { self.ringStatus = ""; self.received(snapshot) }
                else { self.ringStatus = error == nil ? "No ring data yet today" : "Rings unavailable: check Health sharing" }
            }
        }
        let query = HKActivitySummaryQuery(predicate: predicate, resultsHandler: handler)
        query.updateHandler = handler
        health.execute(query)
        summaryQuery = query
    }

    nonisolated private static func snapshot(_ s: HKActivitySummary) -> PipGoRingSnapshot {
        PipGoRingSnapshot(
            move: s.activeEnergyBurned.doubleValue(for: .kilocalorie()),
            moveGoal: s.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie()),
            exercise: s.appleExerciseTime.doubleValue(for: .minute()),
            exerciseGoal: s.exerciseTimeGoal?.doubleValue(for: .minute()) ?? s.appleExerciseTimeGoal.doubleValue(for: .minute()),
            stand: s.appleStandHours.doubleValue(for: .count()),
            standGoal: s.standHoursGoal?.doubleValue(for: .count()) ?? s.appleStandHoursGoal.doubleValue(for: .count()))
    }

    /// Apple's per-hour stand record for the current hour.
    private func refreshStandHour() async {
        let hourStart = Calendar.current.dateInterval(of: .hour, for: .now)?.start ?? .now
        let type = HKCategoryType(.appleStandHour)
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: type, predicate: HKQuery.predicateForSamples(withStart: hourStart, end: nil))],
                                            sortDescriptors: [], limit: 4)
        guard let samples = try? await query.result(for: health) else { stoodThisHour = nil; return }
        stoodThisHour = samples.contains { $0.value == HKCategoryValueAppleStandHour.stood.rawValue }
    }

    private func loadMindful() async {
        let type = HKCategoryType(.mindfulSession)
        let since = Calendar.current.date(byAdding: .day, value: -60, to: .now) ?? .now
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: type, predicate: HKQuery.predicateForSamples(withStart: since, end: nil))],
                                            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 500)
        guard let samples = try? await query.result(for: health) else { return }
        let before = mindfulness
        healthSessions = samples.map { PipGoMindfulness.Session(start: $0.startDate, end: $0.endDate) }
        rebuildMindfulness()
        // A session finished in Apple's Mindfulness app within the last 10 minutes celebrates once.
        if mindfulness.recentlyCompleted(at: .now) && !before.recentlyCompleted(at: .now) && meditation == nil {
            celebrate([.meditationComplete])
        }
    }

    private func saveMindful(_ session: PipGoMindfulness.Session) async {
        let sample = HKCategorySample(type: HKCategoryType(.mindfulSession), value: HKCategoryValue.notApplicable.rawValue,
                                      start: session.start, end: session.end)
        do { try await health.save(sample); await loadMindful() }
        catch { Self.log.error("mindful save failed \(error.localizedDescription, privacy: .public)") }
    }
    #endif
}

extension PipGoWellnessStore: WKExtendedRuntimeSessionDelegate {
    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}
    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        Task { @MainActor in self.checkMeditation() }
    }
    nonisolated func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                            didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        Task { @MainActor in self.checkMeditation() }
    }
}
