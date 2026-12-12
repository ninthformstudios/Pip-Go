import SwiftUI
import WatchKit
import CoreMotion

struct FieldTerminal: View {
    let tab: PipGoTab
    let section: String
    @State private var charging = false
    @EnvironmentObject private var activity: PipGoActivityStore
    @EnvironmentObject private var wellness: PipGoWellnessStore
    @EnvironmentObject private var navigator: PipGoNavigator
    @State private var lastPowerRead = Date.distantPast
    @AppStorage("pipgo.map.navigatingUntil") private var navigatingUntil = 0.0
    @AppStorage("pipgo.radio.listeningUntil") private var listeningUntil = 0.0
    @AppStorage("pipgo.recentApp.id") private var recentApp = ""
    @AppStorage("pipgo.recentApp.until") private var recentAppUntil = 0.0
    @Environment(\.scenePhase) private var phase
    private enum Destination: String, Identifiable {
        case motionOptions, quest, rings, level
        var id: Self { self }
    }
    @EnvironmentObject private var journal: FieldJournalStore
    @AppStorage("pipgo.operator.name") private var operatorName = "Go Decker"
    @AppStorage("pipgo.quest.tracked") private var trackedQuest = ""
    /// Up to 116 pt for the figure (name and time strip below) and 8 pt for the name; both follow Dynamic Type.
    /// With the system clock hidden the menu sits higher, so the figure gets the space it freed.
    @ScaledMetric(relativeTo: .body) private var figureHeight: CGFloat = 116
    @ScaledMetric(relativeTo: .caption2) private var nameSize: CGFloat = 8
    @State private var sheet: Destination?
    @State private var stripLongPressed = false
    @StateObject private var motion = MotionMonitor()
    @AppStorage("pipgo.motion.optIn") private var motionEnabled = false
    /// Tapping Vault Boy plays a clip (0.9.7). On by default; Settings › Tap Vault Boy for fun.
    @AppStorage(PipGoWellnessStore.figureTapKey) private var figureTap = true
    @State private var battery: Float = -1
    /// Today's steps under the time in the STATUS strip, live while STATUS shows.
    @StateObject private var stepCounter = PipGoStepCounter()
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var batteryLabel: String { battery < 0 ? "READING…" : "\(Int((battery * 100).rounded()))%" }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            switch tab {
            case _ where !tab.sections.contains(section):
                ModuleDirectory(tab: tab, section: section)
            case .stat where section != "STATUS":
                FieldAttributesView(section: section)
            case .stat:
                VStack(spacing: 0) {
                ScrollView {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let clip = wellness.surprise(at: tick.date)       // a wrist-raise surprise or a tapped clip
                    let decision = PipGoAnimationEngine().decide(for: .init(
                        workout: activity.workout?.animationWorkout,
                        observedMotion: motion.activity,
                        calendarCategory: activity.calendarCategory,
                        navigationIsActive: tick.date.timeIntervalSince1970 < navigatingUntil,
                        mediaIsPlaying: tick.date.timeIntervalSince1970 < listeningUntil,
                        batteryFraction: battery >= 0 ? Double(battery) : nil,
                        isResting: activity.workout?.isPaused == true,
                        isSleeping: PipGoNight.contains(tick.date) && (motion.activity == nil || motion.activity == .resting),
                        celebration: wellness.celebration(at: tick.date),
                        isMeditating: wellness.isMeditating,
                        meditatedRecently: wellness.meditatedRecently(at: tick.date),
                        standReminderDue: wellness.standReminderDue(at: tick.date),
                        appInUse: !recentApp.isEmpty && tick.date.timeIntervalSince1970 < recentAppUntil,
                        surprise: clip != nil && clip?.tapped != true,
                        tapped: clip?.tapped == true,
                        reduceMotion: reduced,
                        visibility: phase == .active ? .active : .inactive))
                    VStack(spacing: 0) {
                        // The hero (figure + name) fills exactly the visible area above the time strip, so the
                        // feet and the name are never clipped; the figure takes what is left after the name.
                        GeometryReader { space in
                            let nameLine = ceil(nameSize * 1.35)
                            // The test-only raise label takes a line too, so it can never push the name off.
                            let simulatedLine: CGFloat = wellness.surprise(at: tick.date)?.simulated == true ? 9 : 0
                            let fig = max(60, min(figureHeight, space.size.height - nameLine - simulatedLine - 2))
                            VStack(spacing: 0) {
                                // Full-body figure, centred, with clear space around hands and feet; the quest and
                                // ring controls live in the bottom strip so nothing crowds him.
                                HStack(alignment: .center, spacing: 0) {
                                    let item = decision.priority == 850 ? wellness.celebrationItem(at: tick.date) : nil
                                    VaultBoyStatus(decision: decision,
                                                   detail: item?.title ?? (decision.animation == .appInUse ? recentAppName : (decision.priority > 0 ? decision.reason : nil)),
                                                   slotOverride: item?.slot ?? (decision.animation == .appInUse ? "app." + recentApp : nil),
                                                   height: fig,
                                                   oneShot: decision.animation == .surprise ? wellness.surprise(at: tick.date).map { ($0.variant, $0.start) } : nil)
                                        // A tap anywhere on his area plays a clip once; holding still opens Motion.
                                        .contentShape(Rectangle())
                                        .onTapGesture { if figureTap { wellness.playTapClip() } }
                                        .onLongPressGesture(minimumDuration: 0.6) { sheet = .motionOptions }
                                        .accessibilityAction(named: "Motion options") { sheet = .motionOptions }
                                        .accessibilityAction(named: "Play a clip") { if figureTap { wellness.playTapClip() } }
                                }
                                .frame(maxWidth: .infinity)
                                if let s = wellness.surprise(at: tick.date), s.simulated {
                                    Text("SIMULATED WRIST RAISE").font(.system(size: 7)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                                        .frame(maxWidth: .infinity).accessibilityIdentifier("pipgo.simulated.raise")
                                }
                                // Name centred under the figure, the level to its left and the XP bar to its right
                                // (equal widths, so the name stays centred). Costs no height: the figure keeps its size.
                                HStack(spacing: 3) {
                                    levelLabel(blink: wellness.levelUp(at: tick.date) && PipGoFrameClock.firstHalf(of: 2, at: tick.date))
                                    Text(operatorName)
                                        .font(.system(size: nameSize, weight: .regular))
                                        .foregroundStyle(PipGoDesignSystem.phosphor)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                        .accessibilityIdentifier("pipgo.operator.name")
                                    xpBar(full: wellness.levelUp(at: tick.date))
                                }
                                .padding(.horizontal, 7)
                                .frame(height: nameLine)
                            }
                            .frame(width: space.size.width, height: space.size.height, alignment: .top)
                        }
                        .containerRelativeFrame(.vertical)
                        HStack {
                            if charging { Image(systemName: "bolt.fill").accessibilityLabel("Charging") }
                            Text(decision.animation == .lowBatteryWarning ? "LOW PWR " + batteryLabel : "PWR " + batteryLabel)
                        }
                        .font(.system(size: 10)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.top, 4)
                        .padding(.horizontal, 3)
                    }
                    .onChange(of: decision.priority == 0 || decision.animation == .surprise, initial: true) { _, idle in
                        wellness.statusIdle = idle      // surprises only roll when the walk is what shows
                    }
                    .onChange(of: tick.date, initial: true) { _, now in
                        wellness.checkMeditation(at: now)
                        guard now.timeIntervalSince(lastPowerRead) >= 30 else { return }
                        lastPowerRead = now
                        Task { await wellness.awardDailySteps(now: now) }   // 8 PM: today's steps become XP
                        let device = WKInterfaceDevice.current()
                        device.isBatteryMonitoringEnabled = true
                        battery = device.batteryLevel
                        charging = device.batteryState == .charging
                    }
                }.onDisappear { WKInterfaceDevice.current().isBatteryMonitoringEnabled = false }
                Group {
                    WellnessControls()
                    WorkoutControls()
                    PipGoThemeToggle().font(TerminalRole.label.font)   // colour scheme: green, amber or blue
                    #if PIPGO_HEALTH
                    HealthReading()
                    #endif
                }
                .padding(.horizontal, 3)
                }
                // Edge to edge (the screen's 3 pt side margins are put back on everything but the figure), so every
                // clip is drawn at full height: the widest is 168 pt, 3 pt more than the 162 pt screen each side.
                .padding(.horizontal, -3)
                statusStrip
                }
            case .inv: ModuleDirectory(tab: tab, section: section)
            case .data: FieldDataView(section: section)
            case .map: ScrollView { PipGoMapModule(section: section) }
            case .radio: ScrollView { PipGoRadioModule() }
            }
            Spacer(minLength: 0)
        }.frame(maxWidth: .infinity, alignment: .leading)
        .font(.system(.caption, design: .monospaced))
        .onChange(of: motionEnabled && tab == .stat && section == "STATUS" && phase == .active, initial: true) { _, listen in
            if listen { motion.start() } else { motion.stop() }
        }
        .onChange(of: tab == .stat && section == "STATUS" && phase == .active, initial: true) { _, showing in
            stepCounter.setActive(showing)              // counts only while STATUS is on screen
        }
        .onDisappear { motion.stop() }
        .sheet(item: $sheet) { item in PipGoSheet {
            switch item {
            case .quest:
                // The tracked objective in one tap; with nothing tracked, the picker.
                if let tracked = trackedObjective {
                    QuestEditor(draft: tracked).environmentObject(journal).accessibilityIdentifier("pipgo.sheet.quest")
                } else {
                    QuestPicker().environmentObject(journal)
                }
            case .rings:
                TodayRingsView().accessibilityIdentifier("pipgo.sheet.rings")
            case .level:
                LevelSheet(xp: wellness.xp).accessibilityIdentifier("pipgo.sheet.level")
            case .motionOptions:
                VStack {
                    Toggle("Use motion for Vault Boy", isOn: $motionEnabled)
                    Text(motion.status.isEmpty ? "Uses watch movement while STAT is active." : motion.status)
                        .font(.caption2)
                }
            }
        } }
    }

    /// Width of each side of the name line: the LVL label on the left, the XP bar on the right.
    private var levelFlank: CGFloat { ceil(nameSize * 4.6) }

    private func levelLabel(blink: Bool) -> some View {
        let level = wellness.xp.level
        return Button { sheet = .level } label: {
            Text("LVL \(level.level)")
                .font(.system(size: nameSize, weight: .bold).monospacedDigit())
                .foregroundStyle(PipGoDesignSystem.phosphor)
                .lineLimit(1).minimumScaleFactor(0.6)
                .opacity(blink ? 0.25 : 1)
                .frame(width: levelFlank, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Level \(level.level)")
        .accessibilityValue("\(level.intoLevel) of \(level.span) XP")
        .accessibilityHint("Shows how XP is earned")
        .accessibilityIdentifier("pipgo.level")
    }

    /// Fallout-style experience bar: phosphor fill in a dim frame; full while a level up plays.
    private func xpBar(full: Bool) -> some View {
        let fraction = full ? 1 : wellness.xp.level.fraction
        return ZStack(alignment: .leading) {
            Rectangle().strokeBorder(PipGoDesignSystem.phosphorDim, lineWidth: 0.5)
            GeometryReader { bar in
                Rectangle().fill(PipGoDesignSystem.phosphor)
                    .frame(width: max(0, (bar.size.width - 2) * fraction), height: max(0, bar.size.height - 2))
                    .offset(x: 1, y: 1)
            }
        }
        .frame(width: levelFlank, height: max(4, ceil(nameSize * 0.55)))
        .animation(.easeOut(duration: 0.6), value: fraction)
        .contentShape(Rectangle())
        .onTapGesture { sheet = .level }
        .accessibilityHidden(true)
    }

    /// The quest the wearer chose to track (QuestEditor's toggle or the picker), if it is still active.
    private var trackedObjective: FieldQuest? {
        journal.journal.quests.first { $0.completed == nil && $0.id.uuidString == trackedQuest }
    }

    /// STATUS bottom strip. Left half: the Enclave clipboard (Current Quest), small, original proportions, the whole
    /// half tappable. Right half: the rocket rings (Activity Rings). The time sits between them and takes no taps.
    /// Both respond while any animation plays (they sit outside the figure and its timeline).
    /// Room each side of the strip's text: the icon inset (20) + the larger icon (22) + 4 pt of air.
    static let stripTextInset: CGFloat = 46

    private var statusStrip: some View {
        HStack(spacing: 0) {
            Button { stripTap(.quest) } label: {
                Image("QuestLog").resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    .hueRotation(PipGoDesignSystem.theme.spriteHue)        // green sprite → amber on New Vegas
                    .frame(width: 20, height: 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.leading, 20)                      // clear of the rounded corner
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Current Quest")
            .accessibilityValue(trackedObjective?.title ?? "No tracked quest, opens the picker")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("pipgo.shortcut.quest")
            Button { stripTap(.rings) } label: {
                RocketRingsView(rings: wellness.rings).frame(width: 22, height: 22)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .padding(.trailing, 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Activity Rings")
            .accessibilityValue(ringsSummary)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("pipgo.shortcut.rings")
        }
        .frame(height: 24)                                      // slim: ~91 pt left for the figure on 40 mm (run 41: 85 at 28 + 2)
        // Power off from STATUS: long-press the strip (a tap still opens the quest or the rings).
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.8).onEnded { _ in
            stripLongPressed = true                            // the lift that ends this press is not a tap
            navigator.requestPowerOff()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { stripLongPressed = false }   // never swallow a later tap
        })
        .accessibilityAction(named: "Power off") { navigator.requestPowerOff() }
        .overlay {
            TimelineView(.everyMinute) { now in
                // The time, and beneath it the date and today's steps ("TUE 8 · 🚶 4,231"), kept to the gap between
                // the two icons: on the watch "8:15 PM TUE 8" ran into the clipboard and the rings (owner's photo).
                VStack(spacing: -1) {
                    Text(now.date, format: .dateTime.hour().minute()).monospacedDigit()
                        .font(.system(size: 13, weight: .heavy).width(.condensed))
                        .foregroundStyle(PipGoDesignSystem.phosphor)
                        .accessibilityLabel(now.date.formatted(.dateTime.hour().minute()))
                        .accessibilityIdentifier("pipgo.status.time")
                    HStack(spacing: 0) {
                        Text(now.date, format: .dateTime.weekday(.abbreviated).day()).textCase(.uppercase)
                            .accessibilityLabel(now.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                            .accessibilityIdentifier("pipgo.status.date")
                        Text(" · ").accessibilityHidden(true)
                        Text("\(Image(systemName: "figure.walk")) \(stepCounter.compactLabel)").monospacedDigit()
                            .accessibilityLabel(stepCounter.steps.map { "Steps today, \($0)" } ?? "Steps today unavailable")
                            .accessibilityIdentifier("pipgo.status.steps")
                    }
                    .font(.system(size: 8, weight: .semibold).width(.condensed))
                    .foregroundStyle(PipGoDesignSystem.phosphorDim)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, Self.stripTextInset)          // between the clipboard and the rings
                .onChange(of: now.date) { _, date in stepCounter.checkDay(date) }   // new count after midnight
            }
            .allowsHitTesting(false)                            // both halves stay fully tappable
        }
    }

    private func stripTap(_ destination: Destination) {
        guard !stripLongPressed else { stripLongPressed = false; return }
        sheet = destination
    }

    private var ringsSummary: String {
        guard let r = wellness.rings else { return "unavailable" }
        return "Move " + PipGoRingGeometry.accessibilityValue(value: r.move, goal: r.moveGoal)
            + ", Exercise " + PipGoRingGeometry.accessibilityValue(value: r.exercise, goal: r.exerciseGoal)
            + ", Stand " + PipGoRingGeometry.accessibilityValue(value: r.stand, goal: r.standGoal)
    }

    private var recentAppName: String {
        ApplicationCatalog.registry?.modules.first { $0.id == recentApp }?.name ?? "Watch app"
    }

}

/// Night hours (23:00–05:59 local) show the sleeping animation. watchOS gives third-party apps no live sleep state.
enum PipGoNight {
    static func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-pipgo-day") { return false }   // tests and recordings
        let hour = calendar.component(.hour, from: date)
        return hour >= 23 || hour < 6
    }
}

/// RINGS shortcut: today's Activity rings in one tap — the owner's rocket rings plus values in the wearer's Move mode.
struct TodayRingsView: View {
    @EnvironmentObject private var wellness: PipGoWellnessStore
    var body: some View {
        ScrollView {
            VStack(alignment: .center, spacing: 4) {
                Text("ACTIVITY · TODAY").font(.system(size: 13, weight: .regular)).foregroundStyle(PipGoDesignSystem.phosphor)
                RocketRingsView(rings: wellness.rings).frame(width: 110, height: 110)
                if wellness.rings == nil {
                    Text("unavailable").font(.system(size: 10)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                }
                if let r = wellness.rings {
                    row("MOVE", r.move, r.moveGoal, r.moveUnit, 0).accessibilityIdentifier("pipgo.ring.move")
                    row("EXERCISE", r.exercise, r.exerciseGoal, "MIN", 1).accessibilityIdentifier("pipgo.ring.exercise")
                    row("STAND", r.stand, r.standGoal, "HR", 2).accessibilityIdentifier("pipgo.ring.stand")
                } else {
                    Text("Activity unavailable").font(.caption2).foregroundStyle(PipGoDesignSystem.phosphorDim)
                    Text("Health has not shared today's Move, Exercise and Stand with PIP-GO. STATUS, quests and navigation work without it.")
                        .font(.system(size: 10)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                    #if PIPGO_HEALTH
                    PipGoSelectionRow(title: "Allow Health access", value: "›") { Task { await wellness.refreshHealth(requesting: true) } }
                    if !wellness.ringStatus.isEmpty { Text(wellness.ringStatus).font(.caption2) }
                    #else
                    Text("Rings need the Health build of PIP-GO.").font(.caption2).foregroundStyle(PipGoDesignSystem.phosphorDim)
                    #endif
                }
            }.frame(maxWidth: .infinity)
        }
    }

    private func row(_ name: String, _ value: Double, _ goal: Double, _ unit: String, _ i: Int) -> some View {
        HStack {
            Text(name).font(.system(size: 11))
            Spacer()
            // 40 mm: "EXERCISE 30/30 MIN · 100%" is ~165 pt for ~152 pt, so the percent drops out when it does
            // not fit (VoiceOver still reads it).
            ViewThatFits(in: .horizontal) {
                Text(goal > 0 ? "\(Int(value.rounded()))/\(Int(goal.rounded())) \(unit) · \(PipGoRingGeometry.percent(value: value, goal: goal) ?? 0)%" : "unavailable")
                Text(goal > 0 ? "\(Int(value.rounded()))/\(Int(goal.rounded())) \(unit)" : "unavailable")
                Text(goal > 0 ? "\(Int(value.rounded()))/\(Int(goal.rounded()))" : "n/a").minimumScaleFactor(0.8)
            }
            .font(.system(size: 11)).monospacedDigit().lineLimit(1)
        }
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name.capitalized)
        .accessibilityValue(PipGoRingGeometry.accessibilityValue(value: value, goal: goal))
    }
}
