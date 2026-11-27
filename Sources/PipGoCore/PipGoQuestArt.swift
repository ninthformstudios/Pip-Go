import Foundation

/// Stable animation assignment for DATA › QUESTS. Stored on the quest when it is created (or first loaded),
/// so scrolling, relaunching or renaming keeps it. Order: explicit clip > category clip > neutral clip.
enum PipGoQuestArt {
    /// Category keywords (whole words, lower-case). First match wins, in this order.
    static let categories: [(String, [String])] = [
        ("fitness", ["gym", "run", "running", "workout", "walk", "lift", "train", "training", "yoga", "bike", "swim", "exercise", "steps"]),
        ("health", ["doctor", "dentist", "medicine", "pill", "pills", "appointment", "therapy", "clinic", "vitamins", "sleep"]),
        ("study", ["read", "study", "learn", "class", "book", "homework", "exam", "course", "research", "write", "practice"]),
        ("work", ["work", "meeting", "email", "report", "project", "client", "deadline", "office", "invoice", "call"]),
        ("errands", ["buy", "shop", "shopping", "groceries", "pay", "bill", "bank", "return", "order", "pick"]),
        ("travel", ["trip", "drive", "flight", "travel", "visit", "pack", "hotel", "airport", "commute"]),
        ("home", ["clean", "laundry", "cook", "fix", "repair", "garden", "dishes", "trash", "vacuum", "organize"]),
        ("social", ["friend", "family", "party", "birthday", "date", "text", "meet", "dinner", "mom", "dad"]),
    ]

    static func category(title: String, objective: String?) -> String? {
        let words = Set((title + " " + (objective ?? "")).lowercased().split { !$0.isLetter }.map(String.init))
        return categories.first { _, keys in keys.contains(where: words.contains) }?.0
    }

    /// The slot a new quest gets automatically.
    static func automaticSlot(title: String, objective: String?) -> String {
        category(title: title, objective: objective).map { "quest.category." + $0 } ?? "quest.neutral"
    }

    /// An explicit clip chosen by the wearer is stored as "clip:<file name>".
    static func explicitSlot(file: String) -> String { "clip:" + file }

    /// Stable choice within a slot's clips, keyed by the quest's id (FNV-1a; identical on every launch).
    static func index(for id: UUID, count: Int) -> Int {
        guard count > 1 else { return 0 }
        var h: UInt64 = 0xcbf29ce484222325
        for b in id.uuidString.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return Int(h % UInt64(count))
    }
}

/// Wrist-raise surprises on STAT › STATUS. Production odds: 1 in 4 per eligible return, at least 60 s apart,
/// shuffle-bag order without repeats until the pool is exhausted.
struct PipGoSurprise: Codable, Equatable, Sendable {
    static let odds = 0.25
    static let minimumGap: TimeInterval = 60
    /// A return only counts after the scene was inactive at least this long (wrist down, not a flicker).
    static let minimumInactive: TimeInterval = 2

    private(set) var lastPlayed: Date?
    private(set) var bag: [String] = []
    private(set) var pool: [String] = []

    /// Eligible: STATUS was already showing, this is not the first activation since launch, and the scene had
    /// been inactive (not merely redrawn or switched tab).
    static func isEligible(statusWasShowing: Bool, firstActivationSinceLaunch: Bool, inactiveFor: TimeInterval?, reduceMotion: Bool) -> Bool {
        guard statusWasShowing, !firstActivationSinceLaunch, !reduceMotion, let inactiveFor else { return false }
        return inactiveFor >= minimumInactive
    }

    /// Returns the clip to play, or nil. `random` supplies values in 0..<1 (injected for tests).
    mutating func roll(pool newPool: [String], now: Date, odds: Double = PipGoSurprise.odds, gap: TimeInterval = PipGoSurprise.minimumGap,
                       random: () -> Double) -> String? {
        guard !newPool.isEmpty else { return nil }
        if let lastPlayed, now.timeIntervalSince(lastPlayed) < gap { return nil }
        guard random() < odds else { return nil }
        if newPool != pool { pool = newPool; bag = [] }
        if bag.isEmpty {
            var shuffled = pool
            for i in stride(from: shuffled.count - 1, to: 0, by: -1) {
                let j = Int(random() * Double(i + 1)) % (i + 1)
                shuffled.swapAt(i, j)
            }
            bag = shuffled
        }
        lastPlayed = now
        return bag.removeFirst()
    }
}
