import Foundation

/// The wearer's level, from total XP.
///
/// Each level asks 150 XP more than the one before: 200 XP to reach level 2, 350 more for level 3, 500 more for
/// level 4. In total, reaching level L takes 25 × (3L + 2) × (L − 1) XP (200, 550, 1,050, 1,700, …).
public struct PipGoLevel: Equatable, Sendable {
    public static let maxLevel = 999

    public let level: Int
    public let totalXP: Int
    /// XP earned since this level began, and the XP this level spans (to the next one).
    public let intoLevel: Int
    public let span: Int

    /// Total XP needed to reach `level`.
    public static func xpToReach(_ level: Int) -> Int {
        level <= 1 ? 0 : 25 * (3 * level + 2) * (level - 1)
    }

    public init(totalXP: Int) {
        let xp = max(0, totalXP)
        var level = 1
        while level < Self.maxLevel, Self.xpToReach(level + 1) <= xp { level += 1 }
        self.level = level
        self.totalXP = xp
        let floor = Self.xpToReach(level)
        intoLevel = xp - floor
        span = Self.xpToReach(level + 1) - floor
    }

    public var fraction: Double { span > 0 ? min(1, Double(intoLevel) / Double(span)) : 1 }
    public var toNext: Int { max(0, span - intoLevel) }
}

/// Where XP comes from. Every source is a count that only grows (completions and notes stay in the log, perks
/// stay earned, achievement records only count up), so removing a quest or a workshop never takes XP away.
struct PipGoXP: Equatable, Sendable {
    static let perQuest = 100
    static let perNote = 20
    static let perPerk = 200
    static let perAchievement = 250

    var quests = 0
    var notes = 0
    var perks = 0
    var achievements = 0
    /// Daily steps turned into XP at 8 PM (see `PipGoStepXP`): XP awarded, and the steps it came from.
    var stepXP = 0
    var steps = 0
    /// Test builds only (`-pipgo-demo-xp`), so the tour can show a part-filled bar.
    var bonus = 0

    mutating func update(journal: FieldJournal) {
        quests = journal.completions.count
        notes = journal.entries.filter { $0.kind == .note }.count
        perks = journal.perks.filter(\.earned).count
    }

    mutating func update(achievements tracker: PipGoAchievementTracker) {
        achievements = tracker.earned.values.reduce(0) { $0 + $1.count }
    }

    /// Awards are day key → steps counted that day (midnight to 8 PM).
    mutating func update(stepAwards: [String: Int]) {
        steps = stepAwards.values.reduce(0, +)
        stepXP = stepAwards.values.reduce(0) { $0 + PipGoStepXP.xp(forSteps: $1) }
    }

    var total: Int {
        quests * Self.perQuest + notes * Self.perNote + perks * Self.perPerk + achievements * Self.perAchievement + stepXP + bonus
    }

    var level: PipGoLevel { PipGoLevel(totalXP: total) }

    struct Line: Hashable, Sendable {
        var title: String
        var count: Int
        var each: Int
        /// Replaces "count × each XP" under the title.
        var detail: String? = nil
        var xp: Int { count * each }
    }

    /// Rows for the LEVEL sheet: what was done, how many times, XP each.
    var lines: [Line] {
        [.init(title: "Quests completed", count: quests, each: Self.perQuest),
         .init(title: "Field notes", count: notes, each: Self.perNote),
         .init(title: "Perks earned", count: perks, each: Self.perPerk),
         .init(title: "Achievements", count: achievements, each: Self.perAchievement),
         .init(title: "Daily steps", count: stepXP, each: 1,
               detail: steps.formatted(.number.grouping(.automatic)) + " steps · 1 XP per \(PipGoStepXP.stepsPerXP), at 8 PM")]
            + (bonus > 0 ? [.init(title: "Test XP", count: 1, each: bonus)] : [])
    }
}

/// Daily steps become XP at 8 PM: that day's steps from midnight to 8 PM, 1 XP per 100 steps (10,000 steps is a
/// quest's 100 XP). If PIP-GO is not open at 8 PM the award is made at the next opening, for every missed day the
/// watch still has steps for (7 days). Counting starts on the day the feature first ran, so history earns nothing.
public enum PipGoStepXP {
    public static let hour = 20
    public static let stepsPerXP = 100
    public static let historyDays = 7

    public static func xp(forSteps steps: Int) -> Int { max(0, steps) / stepsPerXP }

    /// 8 PM on `day`.
    public static func cutoff(for day: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: hour, minute: 0, second: 0, of: calendar.startOfDay(for: day)) ?? day
    }

    /// Days (start of day, oldest first) whose 8 PM has passed, on or after `since`, within the watch's step
    /// history, and not yet awarded (`awarded` holds `PipGoRingTracker.dayKey`s).
    public static func dueDays(now: Date, since: Date, awarded: Set<String>, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let first = max(calendar.startOfDay(for: since),
                        calendar.date(byAdding: .day, value: -(historyDays - 1), to: today) ?? today)
        var days: [Date] = []
        var day = first
        while day <= today {
            if now >= cutoff(for: day, calendar: calendar), !awarded.contains(PipGoRingTracker.dayKey(day, calendar: calendar)) {
                days.append(day)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }
}
