import SwiftUI
import UserNotifications
import WatchKit

/// Shows PIP-GO's own countdown alert even while PIP-GO is the frontmost app.
final class PipGoNotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PipGoNotificationPresenter()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .sound, .list] }
}

@main
struct PipGoApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var lifecycleRecorder = PipGoLifecycleRecorder()
    @StateObject private var journal = FieldJournalStore()
    @StateObject private var navigator = PipGoNavigator()
    @StateObject private var activity = PipGoActivityStore()
    @StateObject private var wellness = PipGoWellnessStore()
    /// The previous run's crash record, shown once before the terminal (see `PipGoCrashLog`).
    @State private var lastCrash = PipGoCrashLog.previousCrash

    init() {
        PipGoCrashLog.start()
        UNUserNotificationCenter.current().delegate = PipGoNotificationPresenter.shared
        // UI tests start from a clean install state.
        if ProcessInfo.processInfo.arguments.contains("-pipgo-reset"), let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let report = lastCrash {
                    PipGoCrashReport(report: report) { lastCrash = nil }
                } else {
                    PipGoRootView()
                }
            }
                .environmentObject(lifecycleRecorder)
                .environmentObject(journal)
                .environmentObject(navigator)
                .environmentObject(activity)
                .environmentObject(wellness)
                .onOpenURL { navigator.handle($0) }
                .onChange(of: [navigator.tab.title, navigator.section, navigator.clockVisible ? "clock" : "terminal"], initial: true) { _, screen in
                    PipGoCrashLog.note("screen " + screen.joined(separator: " › "))
                }
                .task {
                    // Memory every 5 s while open: the watch ends an app over its memory limit without a message.
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(5))
                        if scenePhase == .active { PipGoCrashLog.note("tick") }
                    }
                }
                .onChange(of: journal.journal) { old, new in
                    wellness.celebrateJournal(PipGoJournalEvent.detect(from: old, to: new))
                    wellness.updateXP(journal: new)          // after the action's clip, so a level up plays next
                }
                .onChange(of: activity.calendarQuests, initial: true) { _, snapshot in
                    // Today's calendar events as today's quests (quietly: imports never celebrate).
                    if let snapshot { journal.syncCalendar(snapshot.events, day: snapshot.day) }
                }
                .task {
                    wellness.updateXP(journal: journal.journal)   // first reading sets the level without a level-up
                    // Same path as a complication tap; used by simulator tests where `simctl openurl` is unsupported.
                    let args = ProcessInfo.processInfo.arguments
                    if let i = args.firstIndex(of: "-pipgo-open"), i + 1 < args.count, let url = URL(string: args[i + 1]) {
                        navigator.handle(url)
                    }
                }
                .onChange(of: scenePhase) { old, phase in
                    PipGoCrashLog.note("phase \(phase)")
                    lifecycleRecorder.handle(phase)
                    navigator.scenePhaseChanged(from: old, to: phase)
                    activity.scenePhaseChanged(phase)
                    wellness.scenePhaseChanged(phase)
                    wellness.scenePhaseForSurprise(from: old, to: phase,
                                                   statusShowing: !navigator.clockVisible && navigator.tab == .stat && navigator.section == "STATUS",
                                                   reduceMotion: WKAccessibilityIsReduceMotionEnabled())
                }
        }
    }
}
