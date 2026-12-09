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

struct ModuleDirectory: View {
    let tab: PipGoTab
    let section: String
    @AppStorage("pipgo.module.selection.v1") private var savedSelection = Data()
    @AppStorage("pipgo.haptics") private var haptics = false
    @State private var presented: TerminalModule?
    @State private var personal = false

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            if let registry = ApplicationCatalog.registry {
                let entries = section == "APPS" ? registry.listing(for: tab) : registry.entries(for: tab, category: section)
                let saved = (try? JSONDecoder().decode([String: String].self, from: savedSelection)) ?? [:]
                let selected = entries.contains { $0.id == saved[tab.title] } ? saved[tab.title] : entries.first?.id
                LazyVStack(alignment: .leading, spacing: 1) {
                    PipGoStatusIndicator(name: section == "APPS" ? "APP CATALOG" : section, value: String(entries.count))
                    PipGoDivider()
                    // Pip-Boy dial: the Crown moves the highlight one app per detent (native Crown haptic);
                    // tapping a row opens it. Touch selection makes no sound unless the wearer turns haptics on.
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(entries) { entry in
                            PipGoSelectionRow(title: entry.name, selected: entry.id == selected) {
                                remember(entry.id, saved: saved)
                                if haptics { WKInterfaceDevice.current().play(.click) }
                                presented = entry
                            }
                            .accessibilityIdentifier("pipgo.module." + entry.id)
                            .id(entry.id)
                        }
                    }
                    .pipGoCrownMenu(entries.map(\.id), selection: Binding(get: { selected }, set: { id in
                        guard let id else { return }
                        remember(id, saved: saved)
                        withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id, anchor: .center) }
                    }))
                    if tab == .inv {
                        PipGoDivider()
                        PipGoSelectionRow(title: "My added apps", value: "›") { personal = true }
                    }
                }
                .onAppear { if let selected { proxy.scrollTo(selected, anchor: .center) } }
            } else {
                Text("App catalog could not load. Reinstall this build to restore its resource.")
            }
        }
        }
        .sheet(item: $presented) { module in PipGoSheet { ModuleDetail(module: module) } }
        .sheet(isPresented: $personal) { PipGoSheet { WatchAppsInventory() } }
    }

    private func remember(_ id: String, saved: [String: String]) {
        var updated = saved
        updated[tab.title] = id
        if let data = try? JSONEncoder().encode(updated), data != savedSelection { savedSelection = data }
    }
}

struct ModuleDetail: View {
    let module: TerminalModule
    var integration: any ModuleResolving = ApplicationCatalog.integration
    @State private var opened = false
    @AppStorage("pipgo.recentApp.id") private var recentApp = ""
    @AppStorage("pipgo.recentApp.until") private var recentAppUntil = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                if let art = OwnerArtCatalog.shared.variant("app." + module.id, at: .now) {
                    TimelineView(.animation(minimumInterval: art.interval, paused: reduced)) { frame in
                        Image(art.frameName(at: frame.date, playing: !reduced))
                            .resizable().interpolation(.high).ownerArtTint(art).scaledToFit().frame(height: 70)
                            .frame(maxWidth: .infinity)
                    }.accessibilityHidden(true)
                }
                PipGoStatusIndicator(name: module.category, value: module.type.rawValue)
                PipGoTerminalText(text: module.name, role: .header)
                PipGoDivider()
                Text(module.explanation).font(TerminalRole.label.font)
                if !module.permissions.isEmpty {
                    Text(module.permissions.joined(separator: ", ")).font(TerminalRole.caption.font)
                }
                switch integration.resolve(module) {
                case .ready(let route):
                    PipGoSelectionRow(title: module.operations.first ?? "Open", selected: true) { opened = true }
                        .accessibilityIdentifier("pipgo.module.action")
                        .sheet(isPresented: $opened) { PipGoSheet { ModuleDestination(route: route) } }
                case .unavailable(let reason):
                    if reason != module.explanation { Text(reason).font(TerminalRole.caption.font) }
                }
            }
        }.foregroundStyle(PipGoDesignSystem.phosphor)
        .onAppear {
            // STATUS shows this app's animation for the next minute.
            recentApp = module.id
            recentAppUntil = Date.now.addingTimeInterval(60).timeIntervalSince1970
        }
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
                    Text("Tap a main tab. Swipe the smaller labels to find a section. APPS lists its Apple app mappings.")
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
