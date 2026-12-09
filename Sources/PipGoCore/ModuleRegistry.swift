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

    /// Tabs whose apps are listed in INV › APPS rather than in an APPS section of their own: RADIO is one screen
    /// (NOW PLAYING), so Music, Podcasts, Photos and the rest it files join the inventory's list.
    static let listedInInventory: Set<PipGoTab> = [.inv, .radio]

    /// The apps an APPS section lists: INV › APPS shows its own apps and RADIO's, every other tab its own.
    func listing(for tab: PipGoTab) -> [TerminalModule] {
        guard tab == .inv else { return entries(for: tab) }
        return modules.filter { app in Self.listedInInventory.contains { $0.title == app.tab } }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The tab's own sections, then one APPS section with every watch app filed under the tab (4 or 5 in all).
    /// Apps used to get a section per category as well (up to 14 per tab), which buried the main sections.
    func sections(for tab: PipGoTab) -> [String] {
        guard !Self.listedInInventory.contains(tab) else { return tab.sections }
        return tab.sections + (modules.contains { $0.tab == tab.title } ? ["APPS"] : [])
    }
}
