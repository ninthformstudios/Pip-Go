import SwiftUI

private enum FieldRecordPage: Identifiable {
    case quest(FieldQuest), workshop(Workshop), note, agenda, reminders, lastSession
    var id: String {
        switch self {
        case .lastSession: return "lastSession"
        case .quest(let item): return "q" + item.id.uuidString
        case .workshop(let item): return "w" + item.id.uuidString
        case .note: return "note"
        case .agenda: return "agenda"
        case .reminders: return "reminders"
        }
    }
}

struct FieldDataView: View {
    @AppStorage("pipgo.fieldNote") private var quickNote = ""
    let section: String
    @EnvironmentObject private var store: FieldJournalStore
    @EnvironmentObject private var activity: PipGoActivityStore
    @State private var page: FieldRecordPage?
    @State private var showFinished = false
    @State private var selectedID: UUID?
    /// The quest being browsed (not tracked), kept across visits so returning restores the same place.
    @AppStorage("pipgo.quest.browsing") private var browsing = ""
    @AppStorage("pipgo.quest.tracked") private var trackedQuest = ""

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                if let issue = store.issue {
                    Text(issue)
                    PipGoSelectionRow(title: "Reload journal", action: store.reload)
                }
                switch section {
                case "WORKSHOPS": workshops
                case "STATS": statistics
                case "LOGS": logs
                default: quests
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: selectedID) { _, id in
            // Keep the Crown-selected quest (title, clip, objective) on screen.
            guard let id, section != "WORKSHOPS" else { return }
            if section == "QUESTS" { browsing = id.uuidString }
            withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id, anchor: .center) }
        }
        .onAppear {
            // Returning to QUESTS restores the browsed quest in view (no animation, no tick).
            if section == "QUESTS", let id = UUID(uuidString: browsing) { proxy.scrollTo(id, anchor: .center) }
        }
        }
        .font(.system(.caption2, design: .monospaced))
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .sheet(item: $page) { destination in PipGoSheet {
            switch destination {
            case .quest(let draft): QuestEditor(draft: draft)
            case .workshop(let draft): WorkshopEditor(draft: draft)
            case .note: JournalNoteEditor()
            case .agenda: WatchAgenda(reminders: false).privacySensitive()
            case .reminders: WatchAgenda(reminders: true).privacySensitive()
            case .lastSession:
                PipGoCrashReport(report: PipGoCrashLog.previousRun ?? "", title: "LAST SESSION",
                                 note: "The previous run of PIP-GO: screens, memory and any crash message.") { page = nil }
            }
        } }
        .privacySensitive()
    }

    @ViewBuilder private var quests: some View {
        let items = store.journal.quests.filter { ($0.completed != nil) == showFinished }.sorted {
            if showFinished { return ($0.completed ?? .distantPast) > ($1.completed ?? .distantPast) }
            if $0.due == $1.due { return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            return ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture)
        }
        if items.isEmpty { Text(showFinished ? "No completed quests." : "No active quests.").padding(.vertical, 4) }
        let current = items.first { $0.id == (selectedID ?? UUID(uuidString: browsing)) } ?? items.first
        // One focusable container owns the Crown. (Modifiers on a ForEach apply to every row, which made each
        // row focusable with its own Crown binding and stole the Crown from the scroll view.)
        VStack(alignment: .leading, spacing: 2) {
        ForEach(items) { item in
            if item.id == current?.id {
                SelectedQuestRow(quest: item, tracked: item.id.uuidString == trackedQuest) { page = .quest(item) }
                    .id(item.id)
            } else {
                PipGoSelectionRow(title: item.title, value: rowValue(item)) {
                    withAnimation(.easeOut(duration: 0.12)) { selectedID = item.id }   // browsing never changes the tracked quest
                }
                .accessibilityIdentifier("pipgo.quest.row")
                .id(item.id)
            }
        }
        }
        // Pip-Boy dial: one Crown detent = one quest, native Crown haptic only. Browsing never tracks or completes.
        .pipGoCrownMenu(items.map(\.id), selection: Binding(get: { current?.id }, set: { selectedID = $0 }))
        // Quests first so the selected quest (title, clip, objective) is what shows on a 40 mm screen.
        PipGoSelectionRow(title: "+ New quest") { page = .quest(FieldQuest()) }
        PipGoSelectionRow(title: showFinished ? "Show active" : "Show completed",
                    value: String(store.journal.quests.filter { ($0.completed != nil) != showFinished }.count)) {
            showFinished.toggle()
        }
        PipGoDivider()
        // Today's calendar events as today's quests: a 6 PM workout shows up here, due at 6 PM, and earns XP when done.
        Toggle("Calendar quests", isOn: $activity.calendarQuestsEnabled)
            .font(TerminalRole.label.font)
            .accessibilityIdentifier("pipgo.calendar.quests")
        if activity.calendarQuestsEnabled {
            Text(calendarQuestStatus).font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                .lineLimit(2)
        }
        PipGoSelectionRow(title: "Calendar", value: "7d") { page = .agenda }
        PipGoSelectionRow(title: "Apple Reminders", value: "›") { page = .reminders }
    }

    private func rowValue(_ item: FieldQuest) -> String {
        if item.completed != nil { return "✓" }
        if item.id.uuidString == trackedQuest { return "◆" }
        if item.fromCalendar, let due = item.due { return due.formatted(.dateTime.hour().minute()) }   // today: the time
        return item.due?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }

    private var calendarQuestStatus: String {
        if !activity.calendarStatus.isEmpty, activity.calendarQuests == nil { return activity.calendarStatus }
        let count = store.journal.quests.filter { $0.fromCalendar && $0.completed == nil }.count
        return count == 0 ? "No open calendar events today" : "\(count) from today's calendar"
    }

    @ViewBuilder private var workshops: some View {
        PipGoSelectionRow(title: "+ New workshop") { page = .workshop(Workshop(title: "")) }
        if store.journal.projects.isEmpty { Text("Create a project, then assign quests to it.") }
        ForEach(store.journal.projects) { project in
            let tally = store.journal.milestones(project.id)
            PipGoSelectionRow(title: project.title, value: "\(tally.done)/\(tally.total)",
                        selected: project.id == (selectedID ?? store.journal.projects.first?.id)) {
                selectedID = project.id
                page = .workshop(project)
            }
        }
    }

    @ViewBuilder private var statistics: some View {
        let log = store.journal
        let completionCount = log.completions.count
        let recent = log.metrics().first { $0.name == "Agility" }?.value ?? 0
        LabeledContent("Active quests", value: String(log.quests.filter { $0.completed == nil }.count))
        LabeledContent("Completed", value: String(completionCount))
        LabeledContent("Last 7 days", value: String(recent))
        LabeledContent("Workshops", value: String(log.projects.count))
        PipGoDivider()
        Text("COMPLETIONS · 7 DAYS").bold()
        let today = Calendar.current.startOfDay(for: .now)
        ForEach(0..<7, id: \.self) { offset in
            if let day = Calendar.current.date(byAdding: .day, value: -offset, to: today) {
                let count = log.completions.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }.count
                LabeledContent(day.formatted(.dateTime.weekday(.abbreviated).month().day()), value: String(count))
            }
        }
    }

    @ViewBuilder private var logs: some View {
        TextField("Quick field note", text: $quickNote)
        PipGoSelectionRow(title: "+ Record field note") { page = .note }
        // Diagnostics for sideloaded installs: the previous run's record (screens, memory, any crash message).
        if PipGoCrashLog.previousRun != nil {
            PipGoSelectionRow(title: "Last session", value: "›") { page = .lastSession }
                .accessibilityIdentifier("pipgo.logs.lastsession")
        }
        if store.journal.entries.isEmpty { Text("Your field journal is empty.") }
        ForEach(store.journal.entries.reversed()) { entry in
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.kind.rawValue.uppercased() + " · " + entry.date.formatted(date: .abbreviated, time: .shortened))
                    .foregroundStyle(PipGoDesignSystem.phosphorBright)
                Text(entry.text)
                PipGoDivider()
            }.padding(.vertical, 3)
        }
    }
}

