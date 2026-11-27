import SwiftUI

private enum FieldRecordPage: Identifiable {
    case quest(FieldQuest), workshop(Workshop), note, agenda, reminders
    var id: String {
        switch self {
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
    @State private var page: FieldRecordPage?
    @State private var showFinished = false
    @State private var selectedID: UUID?
    @AppStorage("pipgo.quest.tracked") private var trackedQuest = ""

    var body: some View {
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
        .font(.system(.caption2, design: .monospaced))
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .sheet(item: $page) { destination in
            switch destination {
            case .quest(let draft): QuestEditor(draft: draft)
            case .workshop(let draft): WorkshopEditor(draft: draft)
            case .note: JournalNoteEditor()
            case .agenda: WatchAgenda(reminders: false).privacySensitive()
            case .reminders: WatchAgenda(reminders: true).privacySensitive()
            }
        }
        .privacySensitive()
    }

    @ViewBuilder private var quests: some View {
        PipGoSelectionRow(title: "+ New quest") { page = .quest(FieldQuest()) }
        PipGoSelectionRow(title: showFinished ? "Show active" : "Show completed",
                    value: String(store.journal.quests.filter { ($0.completed != nil) != showFinished }.count)) {
            showFinished.toggle()
        }
        let items = store.journal.quests.filter { ($0.completed != nil) == showFinished }.sorted {
            if showFinished { return ($0.completed ?? .distantPast) > ($1.completed ?? .distantPast) }
            if $0.due == $1.due { return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            return ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture)
        }
        if items.isEmpty { Text(showFinished ? "No completed quests." : "No active quests.").padding(.vertical, 4) }
        let current = items.first { $0.id == selectedID } ?? items.first
        ForEach(items) { item in
            if item.id == current?.id {
                // Selected quest: title left, its clip right, objective below. One animated clip at a time.
                Button { page = .quest(item) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .top, spacing: 4) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title).font(.system(size: 14, weight: .bold)).lineLimit(3)
                                    .foregroundStyle(PipGoDesignSystem.screen)
                                if item.id.uuidString == trackedQuest {
                                    Text("◆ TRACKED").font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.screen.opacity(0.8))
                                }
                            }
                            Spacer(minLength: 2)
                            QuestClipView(quest: item)
                        }
                        Text(item.objective.flatMap { $0.isEmpty ? nil : $0 } ?? (item.due.map { "Due " + $0.formatted(.dateTime.month(.abbreviated).day()) } ?? "No objective set"))
                            .font(.system(size: 11)).lineLimit(3)
                            .foregroundStyle(PipGoDesignSystem.screen.opacity(0.85))
                            .accessibilityIdentifier("pipgo.quest.objective")
                    }
                    .padding(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PipGoDesignSystem.selection)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pipgo.quest.selected")
                .accessibilityHint("Opens the quest")
                .id(item.id)
            } else {
                PipGoSelectionRow(title: item.title,
                                  value: item.completed != nil ? "✓" : (item.id.uuidString == trackedQuest ? "◆" : item.due?.formatted(.dateTime.month(.abbreviated).day()) ?? "")) {
                    withAnimation(.easeOut(duration: 0.12)) { selectedID = item.id }   // browsing never changes the tracked quest
                }
                .accessibilityIdentifier("pipgo.quest.row")
                .id(item.id)
            }
        }
        .focusable(!items.isEmpty)
        .digitalCrownRotation(Binding(get: { Double(items.firstIndex { $0.id == current?.id } ?? 0) },
                                      set: { value in
                                          let i = min(max(Int(value.rounded()), 0), max(items.count - 1, 0))
                                          if items.indices.contains(i), items[i].id != current?.id { selectedID = items[i].id }
                                      }),
                              from: 0, through: Double(max(items.count - 1, 0)), by: 1,
                              sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        PipGoDivider()
        PipGoSelectionRow(title: "Calendar", value: "7d") { page = .agenda }
        PipGoSelectionRow(title: "Apple Reminders", value: "›") { page = .reminders }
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
