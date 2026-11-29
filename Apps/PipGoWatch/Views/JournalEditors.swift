import SwiftUI

struct QuestEditor: View {
    @EnvironmentObject private var store: FieldJournalStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: FieldQuest
    @State private var confirmRemoval = false
    @AppStorage("pipgo.quest.tracked") private var trackedQuest = ""
    private var clipFiles: [String] {
        OwnerArtCatalog.shared.importedSources      // files only; the built-in rope loop is not a quest clip
    }

    init(draft: FieldQuest) { _draft = State(initialValue: draft) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                let saved = store.journal.quests.contains { $0.id == draft.id }
                let active = draft.completed == nil
                Text(saved ? (active ? "ACTIVE QUEST" : "COMPLETED QUEST") : "NEW QUEST").bold()
                if active {
                    if draft.fromCalendar {
                        // Title and time follow the calendar event; change them in Calendar.
                        Text(draft.title).bold()
                        Text("FROM CALENDAR · TODAY " + (draft.due?.formatted(.dateTime.hour().minute()) ?? ""))
                            .font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                            .accessibilityIdentifier("pipgo.quest.calendar")
                    } else {
                        TextField("Quest title", text: $draft.title)
                    }
                    TextField("Objective (optional)", text: Binding(get: { draft.objective ?? "" },
                                                                    set: { draft.objective = $0 }))
                    if !store.journal.projects.isEmpty {
                        Picker("Workshop", selection: $draft.projectID) {
                            Text("Unassigned").tag(nil as UUID?)
                            ForEach(store.journal.projects) { Text($0.title).tag(Optional($0.id)) }
                        }
                    }
                    if !draft.fromCalendar {
                        Toggle("Set due date", isOn: Binding(get: { draft.due != nil }, set: {
                            draft.due = $0 ? Calendar.current.startOfDay(for: .now) : nil
                        }))
                        if draft.due != nil {
                            DatePicker("Due", selection: Binding(get: { draft.due ?? .now },
                                                                  set: { draft.due = $0 }), displayedComponents: .date)
                        }
                        Picker("Repeat", selection: $draft.cadence) {
                            ForEach(QuestRepeat.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                        }
                    }
                    if saved {
                        Toggle("Track this quest", isOn: Binding(get: { trackedQuest == draft.id.uuidString },
                                                                 set: { trackedQuest = $0 ? draft.id.uuidString : "" }))
                            .accessibilityIdentifier("pipgo.quest.track")
                    }
                    if !clipFiles.isEmpty {
                        Picker("Animation", selection: Binding(get: { draft.art?.hasPrefix("clip:") == true ? draft.art! : "auto" },
                                                               set: { draft.art = $0 == "auto" ? PipGoQuestArt.automaticSlot(title: draft.title, objective: draft.objective) : $0 })) {
                            Text("Automatic").tag("auto")
                            ForEach(clipFiles, id: \.self) { Text($0.replacingOccurrences(of: ".gif", with: "")).tag(PipGoQuestArt.explicitSlot(file: $0)) }
                        }
                    }
                    PipGoSelectionRow(title: "Save quest", selected: true) { save(complete: false) }.disabled(blank)
                    if saved {
                        PipGoSelectionRow(title: "Mark complete", value: "✓") { save(complete: true) }.disabled(blank)
                    }
                } else {
                    Text(draft.title)
                    if let objective = draft.objective, !objective.isEmpty { Text(objective) }
                    if let done = draft.completed { Text(done.formatted(date: .abbreviated, time: .shortened)) }
                }
                if saved { PipGoSelectionRow(title: "Remove quest") { confirmRemoval = true } }
                if let issue = store.issue { Text(issue) }
                PipGoSelectionRow(title: "Close") { dismiss() }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .journalSheet()
        .alert("Remove this quest?", isPresented: $confirmRemoval) {
            Button("Remove", role: .destructive) {
                if store.update({ $0.removeQuest(draft.id) }) { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Past log entries are kept.") }
    }

    private var blank: Bool { draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func save(complete: Bool) {
        var next: UUID?
        if store.update({ journal in
            journal.saveQuest(draft)
            if complete { next = journal.complete(draft.id) }
        }) {
            // Tracking follows a repeating quest to its next occurrence; a finished one-off is no longer tracked.
            if complete, trackedQuest == draft.id.uuidString { trackedQuest = next?.uuidString ?? "" }
            dismiss()
        }
    }
}

struct WorkshopEditor: View {
    @EnvironmentObject private var store: FieldJournalStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Workshop
    @State private var confirmRemoval = false
    @State private var editQuest: FieldQuest?

    init(draft: Workshop) { _draft = State(initialValue: draft) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                let saved = store.journal.projects.contains { $0.id == draft.id }
                Text(saved ? "WORKSHOP" : "NEW WORKSHOP").bold()
                TextField("Project name", text: $draft.title)
                PipGoSelectionRow(title: "Save workshop", selected: true) {
                    if store.update({ $0.saveProject(draft) }) { dismiss() }
                }.disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if saved {
                    let tally = store.journal.milestones(draft.id)
                    if tally.total > 0 {
                        let fraction = Double(tally.done) / Double(tally.total)
                        Text("\(tally.done)/\(tally.total) milestones · " + fraction.formatted(.percent.precision(.fractionLength(0))))
                        PipGoProgressBar(value: fraction)
                        ForEach(store.journal.quests.filter { $0.projectID == draft.id }) { item in
                            PipGoSelectionRow(title: item.title, value: item.completed == nil ? "›" : "✓") { editQuest = item }
                        }
                    } else { Text("No milestones assigned.") }
                    PipGoSelectionRow(title: "+ Add milestone") { editQuest = FieldQuest(projectID: draft.id) }
                    PipGoSelectionRow(title: "Remove workshop") { confirmRemoval = true }
                }
                if let issue = store.issue { Text(issue) }
                PipGoSelectionRow(title: "Close") { dismiss() }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .journalSheet()
        .sheet(item: $editQuest) { quest in PipGoSheet { QuestEditor(draft: quest) } }
        .alert("Remove this workshop?", isPresented: $confirmRemoval) {
            Button("Remove", role: .destructive) {
                if store.update({ $0.removeProject(draft.id) }) { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Its quests stay in your quest list.") }
    }
}

struct JournalNoteEditor: View {
    @EnvironmentObject private var store: FieldJournalStore
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                Text("FIELD NOTE").bold()
                TextField("Note", text: $note)
                PipGoSelectionRow(title: "Record", selected: true) {
                    if store.update({ $0.addNote(note) }) { dismiss() }
                }.disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let issue = store.issue { Text(issue) }
                PipGoSelectionRow(title: "Cancel") { dismiss() }
            }
        }.journalSheet()
    }
}

extension View {
    func journalSheet() -> some View {
        self.font(.system(.caption, design: .monospaced))
            .foregroundStyle(PipGoDesignSystem.phosphor)
            .tint(PipGoDesignSystem.phosphor)
            .background(PipGoDesignSystem.screen)
            .privacySensitive()
    }
}

/// QUEST shortcut with nothing tracked: choose the quest to track (Crown or tap), or start a new one.
/// Choosing tracks it and opens it in place; the choice is made only by a tap, never by browsing.
struct QuestPicker: View {
    @EnvironmentObject private var store: FieldJournalStore
    @AppStorage("pipgo.quest.tracked") private var trackedQuest = ""
    @State private var highlighted: UUID?
    @State private var opened: FieldQuest?

    var body: some View {
        if let opened {
            QuestEditor(draft: opened)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("TRACK A QUEST").bold()
                        let active = store.journal.quests.filter { $0.completed == nil }
                            .sorted { ($0.due ?? .distantFuture, $0.title) < ($1.due ?? .distantFuture, $1.title) }
                        let current = highlighted ?? active.first?.id
                        if active.isEmpty { Text("No active quests yet.").padding(.vertical, 4) }
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(active) { quest in
                                PipGoSelectionRow(title: quest.title, value: quest.due?.formatted(.dateTime.month(.abbreviated).day()) ?? "",
                                                  selected: quest.id == current) {
                                    trackedQuest = quest.id.uuidString
                                    opened = quest
                                }
                                .id(quest.id)
                                .accessibilityIdentifier("pipgo.questpicker.row")
                            }
                        }
                        .pipGoCrownMenu(active.map(\.id), selection: Binding(get: { current }, set: { id in
                            highlighted = id
                            if let id { withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id, anchor: .center) } }
                        }))
                        PipGoSelectionRow(title: "+ New quest") { opened = FieldQuest() }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .journalSheet()
            .accessibilityIdentifier("pipgo.sheet.questpicker")
        }
    }
}
