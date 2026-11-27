import SwiftUI
import WatchKit
import CoreMotion

struct FieldTerminal: View {
    let tab: PipGoTab
    let section: String
    @State private var charging = false
    @EnvironmentObject private var activity: PipGoActivityStore
    @EnvironmentObject private var wellness: PipGoWellnessStore
    @State private var lastPowerRead = Date.distantPast
    @AppStorage("pipgo.map.navigatingUntil") private var navigatingUntil = 0.0
    @AppStorage("pipgo.radio.listeningUntil") private var listeningUntil = 0.0
    @AppStorage("pipgo.recentApp.id") private var recentApp = ""
    @AppStorage("pipgo.recentApp.until") private var recentAppUntil = 0.0
    @Environment(\.scenePhase) private var phase
    @AppStorage("pipgo.timer.started") private var start = 0.0
    private enum Destination: String, Identifiable {
        case activityTimer, motionOptions
        var id: Self { self }
    }
    @State private var sheet: Destination?
    @StateObject private var motion = MotionMonitor()
    @AppStorage("pipgo.motion.optIn") private var motionEnabled = false
    @AppStorage("pipgo.timer.rope") private var ropeMode = false
    @State private var battery: Float = -1
    @State private var pedometer: CMPedometer?  // created on tap so opening STAT never prompts
    @State private var steps = "Read steps today"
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
                ScrollView {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let ropeSession = start != 0 && ropeMode && activity.workout == nil
                    let decision = PipGoAnimationEngine().decide(for: .init(
                        workout: activity.workout?.animationWorkout ?? (ropeSession ? .other : nil),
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
                        reduceMotion: reduced,
                        visibility: phase == .active ? .active : .inactive))
                    VStack(spacing: 1) {
                        Button { sheet = .motionOptions } label: {
                            let item = decision.animation == .achievementEarned ? wellness.celebrationItem(at: tick.date) : nil
                            VaultBoyStatus(decision: decision, ropeSession: ropeSession,
                                           detail: item?.title ?? (decision.animation == .appInUse ? recentAppName : (decision.priority > 0 ? decision.reason : nil)),
                                           slotOverride: item?.slot ?? (decision.animation == .appInUse ? "app." + recentApp : nil))
                        }.frame(height: 86).buttonStyle(.plain).accessibilityHint("Configure motion tracking")
                        HStack {
                            if charging { Image(systemName: "bolt.fill").accessibilityLabel("Charging") }
                            Text(decision.animation == .lowBatteryWarning ? "LOW PWR " + batteryLabel : "PWR " + batteryLabel)
                            Button(steps) {
                                guard CMPedometer.isStepCountingAvailable() else { steps = "Steps unavailable"; return }
                                let now = Date.now
                                let counter = pedometer ?? CMPedometer()
                                pedometer = counter
                                counter.queryPedometerData(from: Calendar.current.startOfDay(for: now), to: now) { sample, _ in
                                    let label = sample.map { "Steps " + $0.numberOfSteps.stringValue } ?? "Steps unavailable"
                                    DispatchQueue.main.async { steps = label }
                                }
                            }.buttonStyle(.plain)
                        }
                    }.onChange(of: tick.date, initial: true) { _, now in
                        wellness.checkMeditation(at: now)
                        guard now.timeIntervalSince(lastPowerRead) >= 30 else { return }
                        lastPowerRead = now
                        let device = WKInterfaceDevice.current()
                        device.isBatteryMonitoringEnabled = true
                        battery = device.batteryLevel
                        charging = device.batteryState == .charging
                    }
                }.onDisappear { WKInterfaceDevice.current().isBatteryMonitoringEnabled = false }
                WellnessControls()
                WorkoutControls()
                #if PIPGO_HEALTH
                HealthReading()
                #endif
                row("Activity timer") { sheet = .activityTimer }
                }
            case .inv: ModuleDirectory(tab: tab, section: section)
            case .data: FieldDataView(section: section)
            case .map: ScrollView { PipGoMapModule(section: section) }
            case .radio: ScrollView { PipGoRadioModule(section: section) }
            }
            Spacer(minLength: 0)
        }.frame(maxWidth: .infinity, alignment: .leading)
        .font(.system(.caption, design: .monospaced))
        .onChange(of: motionEnabled && tab == .stat && section == "STATUS" && phase == .active, initial: true) { _, listen in
            if listen { motion.start() } else { motion.stop() }
        }
        .onDisappear { motion.stop() }
        .sheet(item: $sheet) { item in
            switch item {
            case .activityTimer:
                UtilityModuleView(route: "stopwatch")
            case .motionOptions:
                VStack {
                    Toggle("Use motion for Vault Boy", isOn: $motionEnabled)
                    Text(motion.status.isEmpty ? "Uses watch movement while STAT is active." : motion.status)
                        .font(.caption2)
                }
            }
        }
    }

    private var recentAppName: String {
        ApplicationCatalog.registry?.modules.first { $0.id == recentApp }?.name ?? "Watch app"
    }

    private func row(_ title: String, _ action: @escaping () -> Void) -> some View {
        PipGoSelectionRow(title: title, value: "›", action: action)
    }
}

/// Night hours (23:00–05:59 local) show the sleeping animation. watchOS gives third-party apps no live sleep state.
enum PipGoNight {
    static func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= 23 || hour < 6
    }
}
