import Foundation

enum QuestRepeat: String, Codable, CaseIterable {
    case once, daily, weekly
}

struct FieldQuest: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var objective: String?
    var projectID: UUID?
    var due: Date?
    var cadence: QuestRepeat
    var completed: Date?
    /// Animation assignment: "clip:<file>" (explicit), "quest.category.<name>" or "quest.neutral". Set once.
    var art: String?
    /// Where the quest came from: nil = written on the watch; "calendar:<yyyy-MM-dd>:<event id>" = one of
    /// today's calendar events (kept in step with Calendar by `syncCalendar`).
    var source: String?

    var fromCalendar: Bool { source?.hasPrefix(FieldJournal.calendarPrefix) == true }

    init(id: UUID = UUID(), title: String = "", objective: String? = nil, projectID: UUID? = nil,
         due: Date? = nil, cadence: QuestRepeat = .once, completed: Date? = nil, art: String? = nil, source: String? = nil) {
        self.id = id
        self.title = title
        self.objective = objective
        self.projectID = projectID
        self.due = due
        self.cadence = cadence
        self.completed = completed
        self.art = art
        self.source = source
    }
}

struct Workshop: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
}

struct JournalEntry: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case quest, completion, workshop, note }
    var id = UUID()
    var date: Date
    var kind: Kind
    var text: String
}

struct JournalMetric: Identifiable {
    let name: String
    let value: Int
    let unit: String
    let symbol: String
    let detail: String
    var id: String { name }
}

struct JournalPerk: Identifiable {
    let name: String
    let symbol: String
    let count: Int
    let goal: Int
    let detail: String
    var earned: Bool { count >= goal }
    var id: String { name }
}

/// One of today's calendar events, as `syncCalendar` needs it.
struct CalendarQuestEvent: Equatable, Sendable {
    var id: String
    var title: String
    var start: Date
    var isAllDay: Bool
}

/// Private, device-local records. Calendar event titles enter it only when the wearer turns on
/// "Calendar quests" (today's events become today's quests); they stay on the watch.
struct FieldJournal: Codable, Equatable {
    private(set) var quests: [FieldQuest] = []
    private(set) var projects: [Workshop] = []
    private(set) var entries: [JournalEntry] = []
    /// Calendar quests the wearer removed today, so the next sync does not bring them back. Optional so
    /// journals saved before calendar quests still decode.
    private(set) var hiddenCalendarQuests: [String]?

    static let calendarPrefix = "calendar:"

