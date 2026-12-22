import SwiftUI

private enum FieldRecordPage: Identifiable {
    case quest(FieldQuest), workshop(Workshop), note, lastSession
    var id: String {
        switch self {
        case .lastSession: return "lastSession"
        case .quest(let item): return "q" + item.id.uuidString
        case .workshop(let item): return "w" + item.id.uuidString
        case .note: return "note"
        }
    }
}

/// DATA: QUESTS, WORKSHOPS, STATS and LOGS, in one look (0.9.9): bold rows for what you can open, dim condensed
/// lines for everything else, one "+" row per list. Calendar, Reminders and the other apps live in INV › COMMS.
struct FieldDataView: View {
    /// The old LOGS quick-note field (until 0.9.8); anything left in it becomes a log entry.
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
        .font(TerminalRole.caption.font)
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .onAppear(perform: keepQuickNote)
        .sheet(item: $page) { destination in PipGoSheet {
            switch destination {
            case .quest(let draft): QuestEditor(draft: draft)
            case .workshop(let draft): WorkshopEditor(draft: draft)
            case .note: JournalNoteEditor()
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
        if items.isEmpty { note(showFinished ? "No completed quests." : "No active quests.") }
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
        PipGoSelectionRow(title: showFinished ? "Active" : "Completed",
                          value: String(store.journal.quests.filter { ($0.completed != nil) != showFinished }.count),
                          dim: true) {
            showFinished.toggle()
        }
        .accessibilityIdentifier("pipgo.quests.finished")
        PipGoDivider()
        // Today's calendar events as today's quests: a 6 PM workout shows up here, due at 6 PM, and earns XP when done.
        Toggle("Calendar quests", isOn: $activity.calendarQuestsEnabled)
            .font(TerminalRole.label.font)
            .accessibilityIdentifier("pipgo.calendar.quests")
        if activity.calendarQuestsEnabled { note(calendarQuestStatus) }
    }

    /// A dim condensed line: empty lists, status and hints, the same on every DATA screen.
    private func note(_ text: String) -> some View {
        Text(text).font(TerminalRole.caption.font).foregroundStyle(PipGoDesignSystem.phosphorDim)
            .lineLimit(3).padding(.horizontal, 4).padding(.vertical, 3)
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
        let projects = store.journal.projects
        if projects.isEmpty { note("No workshops yet. A workshop groups quests into one project.") }
        ForEach(projects) { project in
            let tally = store.journal.milestones(project.id)
            PipGoSelectionRow(title: project.title, value: "\(tally.done)/\(tally.total)",
                              selected: project.id == (selectedID ?? projects.first?.id)) {
                selectedID = project.id
                page = .workshop(project)
            }
        }
        PipGoSelectionRow(title: "+ New workshop") { page = .workshop(Workshop(title: "")) }
    }

    /// The journal at a glance: four readouts and the last seven days as bars.
    @ViewBuilder private var statistics: some View {
        let log = store.journal
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = (0 ..< 7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let counts = days.map { day in log.completions.filter { calendar.isDate($0.date, inSameDayAs: day) }.count }
        // Two readouts a row, so the week of bars shows on a 40 mm screen without scrolling.
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 12) {
                PipGoStatusIndicator(name: "ACTIVE", value: String(log.quests.filter { $0.completed == nil }.count))
                PipGoStatusIndicator(name: "DONE", value: String(log.completions.count))
            }
            HStack(spacing: 12) {
                PipGoStatusIndicator(name: "SHOPS", value: String(log.projects.count))
                PipGoStatusIndicator(name: "NOTES", value: String(log.entries.filter { $0.kind == .note }.count))
            }
            PipGoStatusIndicator(name: "LAST 7 DAYS", value: String(counts.reduce(0, +)))
            WeekBars(counts: counts, labels: days.map { $0.formatted(.dateTime.weekday(.narrow)) })
                .accessibilityIdentifier("pipgo.stats.week")
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder private var logs: some View {
        PipGoSelectionRow(title: "+ New log entry") { page = .note }
            .accessibilityIdentifier("pipgo.logs.new")
        let entries = Array(store.journal.entries.reversed())
        if entries.isEmpty { note("Nothing logged yet. Quests you finish and notes you add show up here.") }
        ForEach(entries) { entry in
            VStack(alignment: .leading, spacing: 1) {
                // One line: "COMPLETION   Dec 18 6:18 AM".
                HStack(spacing: 4) {
                    Text(entry.kind.rawValue.uppercased())
                    Spacer(minLength: 2)
                    Text(entry.date.formatted(.dateTime.month(.abbreviated).day()) + " " + entry.date.formatted(.dateTime.hour().minute()))
                }
                .font(TerminalRole.caption.font).foregroundStyle(PipGoDesignSystem.phosphorDim)
                .lineLimit(1).minimumScaleFactor(0.75)
                Text(entry.text).font(TerminalRole.label.font).lineLimit(3)
            }
            .padding(.horizontal, 4).padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { PipGoDivider() }
            .accessibilityElement(children: .combine)
        }
        // Diagnostics for sideloaded installs: the previous run's record (screens, memory, any crash message).
        if PipGoCrashLog.previousRun != nil {
            PipGoSelectionRow(title: "Last session", value: "›", dim: true) { page = .lastSession }
                .accessibilityIdentifier("pipgo.logs.lastsession")
        }
    }

    /// Until 0.9.8 LOGS had a free quick-note field beside the journal; what was left in it is kept as an entry.
    private func keepQuickNote() {
        let text = quickNote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if store.update({ $0.addNote(text) }) { quickNote = "" }
    }
}

/// Seven small bars, oldest left, each day's completions against the busiest day; a day with none shows a stub.
private struct WeekBars: View {
    let counts: [Int]
    let labels: [String]

    var body: some View {
        let top = CGFloat(max(counts.max() ?? 0, 1))
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(counts.indices, id: \.self) { i in
                VStack(spacing: 1) {
                    Rectangle().fill(counts[i] > 0 ? PipGoDesignSystem.phosphor : PipGoDesignSystem.rule)
                        .frame(height: max(2, 13 * CGFloat(counts[i]) / top))
                    Text(labels[i]).font(.system(size: 8, weight: .bold).width(.condensed))
                        .foregroundStyle(PipGoDesignSystem.phosphorDim)
                }
                .frame(maxWidth: .infinity, alignment: .bottom)
            }
        }
        .frame(height: 25, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Completions, last 7 days")
        .accessibilityValue(counts.map(String.init).joined(separator: ", "))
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
