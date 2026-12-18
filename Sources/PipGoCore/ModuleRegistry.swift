import Foundation

enum IntegrationType: String, Codable {
    case direct = "DIRECT"
    case partial = "PARTIAL"
    case handoff = "HANDOFF"
    case unavailable = "UNAVAILABLE"
}

enum ModuleRoute: String, Codable {
    case calculator, stopwatch, timer, worldTime, shortcuts, settings, manual
    case activity, workouts, heart, sleep, mind, noise, vitals, cycle, contacts, recordings, weather
    case calendar, reminders, notes, phone, messages, maps, compass, media, photos
}

struct TerminalModule: Identifiable, Decodable {
    let id, name, appleApp, tab, category: String
    let type: IntegrationType
    let route: ModuleRoute?
    let permissions, hardware, operations: [String]
    let explanation: String
    let handoff: String?
}

struct ModuleRegistry {
    let modules: [TerminalModule]
    enum LoadError: Error { case invalidCatalog }

    init(data: Data) throws {
        let entries = try JSONDecoder().decode([TerminalModule].self, from: data)
        let tabs = Set(PipGoTab.allCases.map(\.title))
        guard !entries.isEmpty, Set(entries.map(\.id)).count == entries.count,
              entries.allSatisfy({ tabs.contains($0.tab) && !$0.id.isEmpty && !$0.category.isEmpty &&
                  ($0.type == .unavailable ? $0.route == nil : $0.route != nil) &&
                  ($0.type != .handoff || $0.handoff != nil) }) else { throw LoadError.invalidCatalog }
        modules = entries
    }

    func entries(for tab: PipGoTab, category: String? = nil) -> [TerminalModule] {
        modules.filter { $0.tab == tab.title && (category == nil || $0.category == category) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// INV › `section`: the apps of the tab whose shelf it is (TOOLS: INV's own, AID: STAT's, COMMS: DATA's, NAV:
    /// MAP's, MEDIA: RADIO's), by name. Every watch app lives in INV since 0.9.9.
    func inventory(_ section: String) -> [TerminalModule] {
        guard let tab = PipGoTab.allCases.first(where: { $0.inventorySection == section }) else { return [] }
        return entries(for: tab)
    }

    /// The section rail for `tab`: its own sections. Until 0.9.8 STAT, DATA and MAP each added an APPS list,
    /// which scattered the apps over four tabs; INV holds them all now.
    func sections(for tab: PipGoTab) -> [String] { tab.sections }
}
