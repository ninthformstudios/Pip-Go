import SwiftUI
import WatchKit

private enum ConsoleSheet: Int, Identifiable {
    case settings, sections, diagnostics
    var id: Self { self }
}

/// Clock ⇄ terminal. Navigation lives in `PipGoNavigator` and is saved on every change.
/// Digital Crown: SCROLL mode scrolls the focused list (default). TAB mode steps through every
/// tab/section with detents and haptics; toggle with the footer ⟲ button or by long-pressing the tab rail.
struct PipGoRootView: View {
    @EnvironmentObject private var lifecycleRecorder: PipGoLifecycleRecorder
    @EnvironmentObject private var navigator: PipGoNavigator
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("pipgo.display.crt") private var texture = true
    @AppStorage("pipgo.haptics") private var feedback = true
    @AppStorage("pipgo.crown.tabs") private var crownTabs = false
    @State private var sheet: ConsoleSheet?
    @State private var crownTab = PipGoTab.stat
    @State private var crownValue = 0.0
    @FocusState private var railFocused: Bool

    private var tab: PipGoTab { navigator.tab }
    private var section: String { navigator.section }

    var body: some View {
        ZStack {
            PipGoDesignSystem.screen.ignoresSafeArea()
            if navigator.clockVisible {
                PipGoClock(enter: { navigator.showClock(false); click() }, settings: { sheet = .settings },
                           open: { navigator.open($0); click() }, lastTab: tab)
            } else {
                VStack(spacing: 2) {
                    PipGoTabBar(selection: tab) { navigate($0, nil) }
                        .simultaneousGesture(DragGesture(minimumDistance: 26).onEnded { drag in
                            guard abs(drag.translation.width) > abs(drag.translation.height) * 2 else { return }
                            navigate(tab.moving(by: drag.translation.width < 0 ? 1 : -1), nil)
                        })
                        .onLongPressGesture(minimumDuration: 0.4) { setCrownTabs(!crownTabs) }
                        .overlay {
                            if crownTabs { Rectangle().stroke(PipGoDesignSystem.phosphorBright, lineWidth: 1).allowsHitTesting(false) }
                        }
                        .focusable(crownTabs)
                        .focused($railFocused)
                        .digitalCrownRotation($crownValue, from: 0, through: Double(PipGoNavigator.crownStops.count - 1),
                                              by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
                        .onChange(of: crownValue) { _, value in
                            guard crownTabs else { return }
                            let stops = PipGoNavigator.crownStops
                            let stop = stops[min(max(Int(value.rounded()), 0), stops.count - 1)]
                            if stop.tab != tab || stop.section != section { navigate(stop.tab, stop.section) }
                        }
                        .accessibilityIdentifier("pipgo.rail")
                    if tab.sections.count > 1 {
                        PipGoSubTabBar(tab: tab, section: section) { navigate(tab, $0) }
                    }
                    FieldTerminal(tab: tab, section: section)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    PipGoFooter(clock: { navigator.showClock(true); click() },
                                crownTabs: crownTabs, toggleCrown: { setCrownTabs(!crownTabs) },
                                chooser: { crownTab = tab; sheet = .sections })
                }
                .onAppear { syncCrown(); if crownTabs { railFocused = true } }
            }
            if texture { PipGoCRTOverlay() }
        }
        .padding(.horizontal, 3)
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .tint(PipGoDesignSystem.phosphor)
        .onChange(of: navigator.state) { _, _ in syncCrown() }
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
                        Text("ON RETURN").font(TerminalRole.header.font)
                        Picker("On return", selection: $navigator.policy) {
                            ForEach(PipGoReturnPolicy.allCases) { Text($0.title).tag($0) }
                        }
                        Toggle("Crown changes tabs", isOn: Binding(get: { crownTabs }, set: setCrownTabs))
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

    private func syncCrown() {
        let index = Double(navigator.crownIndex)
        if crownValue.rounded() != index { crownValue = index }
    }

    private func setCrownTabs(_ on: Bool) {
        crownTabs = on
        syncCrown()
        railFocused = on
        if feedback { WKInterfaceDevice.current().play(on ? .start : .stop) }
    }

    private func click() { if feedback { WKInterfaceDevice.current().play(.click) } }

    private func navigate(_ destination: PipGoTab, _ requested: String?) {
        let before = (tab, section)
        withAnimation(reduced ? nil : .easeOut(duration: 0.10)) {
            navigator.open(destination, section: requested)
        }
        if before.0 != navigator.tab || before.1 != navigator.section { click() }
    }
}
