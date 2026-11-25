import SwiftUI

@main
struct PipGoApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var lifecycleRecorder = PipGoLifecycleRecorder()
    @StateObject private var journal = FieldJournalStore()

    var body: some Scene {
        WindowGroup {
            PipGoRootView()
                .environmentObject(lifecycleRecorder)
                .environmentObject(journal)
                .onChange(of: scenePhase) { _, phase in
                    lifecycleRecorder.handle(phase)
                }
        }
    }
}
