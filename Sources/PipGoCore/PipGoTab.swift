import Foundation

public enum PipGoTab: Int, CaseIterable, Codable, Equatable, Identifiable, Sendable {
    case stat
    case inv
    case data
    case map
    case radio

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .stat: "STAT"
        case .inv: "INV"
        case .data: "DATA"
        case .map: "MAP"
        case .radio: "RADIO"
        }
    }

    public var accessibilityTitle: String {
        switch self {
        case .stat: "Status"
        case .inv: "Watch app inventory"
        case .data: "Quests and journal"
        case .map: "Map and navigation"
        case .radio: "Media and radio"
        }
    }

    public var sections: [String] {
        switch self {
        case .stat: ["STATUS", "SPECIAL", "PERKS"]
        case .inv: ["APPS"]
        case .data: ["QUESTS", "WORKSHOPS", "STATS", "LOGS"]
        case .map: ["WORLD", "LOCAL", "COMPASS"]
        case .radio: ["NOW PLAYING"]          // one screen: waveform + Now Playing
        }
    }

    public func restoredSection(_ saved: String?) -> String {
        if let saved, sections.contains(saved) { return saved }
        return sections[0]
    }

    public static func clamped(index: Int) -> PipGoTab {
        let validIndex = min(max(index, 0), allCases.count - 1)
        return allCases[validIndex]
    }

    public func moving(by offset: Int) -> PipGoTab {
        Self.clamped(index: rawValue + offset)
    }
}
