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
    init() {
        // PipGoCrashLog.start() is off: every build that started it (0.8.0 (10)) failed to open on the owner's
        // watch, while 0.7.0 without it opened. It stays compiled but unused until that is understood.
        UNUserNotificationCenter.current().delegate = PipGoNotificationPresenter.shared
        // UI tests start from a clean install state.
        if ProcessInfo.processInfo.arguments.contains("-pipgo-reset"), let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-theme"), i + 1 < args.count, let theme = PipGoTheme(rawValue: args[i + 1]) {
            UserDefaults.standard.set(theme.rawValue, forKey: PipGoTheme.key)
        }
        #endif
        PipGoDesignSystem.apply(PipGoTheme.saved)   // after a reset or a test theme, before the first frame
    }

    var body: some Scene {
        WindowGroup {
            PipGoRootView()
                .environmentObject(lifecycleRecorder)
                .environmentObject(journal)
                .environmentObject(navigator)
                .environmentObject(activity)
                .environmentObject(wellness)
                .onOpenURL { navigator.handle($0) }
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
