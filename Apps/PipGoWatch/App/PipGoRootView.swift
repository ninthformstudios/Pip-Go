import SwiftUI
import WatchKit

private enum ConsoleSheet: Int, Identifiable {
    case settings, sections, diagnostics
    var id: Self { self }
}

struct PipGoRootView: View {
    @EnvironmentObject private var lifecycleRecorder: PipGoLifecycleRecorder
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("pipgo.selectedTab.v1") private var selectedTabRawValue = 0
    @AppStorage("pipgo.sections.v1") private var savedSections = Data()
    @AppStorage("pipgo.clock.visible") private var clockVisible = true
    @AppStorage("pipgo.display.crt") private var texture = true
    @AppStorage("pipgo.haptics") private var feedback = true
    @State private var sheet: ConsoleSheet?
    @State private var crownTab = PipGoTab.stat

    private var tab: PipGoTab { PipGoTab(rawValue: selectedTabRawValue) ?? .stat }
    private var sections: [String: String] {
        (try? JSONDecoder().decode([String: String].self, from: savedSections)) ?? [:]
    }
    private func restored(_ value: String?, for tab: PipGoTab) -> String {
        let options = ApplicationCatalog.registry?.sections(for: tab) ?? tab.sections
        if let value, options.contains(value) { return value }
        return options[0]
    }
    private var section: String { restored(sections[tab.title], for: tab) }

    var body: some View {
        ZStack {
            PipGoDesignSystem.screen.ignoresSafeArea()
            if clockVisible {
                PipGoClock(enter: { clockVisible = false; click() }, settings: { sheet = .settings })
            } else {
                VStack(spacing: 2) {
                    PipGoTabBar(selection: tab) { navigate($0, nil) }
                        .simultaneousGesture(DragGesture(minimumDistance: 26).onEnded { drag in
                            guard abs(drag.translation.width) > abs(drag.translation.height) * 2 else { return }
                            navigate(tab.moving(by: drag.translation.width < 0 ? 1 : -1), nil)
                        })
                    if tab.sections.count > 1 {
                        PipGoSubTabBar(tab: tab, section: section) { navigate(tab, $0) }
                    }
                    FieldTerminal(tab: tab, section: section)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    PipGoFooter(clock: { clockVisible = true; click() }, chooser: {
                        crownTab = tab; sheet = .sections
                    })
                }
            }
            if texture { PipGoCRTOverlay() }
        }
        .padding(.horizontal, 3)
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .tint(PipGoDesignSystem.phosphor)
        .sheet(item: $sheet) { item in
            switch item {
            case .sections:
                VStack {
                    Picker("Section", selection: $crownTab) {
                        ForEach(PipGoTab.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.wheel)
                    Button("Open " + crownTab.title) { sheet = nil; navigate(crownTab, nil) }
                }
            case .settings:
                ScrollView {
                    VStack(alignment: .leading) {
                        Text("DISPLAY").font(TerminalRole.header.font)
                        TerminalPreferences()
                        Button("Frontmost test") {
                            lifecycleRecorder.recordDiagnosticsOpened()
                            sheet = .diagnostics
                        }
                    }
                }
            case .diagnostics: PipGoDiagnosticsView().environmentObject(lifecycleRecorder)
            }
        }
    }

    private func click() { if feedback { WKInterfaceDevice.current().play(.click) } }

    private func navigate(_ destination: PipGoTab, _ requested: String?) {
        let previousTab = tab
        let previousSection = section
        var updated = sections
        if let requested { updated[destination.title] = restored(requested, for: destination) }
        withAnimation(reduced ? nil : .easeOut(duration: 0.10)) {
            if let encoded = try? JSONEncoder().encode(updated) { savedSections = encoded }
            selectedTabRawValue = destination.rawValue
        }
        if previousTab != destination || previousSection != restored(updated[destination.title], for: destination) { click() }
    }
}
