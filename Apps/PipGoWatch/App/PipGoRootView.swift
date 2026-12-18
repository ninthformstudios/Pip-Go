import SwiftUI
import WatchKit
import UIKit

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
    @EnvironmentObject private var wellness: PipGoWellnessStore
    @EnvironmentObject private var activity: PipGoActivityStore
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("pipgo.display.crt") private var texture = true
    /// Manual haptics (touch navigation, TAB toggle). Off by default: `WKInterfaceDevice.play` can also sound
    /// through the speaker. Crown steps never use it; they get the system Crown haptic.
    @AppStorage("pipgo.haptics") private var feedback = false
    @AppStorage("pipgo.crown.tabs") private var crownTabs = false
    @AppStorage("pipgo.power.animations") private var powerAnimations = true
    @AppStorage("pipgo.operator.name") private var operatorName = "Go Decker"
    @AppStorage("pipgo.idleRotation") private var idleRotation = false
    @AppStorage("pipgo.power.count") private var powerCount = 0
    /// Green (Fallout 4) or amber (New Vegas); the screen content is rebuilt with the new palette when it changes.
    @AppStorage(PipGoTheme.key) private var themeRaw = PipGoTheme.green.rawValue
    @State private var splash: (variant: PipGoOwnerArt.Variant, label: String, reveal: TimeInterval, after: () -> Void)?
    @State private var shownPowerOn = 0
    @State private var sheet: ConsoleSheet?
    @State private var crownTab = PipGoTab.stat
    @State private var crownValue = 0.0
    @FocusState private var railFocused: Bool

    /// Top of the tab menu, in points from the top of the screen (the safe area used to put it at 40).
    /// Debug builds take `-pipgo-menu-top N` so the UI tests can measure where taps start to arrive.
    private static let menuTop: CGFloat = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-menu-top"), i + 1 < args.count, let value = Double(args[i + 1]) {
            return CGFloat(value)
        }
        #endif
        return 18      // test23 (run 73): taps land with the menu's top at 14 pt or lower, not at 10; 4 pt to spare
    }()

    private var tab: PipGoTab { navigator.tab }
    private var section: String { navigator.section }

    var body: some View {
        ZStack {
            PipGoDesignSystem.screen.ignoresSafeArea()
            Group {
            if navigator.clockVisible {
                PipGoClock(enter: { navigator.powerOn() }, settings: { sheet = .settings },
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
                            // The system Crown haptic is the one tick for this step; navigate adds none.
                            if stop.tab != tab || stop.section != section { navigate(stop.tab, stop.section, fromCrown: true) }
                        }
                        .accessibilityIdentifier("pipgo.rail")
                    if tab.sections.count > 1 && !(tab == .stat && section == "STATUS") {
                        PipGoSubTabBar(tab: tab, section: section) { navigate(tab, $0) }
                    }
                    FieldTerminal(tab: tab, section: section)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if tab == .stat && section == "STATUS" {
                        // STATUS draws its own bottom strip (Current Quest left, Activity Rings right).
                        EmptyView()
                    } else {
                        PipGoFooter(clock: { powerOff() },
                                    crownTabs: crownTabs, toggleCrown: { setCrownTabs(!crownTabs) },
                                    chooser: { crownTab = tab; sheet = .sections })
                    }
                }
                .onAppear { syncCrown(); if crownTabs { railFocused = true } }
                // The menu moves up into the space the hidden system clock used, but not into the top few points:
                // watchOS keeps those touches (tabs placed at 8 or 10 pt from the top never received a tap).
                .padding(.top, Self.menuTop)
                .ignoresSafeArea(.container, edges: tab == .stat && section == "STATUS" ? [.top, .bottom] : .top)
            }
            }
            .id(themeRaw)        // only the screen content: the boot state above survives a theme change
            if splash == nil && navigator.bootRequests != shownPowerOn && splashAllowed {
                PipGoPowerSplash.glass.ignoresSafeArea().zIndex(9)   // the boot's first frame is glass, never STATUS
            }
            if let splash {
                PipGoPowerSplash(variant: splash.variant, label: splash.label, reveal: splash.reveal) {
                    let after = splash.after
                    if splash.reveal > 0 { PipGoWalkPhase.startMidStride() }   // STATUS appears mid-stride
                    withAnimation(.easeOut(duration: 0.18)) { self.splash = nil }  // cross-fade, no black frame
                    after()
                }
                .transition(.opacity)
                .zIndex(10)
            }
        }
        // No white system clock in the corner: PIP-GO shows the time (and date) in its own colours on STATUS and in
        // the footer. Underscored SwiftUI modifier (public since watchOS 6, not documented; fine for a sideloaded app).
        ._statusBarHidden(true)
        .onChange(of: navigator.bootRequests, initial: true) { _, count in
            // Fresh launch or explicit Power on only. STATUS is already underneath, walking, when the logo ends.
            guard count != shownPowerOn else { return }
            shownPowerOn = count
            boot()
        }
        .onChange(of: navigator.powerOffRequests) { _, _ in powerOff() }
        // Calendar access is asked for once the boot has finished, never over the Enclave logo.
        .task(id: splash == nil && !navigator.clockVisible) {
            guard splash == nil, !navigator.clockVisible, (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
            await activity.askForCalendarIfNeeded()
        }
        .onChange(of: navigator.linkRequests) { _, _ in
            // A complication or Siri link opens its destination directly, even mid-boot.
            if splash != nil { splash = nil; PipGoWalkPhase.startMidStride() }
        }
        .padding(.horizontal, 3)
        // Scan lines over the whole glass, the tab bar and footer included (they stopped at the safe area, so the
        // top and bottom of the screen and of the Enclave logo had none). Vault Boy's frame is left out here and
        // drawn behind him instead (PipGoCRTBehind), so the lines run up to his outline. Both roll and stutter like a
        // VHS tape on the same clock (0.9.8).
        .overlayPreferenceValue(CharacterBoundsKey.self) { anchor in
            if texture {
                GeometryReader { proxy in
                    PipGoCRTOverlay(hole: navigator.clockVisible || splash != nil ? nil : anchor.map { proxy[$0] },
                                    origin: proxy.frame(in: .global).origin, probe: PipGoCRTOverlay.probing, screen: true)
                }
                .ignoresSafeArea()
            }
        }
        // A stutter knocks the whole picture a few points and lets it settle back; the lines stay on the glass grid.
        .modifier(PipGoVHSJolt(enabled: texture))
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .tint(PipGoDesignSystem.phosphor)
        // The system Crown scroll indicator pops up over the top-right of the tab rail after each Crown turn and
        // covered the "O" of RADIO in the review tour; the green highlight and Crown ticks already show position.
        .scrollIndicators(.hidden)
        .onChange(of: navigator.state) { _, _ in syncCrown() }
        #if DEBUG
        .overlay(alignment: .top) {
            if ProcessInfo.processInfo.arguments.contains("-pipgo-verify-art") {
                let r = OwnerArtSelfCheck.result
                Text(r.summary).font(.system(size: 8)).lineLimit(3)
                    .accessibilityIdentifier("pipgo.art.verify").accessibilityValue(r.missing.joined(separator: ","))
            }
        }
        .overlay {
            if ProcessInfo.processInfo.arguments.contains("-pipgo-complication-preview") { ComplicationSpritePreview() }
        }
        #endif
        .task {
            // Test builds only: `-pipgo-simulate-raise-every N` stands in for wrist raises (labelled on screen).
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-pipgo-simulate-raise-every"), i + 1 < args.count, let every = Double(args[i + 1]) else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(every))
                if !navigator.clockVisible && navigator.tab == .stat && navigator.section == "STATUS" && wellness.statusIdle {
                    wellness.considerSurprise(simulated: true)
                }
            }
        }
        .sheet(item: $sheet) { item in PipGoSheet {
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
                    // Condensed footnote lettering so labels fit inside the system pickers and fields.
                    VStack(alignment: .leading) {
                        Text("DISPLAY").font(TerminalRole.header.font)
                        PipGoThemeToggle()
                        TerminalPreferences()
                        Text("ON RETURN").font(TerminalRole.header.font)
                        Picker("On return", selection: $navigator.policy) {
                            ForEach(PipGoReturnPolicy.allCases) { Text($0.title).tag($0) }
                        }
                        Toggle("Power on/off animations", isOn: $powerAnimations)
                        Toggle("Rotate idle animations", isOn: $idleRotation)
                        TextField("Name under Vault Boy", text: $operatorName)
                        Toggle("Crown changes tabs", isOn: Binding(get: { crownTabs }, set: setCrownTabs))
                        Button("Frontmost test") {
                            lifecycleRecorder.recordDiagnosticsOpened()
                            sheet = .diagnostics
                        }
                    }
                    .font(.system(.footnote).width(.condensed))
                }
            case .diagnostics: PipGoDiagnosticsView().environmentObject(lifecycleRecorder)
            }
        } }
    }

    private var splashAllowed: Bool {
        powerAnimations && !reduced && !ProcessInfo.processInfo.arguments.contains("-pipgo-no-splash")
    }

    /// Plays the next variant of a power slot full screen, then runs `after`. Skipped when the slot is empty,
    /// the setting is off or Reduce Motion is on, in which case `after` runs immediately.
    private func play(_ slot: String, label: String, after: @escaping () -> Void) {
        guard splashAllowed, let variant = OwnerArtCatalog.shared.variant(slot, occurrence: powerCount) else { after(); return }
        powerCount += 1
        withAnimation(.easeOut(duration: 0.15)) { splash = (variant, label, 0, after) }
    }

    /// Phosphor reveal (0.5 s, logo held on its first frame), then the Enclave logo once at its authored speed.
    /// Skipped (straight to STATUS) with Reduce Motion, the power-animation setting off, or no boot art imported.
    private func boot() {
        let art = OwnerArtCatalog.shared
        guard splashAllowed, let logo = art.variants(PipGoOwnerArt.boot).first ?? art.variant(PipGoOwnerArt.powerOn, occurrence: 0) else {
            PipGoWalkPhase.startMidStride(); return
        }
        splash = (logo, "Power on", 0.5, {})      // appears at once: the glass is the first thing on screen
    }

    private func powerOff() {
        click()
        play(PipGoOwnerArt.powerOff, label: "Power off") { navigator.showClock(true) }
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

    private func navigate(_ destination: PipGoTab, _ requested: String?, fromCrown: Bool = false) {
        let before = (tab, section)
        var requested = requested
        // Tapping the tab you are on steps to its next main section (STATUS → SPECIAL → PERKS → STATUS).
        if requested == nil, destination == tab, !navigator.clockVisible {
            let list = tab.sections
            if let i = list.firstIndex(of: section) { requested = list[(i + 1) % list.count] } else { requested = list.first }
        }
        withAnimation(reduced ? nil : .easeOut(duration: 0.10)) {
            navigator.open(destination, section: requested)
        }
        if !fromCrown, before.0 != navigator.tab || before.1 != navigator.section { click() }
    }
}

