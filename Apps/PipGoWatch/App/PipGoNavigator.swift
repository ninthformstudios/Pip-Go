import SwiftUI
import os

/// Owns the persisted navigation position (tab, section per tab, clock flag) and the return-to-clock policy.
/// Saved immediately on every change so a terminate, crash or watchOS reclaim restores the same screen.
@MainActor
final class PipGoNavigator: ObservableObject {
    nonisolated static let stateKey = "pipgo.navigation.v2"
    nonisolated static let policyKey = "pipgo.returnPolicy.v1"
    /// The live navigator, so an App Intent performed in-process updates the visible screen.
    static weak var current: PipGoNavigator?
    nonisolated static let log = Logger(subsystem: "pipgo", category: "navigation")

    @Published private(set) var state: PipGoNavigationState
    /// Each increment plays the boot (phosphor reveal + Enclave logo) and lands on STAT › STATUS. Every fresh app
    /// launch boots (the app was closed), as does an explicit Power on from the clock or a return the return
    /// policy calls a boot; a wrist raise inside the policy's time resumes the current screen.
    @Published private(set) var bootRequests = 0
    /// Increments when a deep link (complication, Siri) arrives, so a boot in progress gives way to it at once.
    @Published private(set) var linkRequests = 0
    /// Increments when STATUS asks to power off (long press on its bottom strip); the root plays power-off.
    @Published private(set) var powerOffRequests = 0
    func requestPowerOff() { powerOffRequests += 1 }
    /// After a launch boot, the first activation must not also apply the return-to-clock policy.
    private var skipReturnPolicyOnce = false
    /// What a return shows until the wearer picks in Settings: the boot after 2 minutes away, watchOS's own default
    /// for going back to the watch face, so opening PIP-GO again from the face powers it on and a wrist raise
    /// inside 2 minutes resumes (0.9.7; it was the last screen). A choice made in Settings is kept.
    nonisolated static let defaultPolicy = PipGoReturnPolicy.clockAfterTwoMinutes
    @Published var policy: PipGoReturnPolicy {
        didSet { defaults.set(policy.rawValue, forKey: Self.policyKey) }
    }
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.policy = defaults.string(forKey: Self.policyKey).flatMap(PipGoReturnPolicy.init(rawValue:)) ?? Self.defaultPolicy
        let saved = PipGoNavigationState.decode(defaults.data(forKey: Self.stateKey))
        self.state = saved ?? Self.migrated(defaults)
        Self.current = self
        // Every launch is an opening after the app was closed (swiped away, or ended by watchOS), so it powers on:
        // the Enclave boot, straight into STAT › STATUS (owner request, 0.9.7). Until 0.9.6 a launch within 5 minutes
        // of the app being put away resumed the saved screen without the boot. Opening never stops at the clock's
        // Power on either. A complication or Siri link at launch still opens its own screen (the boot gives way).
        bootRequests = 1
        skipReturnPolicyOnce = true
        mutate { $0.open(.stat, section: "STATUS", options: Self.options(for: .stat)); $0.clockVisible = false; $0.backgroundedAt = nil }
        Self.log.notice("restored tab=\(self.state.tab.title, privacy: .public) section=\(self.section, privacy: .public) clock=\(self.state.clockVisible, privacy: .public)")
    }

    /// Explicit Power on (the clock's power control): boot, then STAT › STATUS underneath, ready as the logo ends.
    func powerOn() {
        mutate { $0.open(.stat, section: "STATUS", options: Self.options(for: .stat)); $0.clockVisible = false }
        bootRequests += 1
    }

    /// Reads the 0.4.1 keys once so an upgrade keeps the wearer's place.
    private static func migrated(_ defaults: UserDefaults) -> PipGoNavigationState {
        let tab = PipGoTab(rawValue: defaults.integer(forKey: "pipgo.selectedTab.v1")) ?? .stat
        let sections = defaults.data(forKey: "pipgo.sections.v1")
            .flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        // A fresh install opens on STAT › STATUS (time in the strip); an upgrade keeps its saved clock flag.
        let clock = defaults.object(forKey: "pipgo.clock.visible") as? Bool ?? false
        return PipGoNavigationState(tab: tab, sections: sections, clockVisible: clock)
    }

    static func options(for tab: PipGoTab) -> [String] {
        ApplicationCatalog.registry?.sections(for: tab) ?? tab.sections
    }

    /// Every tab's sections in rail order (16, INV's five shelves included). The Digital Crown steps through
    /// these in TAB mode; app-category sections (MARKET DATA, …) stay one swipe away in the section bar.
    static let crownStops: [(tab: PipGoTab, section: String)] =
        PipGoTab.allCases.flatMap { tab in tab.sections.map { (tab, $0) } }

    var tab: PipGoTab { state.tab }
    var clockVisible: Bool { state.clockVisible }
    var section: String { state.section(for: state.tab, options: Self.options(for: state.tab)) }
    func section(for tab: PipGoTab) -> String { state.section(for: tab, options: Self.options(for: tab)) }

    var crownIndex: Int {
        Self.crownStops.firstIndex { $0.tab == tab && $0.section == section }
            ?? Self.crownStops.firstIndex { $0.tab == tab } ?? 0
    }

    func open(_ tab: PipGoTab, section: String? = nil) {
        mutate { $0.open(tab, section: section, options: Self.options(for: tab)) }
    }

    func showClock(_ visible: Bool) { mutate { $0.clockVisible = visible } }

    func handle(_ url: URL) {
        guard let link = PipGoDeepLink(url: url) else {
            Self.log.error("ignored url \(url.absoluteString, privacy: .public)")
            return
        }
        Self.log.notice("deep link \(url.absoluteString, privacy: .public)")
        mutate { $0.apply(link, options: link.tab.map(Self.options(for:))) }
        linkRequests += 1
    }

    func scenePhaseChanged(from old: ScenePhase, to new: ScenePhase, at date: Date = .now) {
        switch new {
        case .active:
            var showedClock = false
            if skipReturnPolicyOnce {
                skipReturnPolicyOnce = false
                mutate { $0.backgroundedAt = nil }
            } else {
                // A wrist raise resumes at once. Where the return policy (or an earlier power off) would show the
                // clock and wait for Power on, the boot plays by itself instead and lands on STAT › STATUS.
                mutate { showedClock = $0.becomeActive(at: date, policy: policy) }
                if state.clockVisible {
                    mutate { $0.open(.stat, section: "STATUS", options: Self.options(for: .stat)); $0.clockVisible = false }
                    bootRequests += 1
                }
            }
            Self.log.notice("active policy=\(self.policy.rawValue, privacy: .public) clockForced=\(showedClock, privacy: .public) tab=\(self.tab.title, privacy: .public)")
        default:
            // If the launch never reported a separate activation, the one-time skip must not leak into the next
            // genuine return (it would ignore the return policy once). Launch phases never include .background.
            if new == .background { skipReturnPolicyOnce = false }
            if old == .active || state.backgroundedAt == nil {
                mutate { $0.enterBackground(at: date) }
            }
        }
    }

    private func mutate(_ change: (inout PipGoNavigationState) -> Void) {
        var next = state
        change(&next)
        guard next != state else { return }
        state = next
        defaults.set(next.encoded(), forKey: Self.stateKey)
    }

    /// Used by App Intents, which run without the SwiftUI environment.
    nonisolated static func persistOpen(_ link: PipGoDeepLink, defaults: UserDefaults = .standard) {
        var state = PipGoNavigationState.decode(defaults.data(forKey: stateKey)) ?? PipGoNavigationState()
        state.apply(link)
        defaults.set(state.encoded(), forKey: stateKey)
    }
}
