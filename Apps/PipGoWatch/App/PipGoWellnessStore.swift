import CoreMotion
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
    nonisolated static let achievementsKey = "pipgo.achievements.v1"
    nonisolated static let surpriseKey = "pipgo.surprise.v1"
    /// Settings: tapping Vault Boy on STATUS plays a clip (default on).
    nonisolated static let figureTapKey = "pipgo.figure.tap"
    /// The highest level already shown, so a level up celebrates once (absent until the first reading).
    nonisolated static let levelKey = "pipgo.level.shown"
    /// Art slot for level ups; until the owner maps one, the achievement clips play.
    nonisolated static let levelUpSlot = "levelUp"
    /// Daily step XP: day key → steps counted (midnight to 8 PM), and the first day counted.
    nonisolated static let stepAwardsKey = "pipgo.steps.awards.v1"
    nonisolated static let stepSinceKey = "pipgo.steps.since"

    @Published private(set) var rings: PipGoRingSnapshot?
    @Published private(set) var ringStatus = ""
    @Published private(set) var mindfulness = PipGoMindfulness(sessions: [])
    @Published private(set) var meditation: PipGoMeditationTimer?
    @Published private(set) var queue = PipGoCelebrationQueue(duration: 8)
    /// Whether Health credited the current hour as a stand hour (nil = unknown, e.g. default build).
    @Published private(set) var stoodThisHour: Bool?
    @Published private(set) var achievements = PipGoAchievementTracker()
    /// XP from quests, notes, perks and achievements (STATUS level bar and LEVEL sheet).
    @Published private(set) var xp = PipGoXP()
    private var journalXPKnown = false
    private var stepAwards: [String: Int] = [:]
    private var stepAwardRunning = false
    private let stepHistory = CMPedometer()
    /// The surprise clip playing now: played once from `start`, then STATUS returns to the walk. `tapped` when the
    /// wearer started it by tapping Vault Boy (it then plays over other states; see `PipGoAnimationContext.tapped`).
    @Published private(set) var surpriseClip: (variant: PipGoOwnerArt.Variant, start: Date, simulated: Bool, tapped: Bool)?
    private var surprise = PipGoSurprise()
    private var inactiveSince: Date?
    private var activatedOnce = false
    private var history = PipGoFitnessHistory()
    private var lastHistoryLoad = Date.distantPast
    /// Achievements are only evaluated once the full history is known (Health build), so the silent first
    /// evaluation sees everything already earned.
    #if PIPGO_HEALTH
    private var historyReady = false
    #else
    private let historyReady = true
    #endif

    private let defaults: UserDefaults
    private var tracker: PipGoRingTracker
    private var localSessions: [PipGoMindfulness.Session]
    private var healthSessions: [PipGoMindfulness.Session] = []
    private var runtime: WKExtendedRuntimeSession?
    private var endTask: Task<Void, Never>?
    #if PIPGO_HEALTH
    private let health = HKHealthStore()
    private var summaryQuery: HKActivitySummaryQuery?
    /// The day the live summary query is for; it is restarted after midnight.
    private var summaryDay = ""
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tracker = defaults.data(forKey: Self.trackerKey).flatMap { try? JSONDecoder().decode(PipGoRingTracker.self, from: $0) } ?? PipGoRingTracker()
        achievements = defaults.data(forKey: Self.achievementsKey).flatMap { try? JSONDecoder().decode(PipGoAchievementTracker.self, from: $0) } ?? PipGoAchievementTracker()
        surprise = defaults.data(forKey: Self.surpriseKey).flatMap { try? JSONDecoder().decode(PipGoSurprise.self, from: $0) } ?? PipGoSurprise()
        localSessions = defaults.data(forKey: Self.sessionsKey).flatMap { try? JSONDecoder().decode([PipGoMindfulness.Session].self, from: $0) } ?? []
        meditation = defaults.data(forKey: Self.timerKey).flatMap { try? JSONDecoder().decode(PipGoMeditationTimer.self, from: $0) }
        super.init()
        xp.update(achievements: achievements)
        stepAwards = (defaults.dictionary(forKey: Self.stepAwardsKey) as? [String: Int]) ?? [:]
        xp.update(stepAwards: stepAwards)
        if defaults.object(forKey: Self.stepSinceKey) == nil {
            defaults.set(Calendar.current.startOfDay(for: .now).timeIntervalSince1970, forKey: Self.stepSinceKey)
        }
        rebuildMindfulness()
        checkMeditation()
        if let meditation { scheduleEnd(meditation) }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-celebrate"), i + 1 < args.count {
            queue = PipGoCelebrationQueue(duration: 600)  // long enough to inspect in tests
            if let id = PipGoAnimationID(rawValue: args[i + 1]) { queue.enqueue([id], at: .now) }
            else if let a = PipGoAchievement(rawValue: args[i + 1]) { queue.enqueue(achievements: [a], at: .now) }
        }
        if let i = args.firstIndex(of: "-pipgo-demo-rings"), i + 1 < args.count {
            // "move,exercise,stand" fractions of goal, e.g. 0.25,0.5,1.5; "none" for unavailable.
            let f = args[i + 1].split(separator: ",").compactMap { Double($0) }
            if f.count == 3 { rings = PipGoRingSnapshot(move: f[0] * 500, moveGoal: 500, exercise: f[1] * 30, exerciseGoal: 30, stand: f[2] * 12, standGoal: 12) }
        }
        if let i = args.firstIndex(of: "-pipgo-celebrate-in"), i + 2 < args.count,
           let seconds = Double(args[i + 1]), let id = PipGoAnimationID(rawValue: args[i + 2]) {
            queue.enqueue([id], at: Date.now.addingTimeInterval(seconds))   // plays for 8 s, then back to the walk
        }
        if let i = args.firstIndex(of: "-pipgo-meditate"), i + 1 < args.count, let seconds = Double(args[i + 1]) {
            startMeditation(seconds: seconds)
        }
        if let i = args.firstIndex(of: "-pipgo-demo-xp"), i + 1 < args.count, let bonus = Int(args[i + 1]) {
            xp.bonus = bonus        // e.g. 375 = LVL 2, half way to LVL 3
        }
        if let i = args.firstIndex(of: "-pipgo-level-shown"), i + 1 < args.count, let shown = Int(args[i + 1]) {
            defaults.set(shown, forKey: Self.levelKey)   // with -pipgo-demo-xp: a level up on launch, for tests
        }
        #endif
    }

    // MARK: Wrist-raise surprise

    /// Public lifecycle only: called on every scene-phase change. A return to `.active` after an inactive interval,
    /// with STATUS already showing, is one opportunity. Cold launch, tab changes and redraws never call this path.
    /// True while STATUS shows the plain walk (nothing higher-priority is due). Set by STATUS when it changes;
    /// not published, so it never redraws. A surprise is only rolled when it could actually be seen.
    var statusIdle = true

    func scenePhaseForSurprise(from old: ScenePhase, to new: ScenePhase, statusShowing: Bool, reduceMotion: Bool, now: Date = .now) {
        if new != .active {
            if old == .active || inactiveSince == nil { inactiveSince = now }
            return
        }
        defer { inactiveSince = nil; activatedOnce = true }
        let inactive = inactiveSince.map { now.timeIntervalSince($0) }
        guard statusIdle, PipGoSurprise.isEligible(statusWasShowing: statusShowing, firstActivationSinceLaunch: !activatedOnce,
                                       inactiveFor: inactive, reduceMotion: reduceMotion) else { return }
        considerSurprise(now: now, simulated: false)
    }

    /// Rolls the production odds (1 in 4, >= 60 s apart). `-pipgo-surprise-always` (test builds) forces a clip.
    func considerSurprise(now: Date = .now, simulated: Bool) {
        guard surpriseClip == nil || now >= surpriseEnd else { return }
        let catalog = OwnerArtCatalog.shared
        let clips = catalog.surprisePool                   // every STATUS clip once per round, then reshuffled
        let pool = clips.map(\.source)
        let force = ProcessInfo.processInfo.arguments.contains("-pipgo-surprise-always")
        guard let source = surprise.roll(pool: pool, now: now, odds: force ? 1 : PipGoSurprise.odds,
                                         gap: force ? 0 : PipGoSurprise.minimumGap, random: { Double.random(in: 0..<1) }),
              let variant = clips.first(where: { $0.source == source }) else { return }
        surpriseClip = (variant, now, simulated, false)
        if let data = try? JSONEncoder().encode(surprise) { defaults.set(data, forKey: Self.surpriseKey) }
        Self.log.notice("surprise \(source, privacy: .public)\(simulated ? " (simulated raise)" : "", privacy: .public)")
    }

    /// A tap on Vault Boy (0.9.7): the next clip of the same shuffle bag, at once (no odds, no gap), so taps go
    /// through every STATUS clip before any repeats. A tap while one plays starts the next. It also counts as the
    /// last surprise, so a wrist raise does not roll another straight after.
    func playTapClip(now: Date = .now) {
        let clips = OwnerArtCatalog.shared.surprisePool
        guard let source = surprise.roll(pool: clips.map(\.source), now: now, odds: 1, gap: 0, random: { Double.random(in: 0..<1) }),
              let variant = clips.first(where: { $0.source == source }) else { return }
        surpriseClip = (variant, now, false, true)
        if let data = try? JSONEncoder().encode(surprise) { defaults.set(data, forKey: Self.surpriseKey) }
        Self.log.notice("tap clip \(source, privacy: .public)")
    }

    private var surpriseEnd: Date {
        guard let s = surpriseClip else { return .distantPast }
        return s.start.addingTimeInterval(s.variant.duration)
    }

    /// The surprise playing at `date` (played once at its authored speed), or nil.
    func surprise(at date: Date) -> (variant: PipGoOwnerArt.Variant, start: Date, simulated: Bool, tapped: Bool)? {
        guard let s = surpriseClip, date < surpriseEnd else { return nil }
        return s
    }

    // MARK: Engine inputs

    func celebration(at date: Date) -> PipGoAnimationID? { queue.current(at: date) }
    /// Owner art slot and title of the celebration playing now (achievements carry their own).
    func celebrationItem(at date: Date) -> PipGoCelebrationQueue.Item? { queue.currentItem(at: date) }
    var isMeditating: Bool { meditation != nil }
    func meditatedRecently(at date: Date) -> Bool { mindfulness.recentlyCompleted(at: date) }
    func standReminderDue(at date: Date) -> Bool {
        PipGoRingTracker.standReminderDue(stoodThisHour: stoodThisHour, snapshot: rings, at: date)
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard phase == .active else { return }
        Task { await awardDailySteps() }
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
        if !events.isEmpty {
            Self.log.notice("ring celebrations \(events.map(\.rawValue).joined(separator: ","), privacy: .public)")
            celebrate(events)
        }
        evaluateAchievements(at: date)
    }

    /// Ring closures: no PIP-GO haptic; Apple's Activity delivers its own according to the watch's settings.
    private func celebrate(_ events: [PipGoAnimationID], haptic: Bool = false) {
        queue.prune(at: .now)
        queue.enqueue(events, at: .now)
        if haptic { WKInterfaceDevice.current().play(.success) }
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
        // A timer that ran out while PIP-GO was closed is still recorded, but is not announced hours later.
        let late = Date.now.timeIntervalSince(end)
        if late < 10 * 60 { celebrate([.meditationComplete]) }
        evaluateAchievements()
        if late < 60 { WKInterfaceDevice.current().play(.notification) }   // the end-of-session cue, on time only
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

    /// DATA / SPECIAL / PERKS changes celebrate on STATUS with their own art slots.
    func celebrateJournal(_ events: [PipGoJournalEvent]) {
        guard !events.isEmpty else { return }
        queue.prune(at: .now)
        for e in events { queue.enqueue(e.animation, slot: e.slot, title: e.title, at: .now) }
        Self.log.notice("journal \(events.map(\.slot).joined(separator: ","), privacy: .public)")
    }

    // MARK: XP and level

    /// Called with the journal on launch and after every change (after `celebrateJournal`).
    func updateXP(journal: FieldJournal) {
        var next = xp
        next.update(journal: journal)
        journalXPKnown = true
        if next != xp { xp = next }
        checkLevel()
    }

    /// At 8 PM each day the day's steps (midnight to 8 PM) become XP, 1 per 100 (`PipGoStepXP`). Runs at every
    /// opening and each minute STATUS shows, so a missed 8 PM is awarded at the next opening (up to 7 days back).
    func awardDailySteps(now: Date = .now) async {
        guard !stepAwardRunning, CMPedometer.isStepCountingAvailable(),
              CMPedometer.authorizationStatus() == .authorized else { return }
        let since = Date(timeIntervalSince1970: defaults.double(forKey: Self.stepSinceKey))
        let due = PipGoStepXP.dueDays(now: now, since: since, awarded: Set(stepAwards.keys))
        guard !due.isEmpty else { return }
        stepAwardRunning = true
        defer { stepAwardRunning = false }
        var newest: (steps: Int, xp: Int)?
        for day in due {
            let cutoff = PipGoStepXP.cutoff(for: day)
            let steps: Int? = await withCheckedContinuation { done in
                stepHistory.queryPedometerData(from: day, to: cutoff) { @Sendable data, _ in
                    done.resume(returning: data?.numberOfSteps.intValue)
                }
            }
            guard let steps else { continue }                  // try again at the next opening
            stepAwards[PipGoRingTracker.dayKey(day)] = steps
            newest = (steps, PipGoStepXP.xp(forSteps: steps))
        }
        defaults.set(stepAwards, forKey: Self.stepAwardsKey)
        var next = xp
        next.update(stepAwards: stepAwards)
        if next != xp { xp = next }
        if let newest, newest.xp > 0 {
            queue.prune(at: .now)
            queue.enqueue(.statIncreased, slot: "stat.agility",
                          title: "Steps " + newest.steps.formatted(.number.grouping(.automatic)) + " · +\(newest.xp) XP", at: .now)
            Self.log.notice("step xp +\(newest.xp, privacy: .public) for \(newest.steps, privacy: .public) steps")
        }
        checkLevel()                                           // after the steps clip, so a level up plays next
    }

    /// The level up shown now, if one is playing (STATUS blinks the LVL label meanwhile).
    func levelUp(at date: Date) -> Bool { queue.currentItem(at: date)?.slot == Self.levelUpSlot }

    /// Celebrates each new level once. The first reading (new install, or the update that added levels) only
    /// records the level, and nothing is decided until both the journal and, in the Health build, the fitness
    /// history are known, so an existing record never shows up as a burst of level ups.
    private func checkLevel(now: Date = .now) {
        guard journalXPKnown, historyReady else { return }
        let level = xp.level.level
        let shown = defaults.integer(forKey: Self.levelKey)       // 0 = never recorded
        guard level > shown else { return }
        defaults.set(level, forKey: Self.levelKey)
        guard shown > 0 else { return }
        queue.prune(at: now)
        queue.enqueue(.achievementEarned, slot: Self.levelUpSlot, title: "Level up · LVL \(level)", at: now)
        Self.log.notice("level up \(level, privacy: .public)")
        if defaults.bool(forKey: "pipgo.haptics") { WKInterfaceDevice.current().play(.success) }
    }

    /// Runs the achievement rules on the latest history (rings, workouts, meditation) and queues new ones.
    func evaluateAchievements(at date: Date = .now) {
        guard historyReady else { return }
        var h = history
        h.mindfulness = mindfulness
        if let rings {
            h.days.removeAll { Calendar.current.isDate($0.date, inSameDayAs: date) }
            h.days.append(.init(date: date, rings: rings))
        }
        let fresh = achievements.evaluate(h, at: date)
        if let data = try? JSONEncoder().encode(achievements) { defaults.set(data, forKey: Self.achievementsKey) }
        var next = xp
        next.update(achievements: achievements)
        if next != xp { xp = next }
        defer { checkLevel() }                  // after the achievement's own clip
        guard !fresh.isEmpty else { return }
        Self.log.notice("achievements \(fresh.map(\.rawValue).joined(separator: ","), privacy: .public)")
        queue.prune(at: .now)
        queue.enqueue(achievements: fresh, at: .now)
        // Silent by default (the animation is the announcement); a tap only if the wearer turned haptics on.
        if defaults.bool(forKey: "pipgo.haptics") { WKInterfaceDevice.current().play(.success) }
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
                                                      read: [HKObjectType.activitySummaryType(), mindful, HKCategoryType(.appleStandHour),
                                                             HKObjectType.workoutType()])
            } catch { ringStatus = "Health access not granted"; return }
        }
        startRingQuery()
        await loadMindful()
        await loadHistory()
    }

    private func startRingQuery() {
        // The predicate is fixed to one day: after midnight the old query keeps reporting yesterday's rings
        // (and would re-celebrate them under today's key), so replace it on the first look of a new day.
        let today = PipGoRingTracker.dayKey(.now)
        if let old = summaryQuery {
            guard today != summaryDay else { return }
            health.stop(old)
            summaryQuery = nil
            rings = nil
        }
        summaryDay = today
        var components = Calendar.current.dateComponents([.era, .year, .month, .day], from: .now)
        components.calendar = Calendar.current
        let predicate = HKQuery.predicateForActivitySummary(with: components)
        let handler: (HKActivitySummaryQuery, [HKActivitySummary]?, Error?) -> Void = { [weak self] _, summaries, error in
            let snapshot = summaries?.first.map(Self.snapshot)
            Task { @MainActor in
                guard let self, PipGoRingTracker.dayKey(.now) == today else { return }   // ignore a stale day's update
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
        // Respect the wearer's Move mode: active energy (kcal) or Move minutes.
        let minutes = s.activityMoveMode == .appleMoveTime
        return PipGoRingSnapshot(
            move: minutes ? s.appleMoveTime.doubleValue(for: .minute()) : s.activeEnergyBurned.doubleValue(for: .kilocalorie()),
            moveGoal: minutes ? s.appleMoveTimeGoal.doubleValue(for: .minute()) : s.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie()),
            exercise: s.appleExerciseTime.doubleValue(for: .minute()),
            exerciseGoal: s.exerciseTimeGoal?.doubleValue(for: .minute()) ?? s.appleExerciseTimeGoal.doubleValue(for: .minute()),
            stand: s.appleStandHours.doubleValue(for: .count()),
            standGoal: s.standHoursGoal?.doubleValue(for: .count()) ?? s.appleStandHoursGoal.doubleValue(for: .count()),
            moveIsMinutes: minutes)
    }

    /// Ring history (last 120 days) and all workouts, for achievements. At most every 30 minutes.
    private func loadHistory() async {
        guard Date.now.timeIntervalSince(lastHistoryLoad) > 1800 else { evaluateAchievements(); return }
        lastHistoryLoad = .now
        let cal = Calendar.current
        let end = cal.startOfDay(for: .now)
        let start = cal.date(byAdding: .day, value: -120, to: end) ?? end
        var from = cal.dateComponents([.era, .year, .month, .day], from: start); from.calendar = cal
        var to = cal.dateComponents([.era, .year, .month, .day], from: .now); to.calendar = cal
        let summaries: [HKActivitySummary] = await withCheckedContinuation { done in
            let q = HKActivitySummaryQuery(predicate: HKQuery.predicate(forActivitySummariesBetweenStart: from, end: to)) { _, s, _ in
                done.resume(returning: s ?? [])
            }
            health.execute(q)
        }
        let days = summaries.compactMap { s -> PipGoFitnessHistory.Day? in
            guard let date = s.dateComponents(for: cal).date else { return nil }
            return .init(date: date, rings: Self.snapshot(s))
        }
        let workoutQuery = HKSampleQueryDescriptor(predicates: [.workout()], sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 2000)
        let workouts = (try? await workoutQuery.result(for: health))?.map { PipGoFitnessHistory.Workout(end: $0.endDate, duration: $0.duration) } ?? []
        history = PipGoFitnessHistory(days: days, workouts: workouts, mindfulness: mindfulness)
        historyReady = true
        evaluateAchievements()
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
