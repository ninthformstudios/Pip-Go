import Foundation

public enum PipGoLifecycleEvent: String, Codable, CaseIterable, Equatable, Sendable {
    case launched
    case becameActive
    case becameInactive
    case enteredBackground
    case openedDiagnostics
    case checkpoint
}

public struct PipGoLifecycleRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let event: PipGoLifecycleEvent
    public let timestamp: Date
    public let sessionID: UUID
    public let secondsSinceLaunch: TimeInterval
    public let note: String?

    public init(
        id: UUID = UUID(),
        event: PipGoLifecycleEvent,
        timestamp: Date = Date(),
        sessionID: UUID,
        secondsSinceLaunch: TimeInterval,
        note: String? = nil
    ) {
        self.id = id
        self.event = event
        self.timestamp = timestamp
        self.sessionID = sessionID
        self.secondsSinceLaunch = secondsSinceLaunch
        self.note = note
    }
}
