import EventKit
import SwiftUI
import os
#if PIPGO_HEALTH
import HealthKit
#endif

/// Feeds the Workout and Calendar inputs of `PipGoAnimationEngine`.
///
/// * Workout: the wearer starts a workout inside PIP-GO (STAT › STATUS › Workout). The session is persisted,
///   so the animation and elapsed time survive leaving and relaunching. In the Health build it also runs a
///   real `HKWorkoutSession`, which keeps PIP-GO frontmost during the workout and saves it to Health.
///   watchOS does not let a third-party app observe a session started in Apple's Workout app.
/// * Calendar: opt-in. Reads today's events with EventKit and classifies the current/next one on-device.
@MainActor
final class PipGoActivityStore: ObservableObject {
    nonisolated static let workoutKey = "pipgo.workout.session.v1"
    nonisolated static let calendarOptInKey = "pipgo.calendar.animations"
    private static let log = Logger(subsystem: "pipgo", category: "activity")

    @Published private(set) var workout: PipGoWorkoutSession?
    @Published private(set) var calendarCategory: PipGoCalendarCategory?
    @Published private(set) var calendarEventTitle: String?
    @Published private(set) var calendarStatus = ""
    @Published private(set) var healthStatus = ""
    @Published var calendarEnabled: Bool {
        didSet {
            defaults.set(calendarEnabled, forKey: Self.calendarOptInKey)
            Task { await refreshCalendar(requesting: calendarEnabled) }
        }
    }

