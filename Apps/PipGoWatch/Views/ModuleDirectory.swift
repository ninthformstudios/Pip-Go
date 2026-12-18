import SwiftUI
import WatchKit

enum ApplicationCatalog {
    #if PIPGO_HEALTH
    private static let healthEnabled = true
    #else
    private static let healthEnabled = false
    #endif
    #if PIPGO_WEATHER
    private static let weatherEnabled = true
    #else
    private static let weatherEnabled = false
    #endif
    static let integration = PublicWatchIntegration(healthEnabled: healthEnabled, weatherEnabled: weatherEnabled)
    static let registry: ModuleRegistry? = {
        guard let url = Bundle.main.url(forResource: "module-registry", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? ModuleRegistry(data: data)
    }()
}

/// INV: every watch app PIP-GO knows, on five shelves (TOOLS, AID, COMMS, NAV, MEDIA), one per tab's world.
/// Only the apps PIP-GO can open are listed, and a tap opens one at once (until 0.9.8 it opened a detail page
/// with an Open button). The apps watchOS keeps closed to other apps fold into one LOCKED row at the bottom.
struct ModuleDirectory: View {
    let tab: PipGoTab
    let section: String
    var integration: any ModuleResolving = ApplicationCatalog.integration
    @AppStorage("pipgo.module.selection.v1") private var savedSelection = Data()
    @AppStorage("pipgo.haptics") private var haptics = false
    @AppStorage("pipgo.recentApp.id") private var recentApp = ""
    @AppStorage("pipgo.recentApp.until") private var recentAppUntil = 0.0
    @State private var opened: OpenedApp?
    @State private var locked: LockedShelf?
    @State private var personal = false

    /// The saved highlight, one per shelf.
    private var key: String { tab.title + "." + section }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            if let registry = ApplicationCatalog.registry {
                let shelf = tab == .inv ? registry.inventory(section) : registry.entries(for: tab, category: section)
                let ready = shelf.filter { route(for: $0) != nil }
                let closed = shelf.filter { route(for: $0) == nil }
                let saved = (try? JSONDecoder().decode([String: String].self, from: savedSelection)) ?? [:]
                let selected = ready.contains { $0.id == saved[key] } ? saved[key] : ready.first?.id
                LazyVStack(alignment: .leading, spacing: 1) {
                    // Pip-Boy dial: the Crown moves the highlight one app per detent (native Crown haptic);
                    // tapping a row opens it. Touch selection makes no sound unless the wearer turns haptics on.
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(ready) { entry in
                            PipGoSelectionRow(title: entry.name, selected: entry.id == selected) {
                                remember(entry.id, saved: saved)
                                if haptics { WKInterfaceDevice.current().play(.click) }
                                open(entry)
                            }
                            .accessibilityIdentifier("pipgo.module." + entry.id)
                            .id(entry.id)
                        }
                    }
                    .pipGoCrownMenu(ready.map(\.id), selection: Binding(get: { selected }, set: { id in
                        guard let id else { return }
                        remember(id, saved: saved)
                        withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id, anchor: .center) }
                    }))
                    if tab == .inv && section == "TOOLS" {
                        PipGoSelectionRow(title: "My apps", value: "›") { personal = true }
                            .accessibilityIdentifier("pipgo.inventory.mine")
                    }
                    if !closed.isEmpty {
                        PipGoDivider()
                        PipGoSelectionRow(title: "Locked", value: String(closed.count), dim: true) {
                            locked = LockedShelf(section: section, apps: closed.map { LockedApp(module: $0, reason: reason(for: $0)) })
                        }
                        .accessibilityIdentifier("pipgo.inventory.locked")
                        .accessibilityHint("Apps PIP-GO cannot open")
                    }
                }
                .onAppear { if let selected { proxy.scrollTo(selected, anchor: .center) } }
            } else {
                Text("App catalog could not load. Reinstall this build to restore its resource.")
            }
        }
        }
        .sheet(item: $opened) { app in PipGoSheet { ModuleDestination(route: app.route) } }
        .sheet(item: $locked) { shelf in PipGoSheet { LockedApps(shelf: shelf) } }
        .sheet(isPresented: $personal) { PipGoSheet { WatchAppsInventory() } }
    }

    private func route(for module: TerminalModule) -> ModuleRoute? {
        if case .ready(let route) = integration.resolve(module) { return route }
        return nil
    }

    private func reason(for module: TerminalModule) -> String {
        if case .unavailable(let reason) = integration.resolve(module) { return reason }
        return module.explanation
    }

    private func open(_ module: TerminalModule) {
        guard let route = route(for: module) else { return }
        // STATUS shows this app's animation for the next minute.
        recentApp = module.id
        recentAppUntil = Date.now.addingTimeInterval(60).timeIntervalSince1970
        opened = OpenedApp(id: module.id, route: route)
    }

    private func remember(_ id: String, saved: [String: String]) {
        var updated = saved
        updated[key] = id
        if let data = try? JSONEncoder().encode(updated), data != savedSelection { savedSelection = data }
    }
}

