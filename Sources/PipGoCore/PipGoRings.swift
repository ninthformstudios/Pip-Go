import Foundation

/// Today's Activity ring values as HealthKit reports them (`HKActivitySummary`).
public struct PipGoRingSnapshot: Codable, Equatable, Sendable {
    public var move: Double, moveGoal: Double
    public var exercise: Double, exerciseGoal: Double
    public var stand: Double, standGoal: Double
    /// The wearer's Move mode: true when Move is measured in minutes (HKActivityMoveMode.appleMoveTime).
    public var moveIsMinutes: Bool

    public init(move: Double, moveGoal: Double, exercise: Double, exerciseGoal: Double, stand: Double, standGoal: Double,
                moveIsMinutes: Bool = false) {
        self.move = move; self.moveGoal = moveGoal
        self.exercise = exercise; self.exerciseGoal = exerciseGoal
        self.stand = stand; self.standGoal = standGoal
        self.moveIsMinutes = moveIsMinutes
    }

    public enum Ring: String, Codable, CaseIterable, Sendable { case move, exercise, stand }

    public func value(_ ring: Ring) -> Double {
        switch ring {
        case .move: return move
        case .exercise: return exercise
        case .stand: return stand
        }
    }

    public func goal(_ ring: Ring) -> Double {
        switch ring {
        case .move: return moveGoal
        case .exercise: return exerciseGoal
        case .stand: return standGoal
        }
    }

    public func fraction(_ ring: Ring) -> Double {
        goal(ring) > 0 ? max(0, value(ring) / goal(ring)) : 0
    }

    public func isClosed(_ ring: Ring) -> Bool { goal(ring) > 0 && fraction(ring) >= 1 }
}

/// Decides which ring celebrations to play. Each ring celebrates once per calendar day, and "all three" once
/// more when the last one closes. Rings closed while PIP-GO was away are celebrated on the next look.
public struct PipGoRingTracker: Codable, Equatable, Sendable {
    public private(set) var day: String
    public private(set) var celebrated: Set<String>

    public init(day: String = "", celebrated: Set<String> = []) {
        self.day = day
        self.celebrated = celebrated
    }

    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Returns newly earned celebrations in play order and records them.
    public mutating func update(with snapshot: PipGoRingSnapshot, at date: Date, calendar: Calendar = .current) -> [PipGoAnimationID] {
        let today = Self.dayKey(date, calendar: calendar)
        if today != day { day = today; celebrated = [] }
        var events: [PipGoAnimationID] = []
        let map: [(PipGoRingSnapshot.Ring, PipGoAnimationID)] = [(.move, .moveRingClosed), (.exercise, .exerciseRingClosed), (.stand, .standRingClosed)]
        for (ring, id) in map where snapshot.isClosed(ring) && !celebrated.contains(ring.rawValue) {
            celebrated.insert(ring.rawValue)
            events.append(id)
        }
        if PipGoRingSnapshot.Ring.allCases.allSatisfy(snapshot.isClosed), !celebrated.contains("all") {
            celebrated.insert("all")
            events.append(.allRingsClosed)
        }
        return events
    }

    /// Stand reminder: minute 50–59 of a daytime hour (07–21 h) that Health has not credited as a stand hour,
    /// while the stand ring is open. `stoodThisHour` comes from Apple's per-hour stand record; nil (unknown) never nags.
    public static func standReminderDue(stoodThisHour: Bool?, snapshot: PipGoRingSnapshot?,
                                        at date: Date, calendar: Calendar = .current) -> Bool {
        guard let snapshot, !snapshot.isClosed(.stand), stoodThisHour == false else { return false }
        let minute = calendar.component(.minute, from: date)
        let hour = calendar.component(.hour, from: date)
        return minute >= 50 && (7...21).contains(hour)
    }
}

