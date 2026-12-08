import SwiftUI

/// A quest. An existing active quest opens as a read-only view (complete it, track it, or choose Edit), so a tap
/// meant to finish it can never change its title or objective; the form appears only after Edit, and for new quests.
struct QuestEditor: View {
    @EnvironmentObject private var store: FieldJournalStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: FieldQuest
    /// nil until first shown: new quests start in the form, saved ones in the read-only view.
    @State private var editing: Bool?
    @State private var confirmRemoval = false
    @State private var confirmComplete = false
    @AppStorage("pipgo.quest.tracked") private var trackedQuest = ""
    private var clipFiles: [String] {
        OwnerArtCatalog.shared.importedSources      // files only; the built-in rope loop is not a quest clip
    }

    init(draft: FieldQuest) { _draft = State(initialValue: draft) }

    private var saved: Bool { store.journal.quests.contains { $0.id == draft.id } }
    /// The stored quest (the draft may hold unsaved edits).
    private var stored: FieldQuest { store.journal.quests.first { $0.id == draft.id } ?? draft }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if draft.completed != nil {
                    completedView
                } else if editing ?? !saved {
                    form
                } else {
                    questView
                }
                if let issue = store.issue { Text(issue) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .journalSheet()
        .alert("Complete this quest?", isPresented: $confirmComplete) {
            Button("Complete") { complete() }
            Button("Cancel", role: .cancel) {}
        } message: { Text(stored.title) }
        .alert("Remove this quest?", isPresented: $confirmRemoval) {
            Button("Remove", role: .destructive) {
                if store.update({ $0.removeQuest(draft.id) }) { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Past log entries are kept.") }
    }

    // MARK: Read-only quest (complete, track, edit)

    @ViewBuilder private var questView: some View {
        let quest = stored
        Text("ACTIVE QUEST").font(.system(size: 10, weight: .bold).width(.condensed))
            .foregroundStyle(PipGoDesignSystem.phosphorDim)
        HStack(alignment: .top, spacing: 4) {
            Text(quest.title).font(.system(size: 15, weight: .bold).width(.condensed))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("pipgo.quest.title")
            Spacer(minLength: 2)
            QuestClipView(quest: quest, height: 44)
        }
        if let objective = quest.objective, !objective.isEmpty {
            Text(objective).fixedSize(horizontal: false, vertical: true)
        }
        Group {
            if quest.fromCalendar {
                Text("FROM CALENDAR · TODAY " + (quest.due?.formatted(.dateTime.hour().minute()) ?? ""))
                    .accessibilityIdentifier("pipgo.quest.calendar")
            } else if let due = quest.due {
                Text("DUE " + due.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()).uppercased()
                     + (quest.cadence == .once ? "" : " · " + quest.cadence.rawValue.uppercased()))
            } else if quest.cadence != .once {
                Text("REPEATS " + quest.cadence.rawValue.uppercased())
            }
            if let project = store.journal.projects.first(where: { $0.id == quest.projectID }) {
                Text("WORKSHOP · " + project.title.uppercased())
            }
        }
        .font(.system(size: 10).width(.condensed)).foregroundStyle(PipGoDesignSystem.phosphorDim)
        PipGoSelectionRow(title: "Complete quest", value: "✓", selected: true) { confirmComplete = true }
            .accessibilityIdentifier("pipgo.quest.complete")
        Toggle("Track this quest", isOn: Binding(get: { trackedQuest == draft.id.uuidString },
                                                 set: { trackedQuest = $0 ? draft.id.uuidString : "" }))
            .accessibilityIdentifier("pipgo.quest.track")
        PipGoSelectionRow(title: "Edit quest", value: "›") { draft = stored; editing = true }
            .accessibilityIdentifier("pipgo.quest.edit")
        PipGoSelectionRow(title: "Close") { dismiss() }
    }

    @ViewBuilder private var completedView: some View {
        Text("COMPLETED QUEST").bold()
        Text(draft.title).fixedSize(horizontal: false, vertical: true)
        if let objective = draft.objective, !objective.isEmpty { Text(objective).fixedSize(horizontal: false, vertical: true) }
        if let done = draft.completed { Text(done.formatted(date: .abbreviated, time: .shortened)) }
        PipGoSelectionRow(title: "Remove quest") { confirmRemoval = true }
        PipGoSelectionRow(title: "Close") { dismiss() }
    }

    // MARK: Form (new quest, or Edit)

    @ViewBuilder private var form: some View {
        Text(saved ? "EDIT QUEST" : "NEW QUEST").bold()
        if draft.fromCalendar {
            // Title and time follow the calendar event; change them in Calendar.
            Text(draft.title).bold().fixedSize(horizontal: false, vertical: true)
            Text("FROM CALENDAR · TODAY " + (draft.due?.formatted(.dateTime.hour().minute()) ?? ""))
                .font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.phosphorDim)
        } else {
            TextField("Quest title", text: $draft.title, axis: .vertical).lineLimit(1...3)
        }
        TextField("Objective (optional)", text: Binding(get: { draft.objective ?? "" }, set: { draft.objective = $0 }),
                  axis: .vertical).lineLimit(1...4)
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
        if !clipFiles.isEmpty {
            Picker("Animation", selection: Binding(get: { draft.art?.hasPrefix("clip:") == true ? draft.art! : "auto" },
                                                   set: { draft.art = $0 == "auto" ? PipGoQuestArt.automaticSlot(title: draft.title, objective: draft.objective) : $0 })) {
                Text("Automatic").tag("auto")
                ForEach(clipFiles, id: \.self) { Text($0.replacingOccurrences(of: ".gif", with: "")).tag(PipGoQuestArt.explicitSlot(file: $0)) }
            }
        }
        if saved {
            PipGoSelectionRow(title: "Done", selected: true) { saveEdits() }.disabled(blank)
                .accessibilityIdentifier("pipgo.quest.save")
            PipGoSelectionRow(title: "Cancel") { draft = stored; editing = false }
            PipGoSelectionRow(title: "Remove quest") { confirmRemoval = true }
        } else {
            PipGoSelectionRow(title: "Save quest", selected: true) { saveNew() }.disabled(blank)
                .accessibilityIdentifier("pipgo.quest.save")
            PipGoSelectionRow(title: "Cancel") { dismiss() }
        }
    }

    private var blank: Bool { draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func saveNew() {
        if store.update({ $0.saveQuest(draft) }) { dismiss() }
    }

    /// Edits go back to the quest view, so the result can be checked before closing.
    private func saveEdits() {
        if store.update({ $0.saveQuest(draft) }) { draft = stored; editing = false }
    }

    private func complete() {
        var next: UUID?
        if store.update({ journal in next = journal.complete(draft.id) }) {
            // Tracking follows a repeating quest to its next occurrence; a finished one-off is no longer tracked.
            if trackedQuest == draft.id.uuidString { trackedQuest = next?.uuidString ?? "" }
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
    /// Condensed terminal lettering at footnote size: the old monospaced caption was wider than the system
    /// text fields and pickers it sat in, so titles and objectives were cut off ("Run 2 km befor…").
    func journalSheet() -> some View {
        self.font(.system(.footnote).width(.condensed))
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
