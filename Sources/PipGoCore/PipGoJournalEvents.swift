import Foundation

/// Turns a change in the field journal (DATA quests, workshops, notes; STAT › SPECIAL stats; PERKS) into
/// STATUS celebrations. Each event names the owner-art slot it prefers, e.g. "stat.strength".
struct PipGoJournalEvent: Equatable, Sendable {
    let animation: PipGoAnimationID
    let slot: String
    let title: String

    static func detect(from old: FieldJournal, to new: FieldJournal, now: Date = .now) -> [PipGoJournalEvent] {
        var events: [PipGoJournalEvent] = []
        let oldDone = old.entries.filter { $0.kind == .completion }.count
        let newDone = new.entries.filter { $0.kind == .completion }.count
        if newDone > oldDone {
            let title = new.entries.last { $0.kind == .completion }?.text ?? "Quest complete"
            events.append(.init(animation: .questCompleted, slot: PipGoAnimationID.questCompleted.rawValue, title: title))
        }
        let oldIDs = Set(old.quests.map(\.id))
        // A repeating quest's next occurrence is created by completing it; that is not a new quest. Nor are
        // today's calendar events arriving as quests (they appear quietly, however many there are).
        if newDone == oldDone, let added = new.quests.first(where: { !oldIDs.contains($0.id) && !$0.fromCalendar }) {
            events.append(.init(animation: .questAdded, slot: PipGoAnimationID.questAdded.rawValue, title: "New quest · " + added.title))
        }
        if new.entries.filter({ $0.kind == .note }).count > old.entries.filter({ $0.kind == .note }).count {
            events.append(.init(animation: .noteRecorded, slot: PipGoAnimationID.noteRecorded.rawValue, title: "Field note saved"))
        }
        let oldProjects = Set(old.projects.map(\.id))
        if let project = new.projects.first(where: { !oldProjects.contains($0.id) }) {
            events.append(.init(animation: .workshopCreated, slot: PipGoAnimationID.workshopCreated.rawValue, title: "Workshop · " + project.title))
        }
        // SPECIAL: any stat that went up (Perception counts open quests due today, so it is excluded from rises).
        let before = Dictionary(old.metrics(now: now).map { ($0.name, $0.value) }, uniquingKeysWith: { a, _ in a })
        for metric in new.metrics(now: now) where metric.name != "Perception" && metric.value > (before[metric.name] ?? 0) {
            events.append(.init(animation: .statIncreased, slot: "stat." + metric.name.lowercased(),
                                title: metric.name + " " + String(metric.value)))
        }
        let earnedBefore = Set(old.perks.filter(\.earned).map(\.name))
        for perk in new.perks where perk.earned && !earnedBefore.contains(perk.name) {
            events.append(.init(animation: .perkEarned, slot: PipGoAnimationID.perkEarned.rawValue, title: "Perk · " + perk.name))
        }
        return coalesced(events)
    }

    /// One celebration per change. Completing a quest used to queue up to six clips (quest, Strength, Endurance,
    /// Agility, Luck, a perk) that cycled for ~50 s. The action the wearer took plays its clip once; stat rises and
    /// perks earned by the same change go into its caption.
    static let precedence: [PipGoAnimationID] = [.questCompleted, .workshopCreated, .noteRecorded, .questAdded, .perkEarned, .statIncreased]

    static func coalesced(_ events: [PipGoJournalEvent]) -> [PipGoJournalEvent] {
        guard let primary = events.min(by: { rank($0) < rank($1) }) else { return [] }
        let extras = events.filter { $0 != primary }.map(\.title)
        return [.init(animation: primary.animation, slot: primary.slot, title: ([primary.title] + extras).joined(separator: " · "))]
    }

    private static func rank(_ e: PipGoJournalEvent) -> Int { precedence.firstIndex(of: e.animation) ?? precedence.count }

    /// The SPECIAL stats, in order, with their art slots.
    static let specialSlots = ["strength", "perception", "endurance", "charisma", "intelligence", "agility", "luck"].map { "stat." + $0 }
}
