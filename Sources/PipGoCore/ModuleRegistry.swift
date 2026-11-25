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

    func sections(for tab: PipGoTab) -> [String] {
        guard tab != .inv else { return tab.sections }
        var names = tab.sections
        for entry in modules where entry.tab == tab.title && !names.contains(entry.category) { names.append(entry.category) }
        names.insert("APPS", at: 1)
        return names
    }
}
