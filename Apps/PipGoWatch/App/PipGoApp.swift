import SwiftUI

@main
struct PipGoApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var lifecycleRecorder = PipGoLifecycleRecorder()
    @StateObject private var journal = FieldJournalStore()
    @StateObject private var navigator = PipGoNavigator()
    @StateObject private var activity = PipGoActivityStore()

    init() {
        // UI tests start from a clean install state.
        if ProcessInfo.processInfo.arguments.contains("-pipgo-reset"), let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
    }

    var body: some Scene {
        WindowGroup {
            PipGoRootView()
                .environmentObject(lifecycleRecorder)
                .environmentObject(journal)
                .environmentObject(navigator)
                .environmentObject(activity)
                .onOpenURL { navigator.handle($0) }
                .onChange(of: scenePhase) { old, phase in
                    lifecycleRecorder.handle(phase)
                    navigator.scenePhaseChanged(from: old, to: phase)
                    activity.scenePhaseChanged(phase)
                }
        }
    }
}
