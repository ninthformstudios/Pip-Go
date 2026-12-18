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
        case .inv: ["TOOLS", "AID", "COMMS", "NAV", "MEDIA"]     // every watch app, one shelf per tab's world
        case .data: ["QUESTS", "WORKSHOPS", "STATS", "LOGS"]
        case .map: ["WORLD", "LOCAL", "COMPASS"]
        case .radio: ["NOW PLAYING"]          // one screen: waveform + Now Playing
        }
    }

    /// The INV shelf for the watch apps that belong to this tab's world (0.9.9: every app lives in INV, so the
    /// other tabs keep only their own screens). STAT's health apps are AID, DATA's are COMMS, and so on.
    public var inventorySection: String {
        switch self {
        case .stat: "AID"
        case .inv: "TOOLS"
        case .data: "COMMS"
        case .map: "NAV"
        case .radio: "MEDIA"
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
