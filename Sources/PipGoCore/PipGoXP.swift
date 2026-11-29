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

    var total: Int {
        quests * Self.perQuest + notes * Self.perNote + perks * Self.perPerk + achievements * Self.perAchievement + bonus
    }

    var level: PipGoLevel { PipGoLevel(totalXP: total) }

    struct Line: Hashable, Sendable {
        var title: String
        var count: Int
        var each: Int
    }

    /// Rows for the LEVEL sheet: what was done, how many times, XP each.
    var lines: [Line] {
        [.init(title: "Quests completed", count: quests, each: Self.perQuest),
         .init(title: "Field notes", count: notes, each: Self.perNote),
         .init(title: "Perks earned", count: perks, each: Self.perPerk),
         .init(title: "Achievements", count: achievements, each: Self.perAchievement)]
            + (bonus > 0 ? [.init(title: "Test XP", count: 1, each: bonus)] : [])
    }
}