#if DEBUG
/// Test builds (`-pipgo-verify-art`): every frame of every clip in every slot must load from the bundle,
/// along with the built-in walk/rope frames and the rocket-ring layers. Reports "ART OK clips/frames".
enum OwnerArtSelfCheck {
    static let result: (summary: String, missing: [String]) = {
        let art = OwnerArtCatalog.shared
        var names = Set<String>(), clips = Set<String>()
        for (slot, variants) in art.slots {
            if variants.isEmpty { names.insert("EMPTY-SLOT:" + slot) }
            for v in variants {
                clips.insert(v.prefix)
                if v.frames < 1 || v.interval <= 0 { names.insert("BAD-TIMING:" + v.prefix) }
                for i in 0..<max(v.frames, 0) { names.insert(v.imageName(i)) }
            }
        }
        for i in 0..<8 { names.insert("Walk\(i)") }
        for i in 0..<4 { names.insert("Rope\(i)") }
        for n in ["Move", "Exercise", "Stand"] { names.insert("Ring" + n); names.insert("Rocket" + n) }
        names.insert("QuestLog")
        let missing = names.filter { $0.contains(":") || UIImage(named: $0) == nil }.sorted()
        let summary = art.slots.isEmpty ? "ART FAIL no owner-art.json"
            : missing.isEmpty ? "ART OK \(clips.count) clips \(names.count) frames \(art.slots.count) slots"
            : "ART FAIL \(missing.count) missing: " + missing.prefix(4).joined(separator: " ")
        return (summary, missing)
    }()
}
#endif
