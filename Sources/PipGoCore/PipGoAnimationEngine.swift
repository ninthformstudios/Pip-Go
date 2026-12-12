import Foundation

public enum PipGoAnimationID: String, CaseIterable, Codable, Equatable, Sendable {
    case idleScan
    case activeMotion
    case strengthTraining
    case running
    case walking
    case cycling
    case swimming
    case resting
    case sleeping
    case clipboard
    case medical
    case celebration
    case mapReading
    case radioTuning
    case lowBatteryWarning
    case moveRingClosed
    case exerciseRingClosed
    case standRingClosed
    case allRingsClosed
    case meditating
    case meditationComplete
    case standReminder
    case achievementEarned
    case appInUse
    case questCompleted
    case questAdded
    case noteRecorded
    case workshopCreated
    case statIncreased
    case perkEarned
    case surprise
}

public enum PipGoWorkoutKind: String, Codable, Equatable, Sendable {
    case strength
    case running
    case walking
    case cycling
    case swimming
    case other
}

public enum PipGoObservedMotion: String, Equatable, Sendable {
    case walking, running, cycling, resting
    var animation: PipGoAnimationID {
        switch self {
        case .walking: .walking
        case .running: .running
        case .cycling: .cycling
        case .resting: .resting
        }
    }
}

public enum PipGoCalendarCategory: String, Codable, Equatable, Sendable {
    case work
    case medical
    case birthday
    case personal
    case uncategorized
}

public enum PipGoAppVisibility: String, Codable, Equatable, Sendable {
    case active
    case inactive
    case background
}

public enum PipGoRenderCadence: String, Codable, Equatable, Sendable {
    case live
    case seconds
    case minutes
}

public enum PipGoAnimationIntensity: String, Codable, Equatable, Sendable {
    case staticFrame
    case subtle
    case full
}

public struct PipGoAnimationContext: Equatable, Sendable {
    public var workout: PipGoWorkoutKind?
    public var observedMotion: PipGoObservedMotion?
    public var calendarCategory: PipGoCalendarCategory?
    public var navigationIsActive: Bool
    public var mediaIsPlaying: Bool
    public var batteryFraction: Double?
    public var isResting: Bool
    public var isSleeping: Bool
    public var manualOverride: PipGoAnimationID?
    /// A one-shot celebration (ring closed, meditation finished) that is still within its display window.
    public var celebration: PipGoAnimationID?
    public var isMeditating: Bool
    public var meditatedRecently: Bool
    public var standReminderDue: Bool
    /// A watch-app module was opened in PIP-GO within the last minute.
    public var appInUse: Bool
    /// A wrist-raise surprise clip is playing (lowest priority above the idle walk; real triggers pre-empt it).
    public var surprise: Bool
    /// The wearer tapped Vault Boy on STATUS: the clip it started plays once over every state but a manual override,
    /// because they asked for it (0.9.7). It is the same one-shot `surprise` animation, at 950.
    public var tapped: Bool
    public var reduceMotion: Bool
    public var visibility: PipGoAppVisibility
    public var cadence: PipGoRenderCadence

    public init(
        workout: PipGoWorkoutKind? = nil,
        observedMotion: PipGoObservedMotion? = nil,
        calendarCategory: PipGoCalendarCategory? = nil,
        navigationIsActive: Bool = false,
        mediaIsPlaying: Bool = false,
        batteryFraction: Double? = nil,
        isResting: Bool = false,
        isSleeping: Bool = false,
        manualOverride: PipGoAnimationID? = nil,
        celebration: PipGoAnimationID? = nil,
        isMeditating: Bool = false,
        meditatedRecently: Bool = false,
        standReminderDue: Bool = false,
        appInUse: Bool = false,
        surprise: Bool = false,
        tapped: Bool = false,
        reduceMotion: Bool = false,
        visibility: PipGoAppVisibility = .active,
        cadence: PipGoRenderCadence = .live
    ) {
        self.workout = workout
        self.observedMotion = observedMotion
        self.calendarCategory = calendarCategory
        self.navigationIsActive = navigationIsActive
        self.mediaIsPlaying = mediaIsPlaying
        self.batteryFraction = batteryFraction
        self.isResting = isResting
        self.isSleeping = isSleeping
        self.manualOverride = manualOverride
        self.celebration = celebration
        self.isMeditating = isMeditating
        self.meditatedRecently = meditatedRecently
        self.standReminderDue = standReminderDue
        self.appInUse = appInUse
        self.surprise = surprise
        self.tapped = tapped
        self.reduceMotion = reduceMotion
        self.visibility = visibility
        self.cadence = cadence
    }
}

public struct PipGoAnimationDecision: Equatable, Sendable {
    public let animation: PipGoAnimationID
    public let intensity: PipGoAnimationIntensity
    public let priority: Int
    public let reason: String

    public init(
        animation: PipGoAnimationID,
        intensity: PipGoAnimationIntensity,
        priority: Int,
        reason: String
    ) {
        self.animation = animation
        self.intensity = intensity
        self.priority = priority
        self.reason = reason
    }
}

public struct PipGoAnimationEngine: Sendable {
    private struct Candidate {
        let animation: PipGoAnimationID
        let priority: Int
        let order: Int
        let reason: String
    }