/// A queue of one-shot celebrations. Each plays for `duration` seconds, one after another.
public struct PipGoCelebrationQueue: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var animation: PipGoAnimationID
        public var start: Date
        /// Owner art slot to prefer (e.g. "achievement.perfectWeek"), and a title to show under the character.
        public var slot: String? = nil
        public var title: String? = nil
    }
    public private(set) var items: [Item] = []
    public var duration: TimeInterval

    public init(duration: TimeInterval = 8) { self.duration = duration }

    public mutating func enqueue(_ animations: [PipGoAnimationID], at date: Date) {
        var start = max(date, (items.last?.start).map { $0.addingTimeInterval(duration) } ?? date)
        for animation in animations {
            items.append(Item(animation: animation, start: start))
            start = start.addingTimeInterval(duration)
        }
    }

    public func current(at date: Date) -> PipGoAnimationID? { currentItem(at: date)?.animation }

    public func currentItem(at date: Date) -> Item? {
        items.first { $0.start <= date && date < $0.start.addingTimeInterval(duration) }
    }

    /// Queues one celebration with its own art slot and title (journal events, achievements).
    public mutating func enqueue(_ animation: PipGoAnimationID, slot: String?, title: String?, at date: Date) {
        let start = max(date, (items.last?.start).map { $0.addingTimeInterval(duration) } ?? date)
        items.append(Item(animation: animation, start: start, slot: slot, title: title))
    }

    /// Queues achievements: each plays the generic achievement animation, preferring its own art slot.
    public mutating func enqueue(achievements: [PipGoAchievement], at date: Date) {
        var start = max(date, (items.last?.start).map { $0.addingTimeInterval(duration) } ?? date)
        for a in achievements {
            items.append(Item(animation: .achievementEarned, start: start, slot: a.slot, title: a.title))
            start = start.addingTimeInterval(duration)
        }
    }

    public mutating func prune(at date: Date) {
        items.removeAll { $0.start.addingTimeInterval(duration) <= date }
    }
}

/// Daily meditation check: sessions from Apple's Mindfulness app (via Health) or PIP-GO's own timer.
public struct PipGoMindfulness: Equatable, Sendable {
    public struct Session: Codable, Equatable, Sendable {
        public var start: Date, end: Date
        public init(start: Date, end: Date) { self.start = start; self.end = end }
        public var minutes: Double { end.timeIntervalSince(start) / 60 }
    }

    public var sessions: [Session]
    public init(sessions: [Session]) { self.sessions = sessions.sorted { $0.end < $1.end } }

    public func minutesToday(at now: Date, calendar: Calendar = .current) -> Double {
        sessions.filter { calendar.isDate($0.end, inSameDayAs: now) }.reduce(0) { $0 + $1.minutes }
    }

    public func doneToday(at now: Date, calendar: Calendar = .current) -> Bool {
        sessions.contains { calendar.isDate($0.end, inSameDayAs: now) && $0.end <= now }
    }

    public func recentlyCompleted(at now: Date, window: TimeInterval = 600) -> Bool {
        sessions.contains { $0.end <= now && now.timeIntervalSince($0.end) < window }
    }

    /// Consecutive days with at least one session, ending today (or yesterday if today has none yet).
    public func streak(at now: Date, calendar: Calendar = .current) -> Int {
        let days = Set(sessions.filter { $0.end <= now }.map { calendar.startOfDay(for: $0.end) })
        var day = calendar.startOfDay(for: now)
        if !days.contains(day) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}

/// A PIP-GO meditation timer. Persisted so leaving the app doesn't lose it.
public struct PipGoMeditationTimer: Codable, Equatable, Sendable {
    public var start: Date
    public var length: TimeInterval
    public init(start: Date, length: TimeInterval) { self.start = start; self.length = length }
    public var end: Date { start.addingTimeInterval(length) }
    public func remaining(at now: Date) -> TimeInterval { max(0, end.timeIntervalSince(now)) }
    public func isFinished(at now: Date) -> Bool { now >= end }
    /// 4-second inhale, 6-second exhale. Returns 0…1 for the breathing halo.
    public static func breath(at now: Date) -> Double {
        let t = now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10)
        return t < 4 ? t / 4 : 1 - (t - 4) / 6
    }
}
