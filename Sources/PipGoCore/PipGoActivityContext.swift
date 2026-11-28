import Foundation

/// A workout the wearer starts inside PIP-GO. Persisted so the animation and elapsed time survive relaunch.
public struct PipGoWorkoutSession: Codable, Equatable, Sendable {
    public var kind: PipGoWorkoutKind
    public var startedAt: Date
    public var pausedAt: Date?
    public var pausedTotal: TimeInterval

    public init(kind: PipGoWorkoutKind, startedAt: Date, pausedAt: Date? = nil, pausedTotal: TimeInterval = 0) {
        self.kind = kind
        self.startedAt = startedAt
        self.pausedAt = pausedAt
        self.pausedTotal = pausedTotal
    }

    /// A saved workout this old was never ended (app or Health session stopped without it). Dropped on launch so
    /// STATUS does not stay on the workout animation, at workout priority, indefinitely.
    public static let maximumAge: TimeInterval = 12 * 3600
    public func isStale(at date: Date) -> Bool { date.timeIntervalSince(startedAt) > Self.maximumAge }

    public var isPaused: Bool { pausedAt != nil }

    public func elapsed(at now: Date) -> TimeInterval {
        let end = pausedAt ?? now
        return max(0, end.timeIntervalSince(startedAt) - pausedTotal)
    }

    public mutating func pause(at now: Date) { if pausedAt == nil { pausedAt = now } }

    public mutating func resume(at now: Date) {
        guard let pausedAt else { return }
        pausedTotal += max(0, now.timeIntervalSince(pausedAt))
        self.pausedAt = nil
    }

    /// While paused the character rests instead of exercising.
    public var animationWorkout: PipGoWorkoutKind? { isPaused ? nil : kind }