    public init() {}

    public func decide(for context: PipGoAnimationContext) -> PipGoAnimationDecision {
        let selected = candidates(for: context).max {
            if $0.priority == $1.priority {
                return $0.order > $1.order
            }
            return $0.priority < $1.priority
        } ?? Candidate(animation: .walking, priority: 0, order: 99, reason: "Default walking artwork")

        return PipGoAnimationDecision(
            animation: selected.animation,
            intensity: intensity(for: context, selected: selected.animation),
            priority: selected.priority,
            reason: selected.reason
        )
    }

    private func candidates(for context: PipGoAnimationContext) -> [Candidate] {
        var values: [Candidate] = [
            Candidate(animation: .walking, priority: 0, order: 99, reason: "Default walking artwork")
        ]

        if let override = context.manualOverride {
            values.append(Candidate(
                animation: override,
                priority: 1_000,
                order: 0,
                reason: "User-selected manual override"
            ))
        }

        if let battery = context.batteryFraction, (0...0.10).contains(battery) {
            values.append(Candidate(
                animation: .lowBatteryWarning,
                priority: 900,
                order: 1,
                reason: "Battery is at or below ten percent"
            ))
        }

        if let celebration = context.celebration {
            values.append(Candidate(
                animation: celebration,
                priority: 850,
                order: 2,
                reason: Self.celebrationReason(celebration)
            ))
        }

        if context.isMeditating {
            values.append(Candidate(animation: .meditating, priority: 780, order: 3, reason: "Meditation in progress"))
        }

        if context.standReminderDue {
            values.append(Candidate(animation: .standReminder, priority: 620, order: 5, reason: "Stand for a minute this hour"))
        }

        if context.surprise {
            values.append(Candidate(animation: .surprise, priority: 120, order: 9, reason: "Wrist-raise surprise"))
        }

        if context.tapped {
            values.append(Candidate(animation: .surprise, priority: 950, order: 0, reason: "Vault Boy was tapped"))
        }

        if context.appInUse {
            values.append(Candidate(animation: .appInUse, priority: 560, order: 6, reason: "Watch app in use"))
        }

        if context.meditatedRecently {
            values.append(Candidate(animation: .meditationComplete, priority: 550, order: 6, reason: "Meditated in the last 10 minutes"))
        }

        if let workout = context.workout {
            values.append(Candidate(
                animation: animation(for: workout),
                priority: 800,
                order: 2,
                reason: "A workout is active"
            ))
        }

        if let motion = context.observedMotion {
            values.append(Candidate(animation: motion.animation, priority: 450, order: 8, reason: "Observed motion"))
        }

        if context.navigationIsActive {
            values.append(Candidate(
                animation: .mapReading,
                priority: 700,
                order: 3,
                reason: "Navigation is active"
            ))
        }

        if context.mediaIsPlaying {
            values.append(Candidate(
                animation: .radioTuning,
                priority: 650,
                order: 4,
                reason: "Media is playing"
            ))
        }

        if let category = context.calendarCategory {
            values.append(Candidate(
                animation: animation(for: category),
                priority: 600,
                order: 5,
                reason: "Current calendar category is \(category.rawValue)"
            ))
        }

        if context.isSleeping {
            values.append(Candidate(
                animation: .sleeping,
                priority: 500,
                order: 6,
                reason: "Sleep context is active"
            ))
        } else if context.isResting {
            values.append(Candidate(
                animation: .resting,
                priority: 400,
                order: 7,
                reason: "Rest context is active"
            ))
        }

        return values
    }

    private func intensity(
        for context: PipGoAnimationContext,
        selected animation: PipGoAnimationID
    ) -> PipGoAnimationIntensity {
        guard !context.reduceMotion, context.visibility == .active else {
            return .staticFrame
        }

        switch context.cadence {
        case .minutes:
            return .staticFrame
        case .seconds:
            return .subtle
        case .live:
            return animation == .idleScan ? .subtle : .full
        }
    }

    static func celebrationReason(_ id: PipGoAnimationID) -> String {
        switch id {
        case .moveRingClosed: "Move ring closed"
        case .exerciseRingClosed: "Exercise ring closed"
        case .standRingClosed: "Stand ring closed"
        case .allRingsClosed: "All three rings closed"
        case .meditationComplete: "Meditation complete"
        case .achievementEarned: "Achievement earned"
        case .questCompleted: "Quest complete"
        case .questAdded: "New quest"
        case .noteRecorded: "Field note saved"
        case .workshopCreated: "Workshop started"
        case .statIncreased: "SPECIAL stat up"
        case .perkEarned: "Perk earned"
        default: "Celebration"
        }
    }

    private func animation(for workout: PipGoWorkoutKind) -> PipGoAnimationID {
        switch workout {
        case .strength: .strengthTraining
        case .running: .running
        case .walking: .walking
        case .cycling: .cycling
        case .swimming: .swimming
        case .other: .activeMotion
        }
    }

    private func animation(for category: PipGoCalendarCategory) -> PipGoAnimationID {
        switch category {
        case .work: .clipboard
        case .medical: .medical
        case .birthday: .celebration
        case .personal, .uncategorized: .idleScan
        }
    }
}
