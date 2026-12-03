import SwiftUI

struct FieldAttributesView: View {
    let section: String
    @EnvironmentObject private var store: FieldJournalStore
    @EnvironmentObject private var wellness: PipGoWellnessStore
    @State private var metric: JournalMetric?
    @State private var perk: JournalPerk?
    @AppStorage("pipgo.special.highlight") private var highlighted = "Strength"
    @State private var configure = false
    @AppStorage("pipgo.hiddenMetrics") private var hidden = ""

    private var hiddenNames: Set<String> { Set(hidden.split(separator: "|").map(String.init)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 3) {
                if let issue = store.issue {
                    Text(issue)
                    PipGoSelectionRow(title: "Reload journal", action: store.reload)
                } else if section == "PERKS" {
                    FitnessAchievementsList(tracker: wellness.achievements)
                    PipGoDivider()
                    Text("FIELD JOURNAL").bold()
                    let awards = store.journal.perks
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(awards) { item in
                            Button { perk = item } label: {
                                VStack(spacing: 3) {
                                    PerkStamp(symbol: item.symbol, earned: item.earned)
                                    Text(item.name).multilineTextAlignment(.center)
                                    Text(item.earned ? "EARNED" : "\(min(item.count, item.goal))/\(item.goal)").monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                } else {
                    let visible = store.journal.metrics().filter { !hiddenNames.contains($0.name) }
                    let current = visible.contains(where: { $0.name == highlighted }) ? highlighted : visible.first?.name
                    // Pip-Boy dial: one Crown detent = one SPECIAL stat (native Crown haptic); tap opens it.
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(visible) { item in
                            PipGoSelectionRow(title: item.name, value: String(item.value), selected: item.name == current) {
                                highlighted = item.name
                                metric = item
                            }
                        }
                    }
                    .pipGoCrownMenu(visible.map(\.name), selection: Binding(get: { current }, set: { if let n = $0 { highlighted = n } }))
                    if visible.isEmpty { Text("All metrics hidden.") }
                    PipGoDivider()
                    PipGoSelectionRow(title: "Choose metrics", value: "›") { configure = true }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(.caption2, design: .monospaced))
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .sheet(item: $metric) { item in PipGoSheet {
            JournalDetail(title: item.name, symbol: item.symbol,
                          reading: "\(item.value) \(item.unit)", detail: item.detail, history: history(for: item),
                          artSlot: "stat." + item.name.lowercased())
        } }
        .sheet(item: $perk) { item in PipGoSheet {
            JournalDetail(title: item.name, symbol: item.symbol,
                          reading: item.earned ? "EARNED" : "\(item.count) / \(item.goal)",
                          detail: item.detail, history: nil, artSlot: PipGoAnimationID.perkEarned.rawValue)
        } }
        .sheet(isPresented: $configure) { PipGoSheet {
            ScrollView {
                VStack(alignment: .leading) {
                    Text("JOURNAL METRICS").bold()
                    ForEach(store.journal.metrics()) { item in
                        Toggle(item.name, isOn: Binding(get: { !hiddenNames.contains(item.name) }, set: { shows in
                            var names = hiddenNames
                            if shows { names.remove(item.name) } else { names.insert(item.name) }
                            hidden = names.sorted().joined(separator: "|")
                        }))
                    }
                    PipGoSelectionRow(title: "Done", selected: true) { configure = false }
                }
            }.journalSheet()
        } }
        .privacySensitive()
    }

    private func history(for item: JournalMetric) -> String? {
        let kind: JournalEntry.Kind
        switch item.name {
        case "Strength", "Endurance", "Agility": kind = .completion
        case "Charisma": kind = .workshop
        case "Intelligence": kind = .note
        default: return nil
        }
        guard let latest = store.journal.entries.last(where: { $0.kind == kind }) else { return nil }
        return "Latest " + kind.rawValue + " · " + latest.date.formatted(date: .abbreviated, time: .omitted)
    }
}

private struct JournalDetail: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let symbol: String
    let reading: String
    let detail: String
    let history: String?
    var artSlot: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if let artSlot, let art = OwnerArtCatalog.shared.variant(artSlot, at: .now) {
                    TimelineView(.animation(minimumInterval: art.interval, paused: reduced)) { frame in
                        Image(art.frameName(at: frame.date, playing: !reduced))
                            .resizable().interpolation(.high).ownerArtTint(art).scaledToFit().frame(height: 70).frame(maxWidth: .infinity)
                    }.accessibilityHidden(true)
                }
                Label(title.uppercased(), systemImage: symbol).fontWeight(.bold)
                Text(reading).font(.system(.title3, design: .monospaced, weight: .bold))
                PipGoDivider()
                Text(detail)
                if let history { Text(history).foregroundStyle(PipGoDesignSystem.phosphorBright) }
                PipGoSelectionRow(title: "Back") { dismiss() }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.journalSheet()
    }
}

/// Open and filled terminal badges communicate progress without depending on color.
private struct PerkStamp: View {
    let symbol: String
    let earned: Bool
    var body: some View {
        ZStack {
            Canvas { context, size in
                let w = size.width, h = size.height
                var badge = Path()
                badge.move(to: CGPoint(x: 0.12*w, y: 0.1*h))
                badge.addLine(to: CGPoint(x: 0.88*w, y: 0.1*h))
                badge.addLine(to: CGPoint(x: 0.88*w, y: 0.62*h))
                badge.addLine(to: CGPoint(x: 0.50*w, y: 0.94*h))
                badge.addLine(to: CGPoint(x: 0.12*w, y: 0.62*h))
                badge.closeSubpath()
                if earned { context.fill(badge, with: .color(PipGoDesignSystem.phosphor)) }
                context.stroke(badge, with: .color(PipGoDesignSystem.phosphor), lineWidth: earned ? 2 : 1)
            }
            Image(systemName: symbol).foregroundStyle(earned ? PipGoDesignSystem.screen : PipGoDesignSystem.phosphor)
                .offset(y: -2)
        }.frame(width: 38, height: 34).accessibilityHidden(true)
    }
}

/// STAT › PERKS: PIP-GO's fitness achievements, earned first, then locked.
private struct FitnessAchievementsList: View {
    let tracker: PipGoAchievementTracker
    var body: some View {
        let earned = PipGoAchievement.allCases.filter { tracker.record($0) != nil }
        let locked = PipGoAchievement.allCases.filter { tracker.record($0) == nil }
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("FITNESS").bold()
                Spacer()
                Text("\(earned.count)/\(PipGoAchievement.allCases.count)").monospacedDigit()
            }.accessibilityIdentifier("pipgo.achievements.count")
            ForEach(earned) { a in row(a, record: tracker.record(a)) }
            ForEach(locked) { a in row(a, record: nil) }
            #if !PIPGO_HEALTH
            Text("Ring and workout achievements need the Health build.").font(.caption2)
            #endif
        }
    }

    private func row(_ a: PipGoAchievement, record: PipGoAchievementTracker.Record?) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Image(systemName: a.symbol).frame(width: 16)
                .foregroundStyle(record == nil ? PipGoDesignSystem.phosphorDim : PipGoDesignSystem.phosphorBright)
            VStack(alignment: .leading, spacing: 0) {
                Text(a.title + (record.map { $0.count > 1 ? " ×\($0.count)" : "" } ?? "")).bold()
                Text(record.map { "Earned " + $0.last.formatted(date: .abbreviated, time: .omitted) } ?? a.detail)
                    .foregroundStyle(PipGoDesignSystem.phosphorDim)
            }
        }
        .opacity(record == nil ? 0.7 : 1)
        .accessibilityElement(children: .combine)
    }
}
