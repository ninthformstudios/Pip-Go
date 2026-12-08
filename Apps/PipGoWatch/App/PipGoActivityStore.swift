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
///   With "Calendar quests" on, today's events also become today's quests (`FieldJournal.syncCalendar`).
@MainActor
final class PipGoActivityStore: ObservableObject {
    nonisolated static let workoutKey = "pipgo.workout.session.v1"
    nonisolated static let calendarOptInKey = "pipgo.calendar.animations"
    nonisolated static let calendarQuestsKey = "pipgo.calendar.quests"

    /// Today's events for calendar quests. `nil` = not known (access off or not asked): leave quests as they are.
    struct CalendarQuestSnapshot: Equatable {
        var day: Date
        var dayKey: String
        var events: [CalendarQuestEvent]
    }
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
    @Published private(set) var calendarQuests: CalendarQuestSnapshot?
    @Published var calendarQuestsEnabled: Bool {
        didSet {
            defaults.set(calendarQuestsEnabled, forKey: Self.calendarQuestsKey)
            Task { await refreshCalendar(requesting: calendarQuestsEnabled) }
        }
    }

    private let defaults: UserDefaults
    private let eventStore = EKEventStore()
    private let classifier = PipGoCalendarClassifier()
    private var calendarObserver: NSObjectProtocol?
    /// Test builds: `-pipgo-demo-calendar "Workout@18:00;Team standup@09:30"` stands in for today's calendar.
    private var demoEvents: [CalendarQuestEvent]?
    #if PIPGO_HEALTH
    private let healthStore = HKHealthStore()
    private var healthSession: HKWorkoutSession?
    private var healthBuilder: HKLiveWorkoutBuilder?
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // On unless turned off: the owner expects PIP-GO to follow the calendar without hunting for a switch.
        self.calendarEnabled = defaults.object(forKey: Self.calendarOptInKey) as? Bool ?? true
        self.calendarQuestsEnabled = defaults.object(forKey: Self.calendarQuestsKey) as? Bool ?? true
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-demo-calendar"), i + 1 < args.count {
            let today = Calendar.current.startOfDay(for: .now)
            demoEvents = args[i + 1].split(separator: ";").enumerated().compactMap { index, item in
                let parts = item.split(separator: "@")
                let time = parts.count > 1 ? parts[1].split(separator: ":").compactMap { Int($0) } : []
                guard let title = parts.first, time.count == 2,
                      let start = Calendar.current.date(bySettingHour: time[0], minute: time[1], second: 0, of: today) else { return nil }
                return CalendarQuestEvent(id: "demo-\(index)", title: String(title), start: start, isAllDay: false)
            }
            self.calendarQuestsEnabled = true
        }
        #endif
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

    /// Asks for Calendar access while it has never been answered, once the terminal is showing (called after the
    /// boot). UI-test (Debug) builds skip it unless `-pipgo-ask-calendar`, so the system alert never covers a test.
    func askForCalendarIfNeeded() async {
        guard calendarEnabled || calendarQuestsEnabled, demoEvents == nil,
              EKEventStore.authorizationStatus(for: .event) == .notDetermined else { return }
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-pipgo-ask-calendar") else { return }
        #endif
        await refreshCalendar(requesting: true)
    }

    func refreshCalendar(requesting: Bool) async {
        let now = Date.now
        if let demoEvents, calendarQuestsEnabled {
            let snapshot = CalendarQuestSnapshot(day: now, dayKey: FieldJournal.calendarDayKey(now), events: demoEvents)
            if snapshot.events != calendarQuests?.events || snapshot.dayKey != calendarQuests?.dayKey { calendarQuests = snapshot }
            calendarStatus = ""
            return
        }
        if !calendarQuestsEnabled {
            // Turned off: today's open calendar quests leave the list (completions stay in the log).
            let key = FieldJournal.calendarDayKey(now)
            if calendarQuests?.events.isEmpty != true || calendarQuests?.dayKey != key {
                calendarQuests = CalendarQuestSnapshot(day: now, dayKey: key, events: [])
            }
        }
        guard calendarEnabled || calendarQuestsEnabled else {
            calendarCategory = nil; calendarEventTitle = nil; calendarStatus = ""
            return
        }
        var status = EKEventStore.authorizationStatus(for: .event)
        if status == .notDetermined, requesting {
            _ = try? await eventStore.requestFullAccessToEvents()
            status = EKEventStore.authorizationStatus(for: .event)
            // A store created before access was granted can keep answering "no events" until it is reset.
            if status == .fullAccess { eventStore.reset() }
        }
        guard status == .fullAccess else {
            calendarCategory = nil; calendarEventTitle = nil
            calendarStatus = status == .notDetermined ? "Calendar access not requested yet"
                : "Calendar access off: allow PIP-GO in the watch's Settings › Privacy & Security"
            return
        }
        let start = Calendar.current.startOfDay(for: now)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(86_400)
        let found = eventStore.events(matching: eventStore.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { $0.status != .canceled }
        if calendarQuestsEnabled {
            // Birthdays and subscribed all-day entries (public holidays) are not things to do.
            // A timed event that began yesterday (running past midnight) belongs to yesterday.
            let todo = found.filter { event in
                guard event.isAllDay || event.startDate >= start else { return false }
                guard let type = event.calendar?.type else { return true }
                return type != .birthday && !(type == .subscription && event.isAllDay)
            }
            .sorted { $0.startDate < $1.startDate }
            // A repeating event keeps one identifier for every occurrence, so it is keyed by day as well.
            let items = todo.prefix(16).map {
                CalendarQuestEvent(id: $0.eventIdentifier ?? $0.calendarItemIdentifier, title: $0.title ?? "",
                                   start: $0.startDate, isAllDay: $0.isAllDay)
            }
            let snapshot = CalendarQuestSnapshot(day: now, dayKey: FieldJournal.calendarDayKey(now), events: Array(items))
            if snapshot.events != calendarQuests?.events || snapshot.dayKey != calendarQuests?.dayKey { calendarQuests = snapshot }
        }
        guard calendarEnabled else { calendarCategory = nil; calendarEventTitle = nil; calendarStatus = ""; return }
        let events = found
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