    public static func elapsedLabel(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let h = total / 3600, m = total / 60 % 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

public extension PipGoWorkoutKind {
    static let selectable: [PipGoWorkoutKind] = [.walking, .running, .cycling, .strength, .swimming, .other]

    var title: String {
        switch self {
        case .strength: "Strength"
        case .running: "Run"
        case .walking: "Walk"
        case .cycling: "Cycle"
        case .swimming: "Swim"
        case .other: "Other"
        }
    }
}

/// Opt-in, on-device classification of a calendar event into an animation category.
/// Uses whole-word keyword matches on title and calendar name. Nothing leaves the watch.
public struct PipGoCalendarClassifier: Sendable {
    public struct Event: Equatable, Sendable {
        public var title: String
        public var calendarTitle: String
        public var start: Date
        public var end: Date
        public var isAllDay: Bool
        public init(title: String, calendarTitle: String = "", start: Date, end: Date, isAllDay: Bool = false) {
            self.title = title
            self.calendarTitle = calendarTitle
            self.start = start
            self.end = end
            self.isAllDay = isAllDay
        }
    }

    public static let keywords: [PipGoCalendarCategory: [String]] = [
        .medical: ["doctor", "dr", "dentist", "dental", "clinic", "hospital", "appointment", "physio",
                   "therapy", "therapist", "checkup", "vaccine", "pharmacy", "optometrist", "medical"],
        .birthday: ["birthday", "bday", "anniversary", "party", "celebration"],
        .work: ["meeting", "standup", "stand-up", "sync", "1:1", "review", "interview", "call", "work",
                "office", "shift", "deadline", "presentation", "client", "sprint"],
        .personal: ["gym", "lunch", "dinner", "date", "family", "personal", "home"]
    ]

    /// Earlier entries win when an event matches more than one category.
    public static let precedence: [PipGoCalendarCategory] = [.medical, .birthday, .work, .personal]

    public init() {}

    public func category(for event: Event) -> PipGoCalendarCategory {
        let haystack = (event.title + " " + event.calendarTitle).lowercased()
        let words = Set(haystack.split { !($0.isLetter || $0.isNumber || $0 == ":" || $0 == "-") }.map(String.init))
        if event.calendarTitle.lowercased().contains("birthday") { return .birthday }
        for category in Self.precedence {
            if (Self.keywords[category] ?? []).contains(where: { words.contains($0) }) { return category }
        }
        return .uncategorized
    }

    /// The event that should drive the character now: one in progress, otherwise one starting within `lead`.
    /// All-day events count only for birthdays.
    public func current(from events: [Event], at now: Date, lead: TimeInterval = 15 * 60) -> (Event, PipGoCalendarCategory)? {
        let candidates = events
            .map { ($0, category(for: $0)) }
            .filter { event, category in
                if event.isAllDay { return category == .birthday && event.start <= now && now < event.end }
                return event.start.addingTimeInterval(-lead) <= now && now < event.end
            }
            .sorted { $0.0.start < $1.0.start }
        return candidates.first { $0.1 != .uncategorized } ?? candidates.first
    }
}

/// An original effect drawn in code around the character frames.
public enum PipGoArtEffect: String, Equatable, Sendable {
    case none
    case ringBurst      // expanding ring arcs
    case confetti       // falling phosphor squares
    case breathe        // slow inhale/exhale halo
    case pulse          // attention pulse
}

/// How each animation is drawn from the owner-supplied Vault Boy frames plus an SF Symbol prop and an effect.
/// `customPrefix` names an optional owner-supplied frame set (e.g. "Meditate0"…"Meditate7" in the asset
/// catalog); when present it replaces the reused walk/rope frames for that animation.
public struct PipGoArtwork: Equatable, Sendable {
    public let framePrefix: String
    public let frameCount: Int
    public let interval: Double
    public let prop: String?
    public let label: String
    public let bob: Bool
    public var effect: PipGoArtEffect = .none
    public var customPrefix: String? = nil

    /// The owner art slot for an animation: images named `<slot>0`, `<slot>1`, … replace the default frames.
    public static func slot(for animation: PipGoAnimationID) -> String { animation.rawValue }

    public static func artwork(for animation: PipGoAnimationID, ropeSession: Bool = false) -> PipGoArtwork {
        var art = baseArtwork(for: animation, ropeSession: ropeSession)
        art.customPrefix = ropeSession && animation == .activeMotion ? "jumpRope" : slot(for: animation)
        return art
    }

    private static func baseArtwork(for animation: PipGoAnimationID, ropeSession: Bool) -> PipGoArtwork {
        if ropeSession && animation == .activeMotion {
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.20, prop: nil, label: "Jump rope", bob: false)
        }
        switch animation {
        case .walking: return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: nil, label: "Walking", bob: false)
        case .running: return .init(framePrefix: "Walk", frameCount: 8, interval: 0.08, prop: "figure.run", label: "Running", bob: true)
        case .cycling: return .init(framePrefix: "Walk", frameCount: 8, interval: 0.12, prop: "bicycle", label: "Cycling", bob: false)
        case .swimming: return .init(framePrefix: "Walk", frameCount: 8, interval: 0.22, prop: "figure.pool.swim", label: "Swimming", bob: true)
        case .strengthTraining: return .init(framePrefix: "Rope", frameCount: 4, interval: 0.30, prop: "dumbbell.fill", label: "Strength", bob: true)
        case .activeMotion: return .init(framePrefix: "Rope", frameCount: 4, interval: 0.20, prop: "flame.fill", label: "Workout", bob: false)
        case .clipboard: return .init(framePrefix: "Walk", frameCount: 1, interval: 0.6, prop: "list.clipboard", label: "On duty", bob: true)
        case .medical: return .init(framePrefix: "Walk", frameCount: 1, interval: 0.6, prop: "cross.case.fill", label: "Medical", bob: true)
        case .celebration: return .init(framePrefix: "Rope", frameCount: 4, interval: 0.18, prop: "party.popper.fill", label: "Celebrate", bob: true)
        case .mapReading: return .init(framePrefix: "Walk", frameCount: 8, interval: 0.18, prop: "map.fill", label: "Navigating", bob: false)
        case .radioTuning: return .init(framePrefix: "Walk", frameCount: 1, interval: 0.5, prop: "radio.fill", label: "Tuning", bob: true)
        case .resting: return .init(framePrefix: "Walk", frameCount: 1, interval: 1, prop: nil, label: "Stationary", bob: false)
        case .sleeping: return .init(framePrefix: "Walk", frameCount: 1, interval: 1, prop: "zzz", label: "Sleeping", bob: false)
        case .lowBatteryWarning: return .init(framePrefix: "Walk", frameCount: 1, interval: 1, prop: "battery.25percent", label: "Low battery", bob: false)
        case .idleScan: return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: nil, label: "Walking", bob: false)
        case .moveRingClosed:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.16, prop: "flame.fill", label: "Move ring closed", bob: true,
                         effect: .ringBurst)
        case .exerciseRingClosed:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.16, prop: "figure.run", label: "Exercise ring closed", bob: true,
                         effect: .ringBurst)
        case .standRingClosed:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.16, prop: "figure.stand", label: "Stand ring closed", bob: true,
                         effect: .ringBurst)
        case .allRingsClosed:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.12, prop: "trophy.fill", label: "All rings closed", bob: true,
                         effect: .confetti)
        case .meditating:
            return .init(framePrefix: "Walk", frameCount: 1, interval: 0.5, prop: "leaf.fill", label: "Meditating", bob: false,
                         effect: .breathe)
        case .meditationComplete:
            return .init(framePrefix: "Walk", frameCount: 1, interval: 0.6, prop: "checkmark.seal.fill", label: "Meditated", bob: true,
                         effect: .pulse)
        case .achievementEarned:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.14, prop: "medal.fill", label: "Achievement", bob: true,
                         effect: .confetti)
        case .questCompleted:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.14, prop: "checkmark.seal.fill", label: "Quest complete", bob: true, effect: .confetti)
        case .questAdded:
            return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: "list.bullet.clipboard", label: "New quest", bob: false, effect: .pulse)
        case .noteRecorded:
            return .init(framePrefix: "Walk", frameCount: 1, interval: 0.6, prop: "pencil", label: "Field note", bob: true, effect: .pulse)
        case .workshopCreated:
            return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: "hammer.fill", label: "Workshop", bob: false, effect: .pulse)
        case .statIncreased:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.16, prop: "arrow.up.circle.fill", label: "Stat up", bob: true, effect: .ringBurst)
        case .perkEarned:
            return .init(framePrefix: "Rope", frameCount: 4, interval: 0.14, prop: "star.fill", label: "Perk earned", bob: true, effect: .confetti)
        case .surprise:
            return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: nil, label: "Surprise", bob: false)
        case .appInUse:
            return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: "square.grid.2x2.fill", label: "On the job", bob: false,
                         effect: .pulse)
        case .standReminder:
            return .init(framePrefix: "Walk", frameCount: 8, interval: 0.15, prop: "figure.stand", label: "Time to stand", bob: true,
                         effect: .pulse)
        }
    }

    /// The frame image to show at a moment in time. Reduce Motion or a paused cadence always gets frame 0.
    public func frameName(at date: Date, playing: Bool) -> String {
        guard playing, frameCount > 1 else { return framePrefix + "0" }
        let index = Int(date.timeIntervalSinceReferenceDate / interval) % frameCount
        return framePrefix + String(index)
    }
}
