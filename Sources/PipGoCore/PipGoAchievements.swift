import Foundation

/// PIP-GO's own fitness achievements, computed on the watch from Health data (Apple's Fitness awards are not
/// readable by third-party apps). Names are PIP-GO's own.
public enum PipGoAchievement: String, CaseIterable, Codable, Sendable, Identifiable {
    case overcharged          // move >= 200 % in a day (repeatable)
    case personalBest         // highest move day on record (repeatable)
    case perfectWeek          // all three rings closed 7 days in a row (repeatable)
    case steadyMover7, steadyMover30, steadyMover100
    case drillRoutine7        // exercise ring 7 days in a row
    case upright7             // stand ring 7 days in a row
    case fieldVeteran10, fieldVeteran50, fieldVeteran100
    case marathonSession      // longest workout on record (repeatable)
    case calmMind7, calmMind30

    public var id: String { rawValue }
    /// Owner art slot for this achievement; falls back to "achievementEarned".
    public var slot: String { "achievement." + rawValue }

    public var title: String {
        switch self {
        case .overcharged: "Overcharged"
        case .personalBest: "New Personal Best"
        case .perfectWeek: "Perfect Week"
        case .steadyMover7: "Steady Mover 7"
        case .steadyMover30: "Steady Mover 30"
        case .steadyMover100: "Steady Mover 100"
        case .drillRoutine7: "Drill Routine 7"
        case .upright7: "Upright 7"
        case .fieldVeteran10: "Field Veteran 10"
        case .fieldVeteran50: "Field Veteran 50"
        case .fieldVeteran100: "Field Veteran 100"
        case .marathonSession: "Marathon Session"
        case .calmMind7: "Calm Mind 7"
        case .calmMind30: "Calm Mind 30"
        }
    }

    public var detail: String {
        switch self {
        case .overcharged: "Move reached 200 % of your goal in one day."
        case .personalBest: "Your highest Move day on record."
        case .perfectWeek: "All three rings closed seven days in a row."
        case .steadyMover7: "Move ring closed 7 days in a row."
        case .steadyMover30: "Move ring closed 30 days in a row."
        case .steadyMover100: "Move ring closed 100 days in a row."
        case .drillRoutine7: "Exercise ring closed 7 days in a row."
        case .upright7: "Stand ring closed 7 days in a row."
        case .fieldVeteran10: "10 workouts recorded in Health."
        case .fieldVeteran50: "50 workouts recorded in Health."
        case .fieldVeteran100: "100 workouts recorded in Health."
        case .marathonSession: "Your longest workout on record."
        case .calmMind7: "Meditated 7 days in a row."
        case .calmMind30: "Meditated 30 days in a row."
        }
    }

    public var symbol: String {
        switch self {
        case .overcharged: "bolt.fill"
        case .personalBest: "chart.line.uptrend.xyaxis"
        case .perfectWeek: "calendar.badge.checkmark"
        case .steadyMover7, .steadyMover30, .steadyMover100: "flame.fill"
        case .drillRoutine7: "figure.run"
        case .upright7: "figure.stand"
        case .fieldVeteran10, .fieldVeteran50, .fieldVeteran100: "medal.fill"
        case .marathonSession: "stopwatch.fill"
        case .calmMind7, .calmMind30: "leaf.fill"
        }
    }

    /// Repeatable achievements can be earned again, at most once per day.
    public var repeatable: Bool { [.overcharged, .personalBest, .perfectWeek, .marathonSession].contains(self) }
}

/// Inputs for one evaluation.
public struct PipGoFitnessHistory: Equatable, Sendable {
    public struct Day: Equatable, Sendable {
        public var date: Date          // any time on that day
        public var rings: PipGoRingSnapshot
        public init(date: Date, rings: PipGoRingSnapshot) { self.date = date; self.rings = rings }
    }
    public struct Workout: Equatable, Sendable {
        public var end: Date
        public var duration: TimeInterval
        public init(end: Date, duration: TimeInterval) { self.end = end; self.duration = duration }
    }
    public var days: [Day]
    public var workouts: [Workout]
    public var mindfulness: PipGoMindfulness
    public init(days: [Day] = [], workouts: [Workout] = [], mindfulness: PipGoMindfulness = .init(sessions: [])) {
        self.days = days; self.workouts = workouts; self.mindfulness = mindfulness
    }
}

