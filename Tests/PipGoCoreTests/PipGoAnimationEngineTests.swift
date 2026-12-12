import XCTest
@testable import PipGoCore

final class PipGoAnimationEngineTests: XCTestCase {
    private let engine = PipGoAnimationEngine()

    func testWorkoutLeftRunningOver12HoursIsStale() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let session = PipGoWorkoutSession(kind: .running, startedAt: start)
        XCTAssertFalse(session.isStale(at: start.addingTimeInterval(3 * 3600)), "a long workout is not stale")
        XCTAssertFalse(session.isStale(at: start.addingTimeInterval(12 * 3600)))
        XCTAssertTrue(session.isStale(at: start.addingTimeInterval(12 * 3600 + 1)), "never ended: dropped on launch")
    }

    func testManualOverrideWinsEveryOtherRule() {
        let context = PipGoAnimationContext(
            workout: .running,
            navigationIsActive: true,
            batteryFraction: 0.02,
            manualOverride: .celebration
        )

        let decision = engine.decide(for: context)

        XCTAssertEqual(decision.animation, .celebration)
        XCTAssertEqual(decision.priority, 1_000)
    }

    func testLowBatteryWinsWorkout() {
        let context = PipGoAnimationContext(
            workout: .strength,
            batteryFraction: 0.10
        )

        XCTAssertEqual(engine.decide(for: context).animation, .lowBatteryWarning)
    }

    func testWorkoutMappingsAreDeterministic() {
        let expected: [(PipGoWorkoutKind, PipGoAnimationID)] = [
            (.strength, .strengthTraining),
            (.running, .running),
            (.walking, .walking),
            (.cycling, .cycling),
            (.swimming, .swimming),
            (.other, .activeMotion)
        ]

        for (workout, animation) in expected {
            XCTAssertEqual(
                engine.decide(for: PipGoAnimationContext(workout: workout)).animation,
                animation
            )
        }
    }

    func testNavigationWinsMediaAndCalendar() {
        let context = PipGoAnimationContext(
            calendarCategory: .birthday,
            navigationIsActive: true,
            mediaIsPlaying: true
        )

        XCTAssertEqual(engine.decide(for: context).animation, .mapReading)
    }

    func testCalendarMappings() {
        XCTAssertEqual(
            engine.decide(for: PipGoAnimationContext(calendarCategory: .work)).animation,
            .clipboard
        )
        XCTAssertEqual(
            engine.decide(for: PipGoAnimationContext(calendarCategory: .medical)).animation,
            .medical
        )
        XCTAssertEqual(
            engine.decide(for: PipGoAnimationContext(calendarCategory: .birthday)).animation,
            .celebration
        )
    }

    func testReducedMotionForcesStaticFrame() {
        let context = PipGoAnimationContext(
            workout: .running,
            reduceMotion: true
        )

        XCTAssertEqual(engine.decide(for: context).intensity, .staticFrame)
    }

    func testInactiveAndBackgroundForceStaticFrame() {
        for visibility in [PipGoAppVisibility.inactive, .background] {
            let context = PipGoAnimationContext(
                workout: .running,
                visibility: visibility
            )
            XCTAssertEqual(engine.decide(for: context).intensity, .staticFrame)
        }
    }

    func testCadenceReducesAnimationIntensity() {
        XCTAssertEqual(
            engine.decide(for: PipGoAnimationContext(workout: .running, cadence: .live)).intensity,
            .full
        )
        XCTAssertEqual(
            engine.decide(for: PipGoAnimationContext(workout: .running, cadence: .seconds)).intensity,
            .subtle
        )
        XCTAssertEqual(
            engine.decide(for: PipGoAnimationContext(workout: .running, cadence: .minutes)).intensity,
            .staticFrame
        )
    }

    func testFallbackIsWalkingEvenWhenBatteryIsUnknown() {
        let decision = engine.decide(for: PipGoAnimationContext())

        XCTAssertEqual(decision.animation, .walking)
        XCTAssertEqual(engine.decide(for: .init(batteryFraction: -1)).animation, .walking)
        XCTAssertEqual(decision.intensity, .full)
        XCTAssertEqual(decision.priority, 0)
    }

    func testMotionAndExplicitSessionPrecedence() {
        for motion in [PipGoObservedMotion.walking, .running, .cycling, .resting] {
            XCTAssertEqual(engine.decide(for: .init(observedMotion: motion)).animation, motion.animation)
        }
        XCTAssertEqual(engine.decide(for: .init(workout: .other, observedMotion: .resting)).animation, .activeMotion)
        XCTAssertEqual(engine.decide(for: .init(workout: .other, observedMotion: .running, batteryFraction: 0.05)).animation, .lowBatteryWarning)
        XCTAssertEqual(engine.decide(for: .init(observedMotion: .running, reduceMotion: true)).intensity, .staticFrame)
    }

    /// A tap on Vault Boy plays its clip over every state but a manual override; a wrist-raise surprise still loses.
    func testTappedClipWinsOverEverythingButAnOverride() {
        XCTAssertEqual(engine.decide(for: .init(tapped: true)).animation, .surprise)
        XCTAssertEqual(engine.decide(for: .init(tapped: true)).priority, 950)
        XCTAssertEqual(engine.decide(for: .init(isSleeping: true, tapped: true)).animation, .surprise)
        XCTAssertEqual(engine.decide(for: .init(workout: .running, celebration: .moveRingClosed, tapped: true)).animation, .surprise)
        XCTAssertEqual(engine.decide(for: .init(batteryFraction: 0.05, tapped: true)).animation, .surprise)
        XCTAssertEqual(engine.decide(for: .init(manualOverride: .running, tapped: true)).animation, .running)
        XCTAssertEqual(engine.decide(for: .init(isSleeping: true, surprise: true)).animation, .sleeping)
    }
}