private struct OpenedApp: Identifiable {
    let id: String
    let route: ModuleRoute
}

private struct LockedApp: Identifiable {
    let module: TerminalModule
    let reason: String
    var id: String { module.id }
}

private struct LockedShelf: Identifiable {
    let section: String
    let apps: [LockedApp]
    var id: String { section }
}

/// A shelf's locked apps, each with the one line that says why PIP-GO cannot open it.
private struct LockedApps: View {
    let shelf: LockedShelf

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                PipGoTerminalText(text: shelf.section + " · LOCKED", role: .header)
                Text("watchOS keeps these closed to other apps. Open them from the watch's app list.")
                    .font(TerminalRole.caption.font).foregroundStyle(PipGoDesignSystem.phosphorDim)
                PipGoDivider()
                ForEach(shelf.apps) { item in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.module.name).font(TerminalRole.label.font)
                        Text(item.reason).font(TerminalRole.caption.font).foregroundStyle(PipGoDesignSystem.phosphorDim)
                            .lineLimit(3)
                    }
                    .accessibilityElement(children: .combine)
                    .padding(.vertical, 2)
                }
            }
        }
        .foregroundStyle(PipGoDesignSystem.phosphor)
    }
}

struct ModuleDestination: View {
    let route: ModuleRoute
    @ViewBuilder var body: some View {
        switch route {
        case .calculator, .stopwatch, .timer, .worldTime: UtilityModuleView(route: route.rawValue)
        case .contacts, .recordings, .activity, .workouts, .heart, .sleep, .mind, .noise, .vitals, .cycle, .weather:
            ServiceModuleView(route: route.rawValue)
        case .calendar, .reminders: WatchAgenda(reminders: route == .reminders)
        case .notes: FieldDataView(section: "LOGS")
        case .maps, .compass: ScrollView { PipGoMapModule(section: route == .maps ? "WORLD" : "COMPASS") }
        case .media: NowPlayingView()
        case .phone, .messages: SystemRecipientView(route: route)
        case .photos: FieldPhotoPicker()
        case .settings: TerminalPreferences()
        case .shortcuts: Text("In Shortcuts, search PIP-GO and choose Open Terminal. Add the action to a shortcut on your watch.")
        case .manual:
            ScrollView {
                PipGoDetailPanel(title: "FIELD MANUAL") {
                    Text("Tap a main tab. Swipe the smaller labels to find a section. INV holds every watch app PIP-GO can open, on five shelves.")
                    Text("Turn the Crown to scroll. Tap ⟲ SCR in the footer (or long-press the tab rail) for TAB mode: each Crown click moves to the next main section.")
                    Text("Tap a row for available actions. Dismiss the sheet to return.")
                    Text("Tap the footer time for the clock. Its gear sets On return, power animations, display and the wrist-raise test.")
                }.font(.caption)
            }
        }
    }
}

struct TerminalPreferences: View {
    @AppStorage("pipgo.display.crt") private var texture = true
    @AppStorage("pipgo.haptics") private var haptics = false
    var body: some View {
        VStack { Toggle("Scanlines", isOn: $texture); Toggle("Selection haptics", isOn: $haptics) }
    }
}
