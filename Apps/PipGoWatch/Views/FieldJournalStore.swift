import SwiftUI

@MainActor
final class FieldJournalStore: ObservableObject {
    @Published private(set) var journal = FieldJournal()
    @Published private(set) var issue: String?
    private var file: FieldJournalFile?
    private var loaded = false
    private let inMemory: Bool

    init(preview: FieldJournal? = nil) {
        inMemory = preview != nil
        if let preview {
            journal = preview
            loaded = true
        } else { reload() }
    }

    func reload() {
        guard !inMemory else { return }
        loaded = false
        do {
            let directory = try FileManager.default.url(for: .applicationSupportDirectory,
                                                        in: .userDomainMask,
                                                        appropriateFor: nil, create: true)
            let disk = FieldJournalFile(url: directory.appendingPathComponent("field-journal.json"))
            if var existing = try disk.load() {
                if existing.assignMissingArt() { try disk.save(existing) }   // older quests get a stable fallback clip
                journal = existing
            } else {
                var initial = FieldJournal()
                if let previous = UserDefaults.standard.string(forKey: "pipgo.fieldNote"),
                   !previous.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    initial.addNote(previous)
                    try disk.save(initial)
                }
                journal = initial
            }
            file = disk
            loaded = true
            issue = nil
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-pipgo-seed-quests"), journal.quests.isEmpty {
                update {
                    $0.saveQuest(FieldQuest(title: "Morning run", objective: "Run 2 km before breakfast"))
                    $0.saveQuest(FieldQuest(title: "Read the field manual", objective: "Finish chapter 3"))
                }
            }
            #endif
        } catch { issue = "Journal could not open. Unlock the watch and try again." }
    }

    /// Keeps today's calendar quests in step with Calendar. Saves only when something changed.
    func syncCalendar(_ events: [CalendarQuestEvent], day: Date) {
        guard loaded else { return }
        var next = journal
        guard next.syncCalendar(events, day: day) else { return }
        update { $0 = next }
    }

    @discardableResult
    func update(_ apply: (inout FieldJournal) -> Void) -> Bool {
        guard loaded else { return false }
        var next = journal
        apply(&next)
        do {
            if !inMemory {
                guard let file else { return false }
                try file.save(next)
            }
            journal = next
            issue = nil
            return true
        } catch {
            issue = "Changes could not be saved. Check available space and try again."
            return false
        }
    }
}
