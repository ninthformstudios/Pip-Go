import Foundation

/// A complication, Smart Stack or Shortcut link into the terminal: `pipgo://open?tab=data&section=LOGS`.
/// `pipgo://clock` shows the clock screen.
public struct PipGoDeepLink: Equatable, Sendable {
    public static let scheme = "pipgo"
    public var tab: PipGoTab?
    public var section: String?
    public var showsClock: Bool

    public init(tab: PipGoTab? = nil, section: String? = nil, showsClock: Bool = false) {
        self.tab = tab
        self.section = section
        self.showsClock = showsClock
    }

    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let host = (components.host ?? "").lowercased()
        let items = components.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        switch host {
        case "clock":
            self.init(showsClock: true)
        case "open", "":
            let tab = value("tab").flatMap(PipGoTab.init(title:))
            // The navigator validates the section against the tab's list and falls back to the first.
            let section = value("section")?.uppercased()
            if let tab, section == "APPS" {
                // Links from before 0.9.9, when each tab had an APPS list: that tab's apps now sit on an INV shelf.
                self.init(tab: .inv, section: tab.inventorySection)
            } else {
                self.init(tab: tab, section: tab == nil ? nil : section)
            }
        default:
            return nil
        }
    }

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        if showsClock { components.host = "clock"; return components.url! }
        components.host = "open"
        var items: [URLQueryItem] = []
        if let tab { items.append(URLQueryItem(name: "tab", value: tab.title.lowercased())) }
        if let section { items.append(URLQueryItem(name: "section", value: section)) }
        components.queryItems = items.isEmpty ? nil : items
        return components.url!
    }
}

public extension PipGoTab {
    /// Accepts "STAT", "stat", "Inv", or a raw index ("2").
    init?(title: String) {
        if let index = Int(title), let tab = PipGoTab(rawValue: index) { self = tab; return }
        guard let tab = PipGoTab.allCases.first(where: { $0.title.caseInsensitiveCompare(title) == .orderedSame }) else { return nil }
        self = tab
    }
}

/// What PIP-GO shows when it becomes active again after being in the background.
/// The terminal header always shows the time, so every screen is readable on wrist raise.
public enum PipGoReturnPolicy: String, CaseIterable, Codable, Sendable, Identifiable {
    case lastScreen
    case clockAfterTwoMinutes
    case clockAfterOneHour
    case alwaysClock

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .lastScreen: "Last screen"
        case .clockAfterTwoMinutes: "Boot after 2 min"       // the boot plays by itself; no Power on to press
        case .clockAfterOneHour: "Boot after 1 hr"
        case .alwaysClock: "Boot every time"
        }
    }

    public var threshold: TimeInterval? {
        switch self {
        case .lastScreen: nil
        case .clockAfterTwoMinutes: 120
        case .clockAfterOneHour: 3_600
        case .alwaysClock: 0
        }
    }

    /// - Parameters:
    ///   - backgroundedAt: when the scene last entered the background, or nil if unknown.
    ///   - now: the activation time.
    public func showsClockOnReturn(backgroundedAt: Date?, now: Date) -> Bool {
        guard let threshold else { return false }
        guard let backgroundedAt else { return threshold == 0 }
        return now.timeIntervalSince(backgroundedAt) >= threshold
    }
}

/// The persisted navigation position. Stored as one JSON value so tab, section and clock flag stay consistent.
public struct PipGoNavigationState: Codable, Equatable, Sendable {
    public var tab: PipGoTab
    public var sections: [String: String]
    public var clockVisible: Bool
    public var backgroundedAt: Date?

    public init(tab: PipGoTab = .stat, sections: [String: String] = [:], clockVisible: Bool = true, backgroundedAt: Date? = nil) {
        self.tab = tab
        self.sections = sections
        self.clockVisible = clockVisible
        self.backgroundedAt = backgroundedAt
    }

    public func section(for tab: PipGoTab, options: [String]? = nil) -> String {
        let choices = options ?? tab.sections
        if let saved = sections[tab.title], choices.contains(saved) { return saved }
        return choices.first ?? tab.sections[0]
    }

    public mutating func open(_ tab: PipGoTab, section: String? = nil, options: [String]? = nil) {
        self.tab = tab
        if let section {
            let choices = options ?? tab.sections
            sections[tab.title] = choices.contains(section) ? section : (choices.first ?? tab.sections[0])
        }
        clockVisible = false
    }

    public mutating func apply(_ link: PipGoDeepLink, options: [String]? = nil) {
        if link.showsClock { clockVisible = true; return }
        if let tab = link.tab { open(tab, section: link.section, options: options) } else { clockVisible = false }
    }

    public mutating func enterBackground(at date: Date) { backgroundedAt = date }

    /// Returns true when the clock was brought forward by the return policy.
    @discardableResult
    public mutating func becomeActive(at date: Date, policy: PipGoReturnPolicy) -> Bool {
        defer { backgroundedAt = nil }
        guard backgroundedAt != nil || policy == .alwaysClock else { return false }
        if policy.showsClockOnReturn(backgroundedAt: backgroundedAt, now: date) {
            clockVisible = true
            return true
        }
        return false
    }

    public static func decode(_ data: Data?) -> PipGoNavigationState? {
        guard let data, !data.isEmpty else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(PipGoNavigationState.self, from: data)
    }

    public func encoded() -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)) ?? Data()
    }
}