/// The selected quest: title left, its clip right, objective below. Tapping opens the quest.
private struct SelectedQuestRow: View {
    let quest: FieldQuest
    let tracked: Bool
    let open: () -> Void

    private var objective: String {
        if let text = quest.objective, !text.isEmpty { return text }
        if quest.fromCalendar, let due = quest.due { return "Today " + due.formatted(.dateTime.hour().minute()) + " · Calendar" }
        if let due = quest.due { return "Due " + due.formatted(.dateTime.month(.abbreviated).day()) }
        return "No objective set"
    }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top, spacing: 4) {
                    // Fallout 4 style: only the title carries the bright highlight; the clip plays on the dark screen.
                    VStack(alignment: .leading, spacing: 1) {
                        Text(quest.title).font(.system(size: 13, weight: .bold)).lineLimit(2)
                            .foregroundStyle(PipGoDesignSystem.screen)
                            .padding(.horizontal, 3).padding(.vertical, 2)
                            .background(PipGoDesignSystem.selection)
                        if tracked { Text("◆ TRACKED").font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.phosphorDim) }
                    }
                    Spacer(minLength: 2)
                    QuestClipView(quest: quest, height: 40)   // the 40 mm quest area is ~62 pt tall
                }
                Text(objective).font(.system(size: 11)).lineLimit(2)
                    .foregroundStyle(PipGoDesignSystem.phosphor)
                    .accessibilityIdentifier("pipgo.quest.objective")
            }
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) { Rectangle().fill(PipGoDesignSystem.phosphor).frame(width: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pipgo.quest.selected")
        .accessibilityHint("Opens the quest")
    }
}