    static func calendarDayKey(_ day: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        func padded(_ value: Int?, _ width: Int) -> String {
            let digits = String(value ?? 0)
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        return padded(c.year, 4) + "-" + padded(c.month, 2) + "-" + padded(c.day, 2)
    }

    /// Makes today's calendar events today's quests: one quest per event (a repeating event gives a new quest
    /// each day), due at the event's start. Titles and times follow later changes in Calendar until the quest is
    /// completed. Open calendar quests from earlier days, and ones whose event was deleted, are removed; completed
    /// ones from earlier days are tidied away too (their completions stay in the log, so XP and stats keep them).
    /// Nothing is logged and no celebration plays for imports. Returns true if anything changed.
    @discardableResult
    mutating func syncCalendar(_ events: [CalendarQuestEvent], day: Date = .now, calendar: Calendar = .current) -> Bool {
        let key = Self.calendarPrefix + Self.calendarDayKey(day, calendar: calendar) + ":"
        let before = self
        let hidden = (hiddenCalendarQuests ?? []).filter { $0.hasPrefix(key) }
        hiddenCalendarQuests = hidden.isEmpty ? nil : hidden
        var wanted: [String: CalendarQuestEvent] = [:]
        for event in events {
            let title = clean(event.title)
            guard !title.isEmpty else { continue }
            let source = key + event.id
            guard !hidden.contains(source), wanted[source] == nil else { continue }
            var e = event
            e.title = title
            e.start = event.isAllDay ? calendar.startOfDay(for: day) : event.start
            wanted[source] = e
        }
        quests.removeAll { quest in
            guard let source = quest.source, quest.fromCalendar else { return false }
            if !source.hasPrefix(key) { return true }                       // an earlier day
            return quest.completed == nil && wanted[source] == nil           // event deleted or moved off today
        }
        for i in quests.indices {
            guard let source = quests[i].source, let e = wanted.removeValue(forKey: source) else { continue }
            if quests[i].completed == nil {
                quests[i].title = e.title
                quests[i].due = e.start
            }
        }
        for (source, e) in wanted.sorted(by: { $0.value.start < $1.value.start }) {
            quests.append(FieldQuest(title: e.title, due: e.start, cadence: .once,
                                     art: PipGoQuestArt.automaticSlot(title: e.title, objective: nil), source: source))
        }
        return self != before
    }

    private func clean(_ text: String, limit: Int = 120) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(limit))
    }

    mutating func saveQuest(_ draft: FieldQuest, now: Date = .now) {
        var quest = draft
        quest.title = clean(quest.title)
        quest.objective = quest.objective.map { clean($0, limit: 500) }
        guard !quest.title.isEmpty else { return }
        if let existing = quests.first(where: { $0.id == quest.id }) {
            if quest.art == nil { quest.art = existing.art }
            if quest.source == nil { quest.source = existing.source }    // a calendar quest stays one when edited
        }
        if quest.art == nil { quest.art = PipGoQuestArt.automaticSlot(title: quest.title, objective: quest.objective) }
        if !projects.contains(where: { $0.id == quest.projectID }) { quest.projectID = nil }
        if let index = quests.firstIndex(where: { $0.id == quest.id }) {
            quest.completed = quests[index].completed
            guard quests[index] != quest else { return }
            quests[index] = quest
            log(.quest, "Edited · " + quest.title, now)
        } else {
            quest.completed = nil
            quests.append(quest)
            log(.quest, "Added · " + quest.title, now)
        }
    }

    /// Marks a quest complete. For a repeating quest, returns the id of the next occurrence (so tracking can follow).
    @discardableResult
    mutating func complete(_ id: UUID, now: Date = .now, calendar: Calendar = .current) -> UUID? {
        guard let index = quests.firstIndex(where: { $0.id == id }), quests[index].completed == nil else { return nil }
        quests[index].completed = now
        let quest = quests[index]
        log(.completion, quest.title, now)
        guard quest.cadence != .once else { return nil }
        // Keep the original recurrence day. Skip missed occurrences without creating a backlog.
        let anchor = calendar.startOfDay(for: quest.due ?? now)
        let elapsed = max(0, calendar.dateComponents([.day], from: anchor, to: calendar.startOfDay(for: now)).day ?? 0)
        let period = quest.cadence == .daily ? 1 : 7
        let next = calendar.date(byAdding: .day, value: (elapsed / period + 1) * period, to: anchor)
        let occurrence = FieldQuest(title: quest.title, objective: quest.objective, projectID: quest.projectID,
                                    due: next, cadence: quest.cadence, art: quest.art)
        quests.append(occurrence)
        return occurrence.id
    }

    /// Gives quests saved before animation assignment a stable automatic clip. Returns true if anything changed.
    @discardableResult
    mutating func assignMissingArt() -> Bool {
        var changed = false
        for i in quests.indices where quests[i].art == nil {
            quests[i].art = PipGoQuestArt.automaticSlot(title: quests[i].title, objective: quests[i].objective)
            changed = true
        }
        return changed
    }

    mutating func removeQuest(_ id: UUID, now: Date = .now) {
        guard let index = quests.firstIndex(where: { $0.id == id }) else { return }
        let quest = quests.remove(at: index)
        if quest.fromCalendar, let source = quest.source {
            hiddenCalendarQuests = (hiddenCalendarQuests ?? []) + [source]   // stays removed until tomorrow
            return
        }
        log(.quest, "Removed · " + quest.title, now)
    }

    mutating func saveProject(_ draft: Workshop, now: Date = .now) {
        let name = clean(draft.title)
        guard !name.isEmpty else { return }
        let project = Workshop(id: draft.id, title: name)
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            guard projects[index] != project else { return }
            projects[index] = project
        } else { projects.append(project) }
        log(.workshop, name, now)
    }

    mutating func removeProject(_ id: UUID, now: Date = .now) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        let title = projects.remove(at: index).title
        for i in quests.indices where quests[i].projectID == id { quests[i].projectID = nil }
        log(.workshop, "Removed · " + title, now)
    }

    mutating func addNote(_ text: String, now: Date = .now) {
        let note = clean(text, limit: 500)
        if !note.isEmpty { log(.note, note, now) }
    }

    private mutating func log(_ kind: JournalEntry.Kind, _ text: String, _ now: Date) {
        entries.append(JournalEntry(date: now, kind: kind, text: text))
    }

    var completions: [JournalEntry] { entries.filter { $0.kind == .completion } }

    func milestones(_ id: UUID) -> (done: Int, total: Int) {
        let work = quests.filter { $0.projectID == id }
        return (work.filter { $0.completed != nil }.count, work.count)
    }

    var perks: [JournalPerk] {
        let done = completions.count
        return [
            .init(name: "First Steps", symbol: "shoeprints.fill", count: done, goal: 1, detail: "Complete your first local quest."),
            .init(name: "Field Scribe", symbol: "pencil", count: entries.filter { $0.kind == .note }.count, goal: 3, detail: "Record three field notes in LOGS."),
            .init(name: "Finisher", symbol: "flag.checkered", count: done, goal: 10, detail: "Complete ten local quest occurrences.")
        ]
    }

    func metrics(now: Date = .now, calendar: Calendar = .current) -> [JournalMetric] {
        let done = completions
        let start = calendar.startOfDay(for: now)
        let week = calendar.date(byAdding: .day, value: -6, to: start) ?? start
        let due = quests.filter { $0.completed == nil && $0.due.map { calendar.isDate($0, inSameDayAs: now) } == true }
        return [
            .init(name: "Strength", value: done.count, unit: "done", symbol: "checkmark", detail: "All local quest completions recorded in your log."),
            .init(name: "Perception", value: due.count, unit: "due", symbol: "eye", detail: "Open quests due today on this watch."),
            .init(name: "Endurance", value: Set(done.map { calendar.startOfDay(for: $0.date) }).count, unit: "days", symbol: "calendar", detail: "Distinct days on which you finished a quest."),
            .init(name: "Charisma", value: projects.count, unit: "projects", symbol: "folder", detail: "Workshops currently in your local project list."),
            .init(name: "Intelligence", value: entries.filter { $0.kind == .note }.count, unit: "notes", symbol: "book", detail: "Field notes saved to your journal."),
            .init(name: "Agility", value: done.filter { $0.date >= week && $0.date <= now }.count, unit: "done / 7d", symbol: "bolt", detail: "Quest completions today and the previous six calendar days."),
            .init(name: "Luck", value: perks.filter(\.earned).count, unit: "perks", symbol: "star", detail: "Milestones you earned from recorded actions.")
        ]
    }
}