/// Remembers what has been earned and decides what is newly earned. The first evaluation records existing
/// achievements silently, so installing PIP-GO does not fire a burst of old celebrations.
public struct PipGoAchievementTracker: Codable, Equatable, Sendable {
    public struct Record: Codable, Equatable, Sendable {
        public var count: Int
        public var last: Date
    }
    public private(set) var earned: [String: Record] = [:]
    public private(set) var baselined = false

    public init() {}

    public func record(_ a: PipGoAchievement) -> Record? { earned[a.rawValue] }

    public mutating func evaluate(_ history: PipGoFitnessHistory, at now: Date, calendar: Calendar = .current) -> [PipGoAchievement] {
        let qualifying = Self.qualifying(history, at: now, calendar: calendar)
        var fresh: [PipGoAchievement] = []
        for a in PipGoAchievement.allCases where qualifying.contains(a) {
            if var r = earned[a.rawValue] {
                guard a.repeatable, !calendar.isDate(r.last, inSameDayAs: now) else { continue }
                r.count += 1; r.last = now; earned[a.rawValue] = r
            } else {
                earned[a.rawValue] = Record(count: 1, last: now)
            }
            fresh.append(a)
        }
        if !baselined { baselined = true; return [] }
        return fresh
    }

    /// Which achievements the data supports right now (today's state for repeatables, all-time for milestones).
    public static func qualifying(_ h: PipGoFitnessHistory, at now: Date, calendar: Calendar = .current) -> Set<PipGoAchievement> {
        var out = Set<PipGoAchievement>()
        let byDay = Dictionary(h.days.map { (calendar.startOfDay(for: $0.date), $0.rings) }, uniquingKeysWith: { a, _ in a })
        let today = calendar.startOfDay(for: now)
        if let t = byDay[today] {
            if t.fraction(.move) >= 2 { out.insert(.overcharged) }
            let prior = byDay.filter { $0.key < today }.map(\.value.move).max() ?? .infinity
            if t.move > prior, t.moveGoal > 0 { out.insert(.personalBest) }
        }
        func streak(_ closed: (PipGoRingSnapshot) -> Bool) -> Int {
            var day = today, n = 0
            if let t = byDay[day], !closed(t) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
            else if byDay[day] == nil { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
            while let r = byDay[day], closed(r) {
                n += 1
                guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
                day = prev
            }
            return n
        }
        // Longest run anywhere in history counts for one-time milestones.
        func longest(_ closed: (PipGoRingSnapshot) -> Bool) -> Int {
            var best = 0, run = 0, previous: Date?
            for day in byDay.keys.sorted() {
                let consecutive = previous.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) } == day
                run = closed(byDay[day]!) ? (consecutive ? run + 1 : 1) : 0
                best = max(best, run); previous = day
            }
            return best
        }
        let all: (PipGoRingSnapshot) -> Bool = { r in PipGoRingSnapshot.Ring.allCases.allSatisfy(r.isClosed) }
        if streak(all) >= 7 { out.insert(.perfectWeek) }
        let move = longest { $0.isClosed(.move) }
        if move >= 7 { out.insert(.steadyMover7) }
        if move >= 30 { out.insert(.steadyMover30) }
        if move >= 100 { out.insert(.steadyMover100) }
        if longest({ $0.isClosed(.exercise) }) >= 7 { out.insert(.drillRoutine7) }
        if longest({ $0.isClosed(.stand) }) >= 7 { out.insert(.upright7) }
        let count = h.workouts.count
        if count >= 10 { out.insert(.fieldVeteran10) }
        if count >= 50 { out.insert(.fieldVeteran50) }
        if count >= 100 { out.insert(.fieldVeteran100) }
        if let latest = h.workouts.max(by: { $0.end < $1.end }), calendar.isDate(latest.end, inSameDayAs: now),
           h.workouts.count > 1, latest.duration > h.workouts.filter({ $0 != latest }).map(\.duration).max() ?? .infinity {
            out.insert(.marathonSession)
        }
        let calm = h.mindfulness.streak(at: now, calendar: calendar)
        if calm >= 7 { out.insert(.calmMind7) }
        if calm >= 30 { out.insert(.calmMind30) }
        return out
    }
}