    private let defaults: UserDefaults
    private let eventStore = EKEventStore()
    private let classifier = PipGoCalendarClassifier()
    private var calendarObserver: NSObjectProtocol?
    #if PIPGO_HEALTH
    private let healthStore = HKHealthStore()
    private var healthSession: HKWorkoutSession?
    private var healthBuilder: HKLiveWorkoutBuilder?
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.calendarEnabled = defaults.bool(forKey: Self.calendarOptInKey)
        if let data = defaults.data(forKey: Self.workoutKey) {
            let saved = try? JSONDecoder().decode(PipGoWorkoutSession.self, from: data)
            if let saved, saved.isStale(at: .now) {
                defaults.removeObject(forKey: Self.workoutKey)          // never ended; do not resurrect it
                Self.log.notice("dropped stale workout from \(saved.startedAt, privacy: .public)")
            } else {
                self.workout = saved
            }
        }
        calendarObserver = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: eventStore, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.refreshCalendar(requesting: false) }
        }
        Task { await refreshCalendar(requesting: false) }
        #if PIPGO_HEALTH
        if workout != nil { Task { await recoverHealthSession() } }
        #endif
    }

    // MARK: Workout

    func startWorkout(_ kind: PipGoWorkoutKind, at date: Date = .now) {
        let session = PipGoWorkoutSession(kind: kind, startedAt: date)
        workout = session
        persistWorkout()
        Self.log.notice("workout started \(kind.rawValue, privacy: .public)")
        #if PIPGO_HEALTH
        Task { await startHealthSession(kind, at: date) }
        #endif
    }

    func togglePause(at date: Date = .now) {
        guard var session = workout else { return }
        if session.isPaused { session.resume(at: date) } else { session.pause(at: date) }
        workout = session
        persistWorkout()
        #if PIPGO_HEALTH
        if session.isPaused { healthSession?.pause() } else { healthSession?.resume() }
        #endif
    }

    func endWorkout(at date: Date = .now) {
        workout = nil
        persistWorkout()
        Self.log.notice("workout ended")
        #if PIPGO_HEALTH
        Task { await endHealthSession(at: date) }
        #endif
    }

    private func persistWorkout() {
        if let workout, let data = try? JSONEncoder().encode(workout) { defaults.set(data, forKey: Self.workoutKey) }
        else { defaults.removeObject(forKey: Self.workoutKey) }
    }

    // MARK: Calendar

    func scenePhaseChanged(_ phase: ScenePhase) {
        if phase == .active { Task { await refreshCalendar(requesting: false) } }
    }

    func refreshCalendar(requesting: Bool) async {
        guard calendarEnabled else {
            calendarCategory = nil; calendarEventTitle = nil; calendarStatus = ""
            return
        }
        var status = EKEventStore.authorizationStatus(for: .event)
        if status == .notDetermined, requesting {
            _ = try? await eventStore.requestFullAccessToEvents()
            status = EKEventStore.authorizationStatus(for: .event)
        }
        guard status == .fullAccess else {
            calendarCategory = nil; calendarEventTitle = nil
            calendarStatus = status == .notDetermined ? "Calendar access not requested" : "Calendar access off in Settings"
            return
        }
        let now = Date.now
        let start = Calendar.current.startOfDay(for: now)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(86_400)
        let events = eventStore.events(matching: eventStore.predicateForEvents(withStart: start, end: end, calendars: nil))
            .map { PipGoCalendarClassifier.Event(title: $0.title ?? "", calendarTitle: $0.calendar?.title ?? "",
                                                 start: $0.startDate, end: $0.endDate, isAllDay: $0.isAllDay) }
        if let match = classifier.current(from: events, at: now) {
            let (event, category) = match
            calendarCategory = category == .uncategorized ? nil : category
            calendarEventTitle = event.title
            calendarStatus = ""
        } else {
            calendarCategory = nil; calendarEventTitle = nil
            calendarStatus = events.isEmpty ? "No events today" : "No current event"
        }
    }

    // MARK: HealthKit (PIPGO_HEALTH build only)

    #if PIPGO_HEALTH
    private func configuration(_ kind: PipGoWorkoutKind) -> HKWorkoutConfiguration {
        let configuration = HKWorkoutConfiguration()
        switch kind {
        case .walking: configuration.activityType = .walking; configuration.locationType = .outdoor
        case .running: configuration.activityType = .running; configuration.locationType = .outdoor
        case .cycling: configuration.activityType = .cycling; configuration.locationType = .outdoor
        case .strength: configuration.activityType = .traditionalStrengthTraining; configuration.locationType = .indoor
        case .swimming:
            configuration.activityType = .swimming; configuration.locationType = .indoor
            configuration.swimmingLocationType = .pool; configuration.lapLength = HKQuantity(unit: .meter(), doubleValue: 25)
        case .other: configuration.activityType = .other; configuration.locationType = .unknown
        }
        return configuration
    }

    private func startHealthSession(_ kind: PipGoWorkoutKind, at date: Date) async {
        guard HKHealthStore.isHealthDataAvailable() else { healthStatus = "Health unavailable"; return }
        do {
            try await healthStore.requestAuthorization(toShare: [HKObjectType.workoutType()],
                                                       read: [HKObjectType.workoutType(), HKQuantityType(.heartRate)])
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration(kind))
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: session.workoutConfiguration)
            session.startActivity(with: date)
            try await builder.beginCollection(at: date)
            healthSession = session; healthBuilder = builder
            healthStatus = "Recording to Health"
        } catch {
            healthStatus = "Health workout not started: check Health sharing"
            Self.log.error("health start failed \(error.localizedDescription, privacy: .public)")
        }
    }

    private func recoverHealthSession() async {
        do {
            if let session = try await healthStore.recoverActiveWorkoutSession() {
                healthSession = session; healthBuilder = session.associatedWorkoutBuilder()
                healthStatus = "Recording to Health"
            }
        } catch { healthStatus = "" }
    }

    private func endHealthSession(at date: Date) async {
        guard let session = healthSession, let builder = healthBuilder else { return }
        session.end()
        do {
            try await builder.endCollection(at: date)
            _ = try await builder.finishWorkout()
            healthStatus = "Saved to Health"
        } catch { healthStatus = "Workout not saved" }
        healthSession = nil; healthBuilder = nil
    }
    #endif
}
