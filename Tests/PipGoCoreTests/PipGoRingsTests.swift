import XCTest
@testable import PipGoCore

final class PipGoRingsTests: XCTestCase {
    private var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    private func at(_ h: Int, _ m: Int = 0, day: Int = 25) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: h, minute: m))!
    }
    private func rings(_ move: Double, _ ex: Double, _ stand: Double) -> PipGoRingSnapshot {
        .init(move: move, moveGoal: 500, exercise: ex, exerciseGoal: 30, stand: stand, standGoal: 12)
    }

    func testEachRingCelebratesOncePerDay() {
        var tracker = PipGoRingTracker()
        XCTAssertEqual(tracker.update(with: rings(100, 10, 3), at: at(9), calendar: cal), [])
        XCTAssertEqual(tracker.update(with: rings(520, 10, 3), at: at(12), calendar: cal), [.moveRingClosed])
        XCTAssertEqual(tracker.update(with: rings(600, 12, 3), at: at(13), calendar: cal), [], "no repeat")
        XCTAssertEqual(tracker.update(with: rings(600, 31, 12), at: at(18), calendar: cal), [.exerciseRingClosed, .standRingClosed, .allRingsClosed])
        XCTAssertEqual(tracker.update(with: rings(700, 40, 13), at: at(20), calendar: cal), [])
        XCTAssertEqual(tracker.update(with: rings(510, 0, 0), at: at(9, day: 26), calendar: cal), [.moveRingClosed], "new day resets")
    }

    func testRingsClosedWhileAwayCelebrateOnNextLook() {
        var tracker = PipGoRingTracker()
        XCTAssertEqual(tracker.update(with: rings(900, 45, 12), at: at(21), calendar: cal),
                       [.moveRingClosed, .exerciseRingClosed, .standRingClosed, .allRingsClosed])
    }

    func testZeroGoalNeverCloses() {
        let snapshot = PipGoRingSnapshot(move: 10, moveGoal: 0, exercise: 0, exerciseGoal: 0, stand: 0, standGoal: 0)
        XCTAssertFalse(snapshot.isClosed(.move))
        var tracker = PipGoRingTracker()
        XCTAssertEqual(tracker.update(with: snapshot, at: at(10), calendar: cal), [])
    }

    func testTrackerPersists() throws {
        var tracker = PipGoRingTracker()
        _ = tracker.update(with: rings(600, 0, 0), at: at(10), calendar: cal)
        let copy = try JSONDecoder().decode(PipGoRingTracker.self, from: JSONEncoder().encode(tracker))
        XCTAssertEqual(copy, tracker)
        var restored = copy
        XCTAssertEqual(restored.update(with: rings(600, 0, 0), at: at(11), calendar: cal), [], "relaunch does not repeat")
    }

    func testStandReminder() {
        let open = rings(0, 0, 5)
        XCTAssertTrue(PipGoRingTracker.standReminderDue(stoodThisHour: false, snapshot: open, at: at(14, 52), calendar: cal))
        XCTAssertFalse(PipGoRingTracker.standReminderDue(stoodThisHour: true, snapshot: open, at: at(14, 52), calendar: cal), "already stood this hour")
        XCTAssertFalse(PipGoRingTracker.standReminderDue(stoodThisHour: nil, snapshot: open, at: at(14, 52), calendar: cal), "unknown never nags")
        XCTAssertFalse(PipGoRingTracker.standReminderDue(stoodThisHour: false, snapshot: open, at: at(14, 30), calendar: cal), "too early in hour")
        XCTAssertFalse(PipGoRingTracker.standReminderDue(stoodThisHour: false, snapshot: open, at: at(23, 55), calendar: cal), "quiet hours")
        XCTAssertFalse(PipGoRingTracker.standReminderDue(stoodThisHour: false, snapshot: rings(0, 0, 12), at: at(14, 55), calendar: cal), "ring closed")
    }

    func testCelebrationQueuePlaysInSequence() {
        var queue = PipGoCelebrationQueue(duration: 8)
        let t = at(12)
        queue.enqueue([.moveRingClosed, .allRingsClosed], at: t)
        XCTAssertEqual(queue.current(at: t.addingTimeInterval(1)), .moveRingClosed)
        XCTAssertEqual(queue.current(at: t.addingTimeInterval(9)), .allRingsClosed)
        XCTAssertNil(queue.current(at: t.addingTimeInterval(17)))
        queue.enqueue([.standRingClosed], at: t.addingTimeInterval(2))
        XCTAssertEqual(queue.current(at: t.addingTimeInterval(17)), .standRingClosed, "queued after the last item")
        queue.prune(at: t.addingTimeInterval(100))
        XCTAssertTrue(queue.items.isEmpty)
    }

    func testCelebrationOutranksWorkoutButNotLowBattery() {
        let engine = PipGoAnimationEngine()
        XCTAssertEqual(engine.decide(for: .init(workout: .running, celebration: .moveRingClosed)).animation, .moveRingClosed)
        XCTAssertEqual(engine.decide(for: .init(batteryFraction: 0.05, celebration: .allRingsClosed)).animation, .lowBatteryWarning)
        XCTAssertEqual(engine.decide(for: .init(calendarCategory: .work, isMeditating: true)).animation, .meditating)
        XCTAssertEqual(engine.decide(for: .init(standReminderDue: true)).animation, .standReminder)
        XCTAssertEqual(engine.decide(for: .init(meditatedRecently: true)).animation, .meditationComplete)
        XCTAssertEqual(engine.decide(for: .init(workout: .walking, isMeditating: true)).animation, .walking, "workout beats meditation")
    }

    func testMindfulnessDailyCheckAndStreak() {
        let m = PipGoMindfulness(sessions: [
            .init(start: at(7, 0, day: 23), end: at(7, 10, day: 23)),
            .init(start: at(7, 0, day: 24), end: at(7, 5, day: 24)),
            .init(start: at(8, 0), end: at(8, 3)),
            .init(start: at(20, 0), end: at(20, 2)),
        ])
        XCTAssertTrue(m.doneToday(at: at(9), calendar: cal))
        XCTAssertEqual(m.minutesToday(at: at(21), calendar: cal), 5, accuracy: 0.01)
        XCTAssertEqual(m.streak(at: at(9), calendar: cal), 3)
        XCTAssertTrue(m.recentlyCompleted(at: at(8, 9)))
        XCTAssertFalse(m.recentlyCompleted(at: at(8, 14)))
        let none = PipGoMindfulness(sessions: [.init(start: at(7, day: 24), end: at(7, 5, day: 24))])
        XCTAssertFalse(none.doneToday(at: at(9), calendar: cal))
        XCTAssertEqual(none.streak(at: at(9), calendar: cal), 1, "yesterday still counts until today ends")
    }

    func testMeditationTimerAndBreath() {
        let timer = PipGoMeditationTimer(start: at(7), length: 180)
        XCTAssertEqual(timer.remaining(at: at(7, 1)), 120)
        XCTAssertTrue(timer.isFinished(at: at(7, 3)))
        for s in stride(from: 0.0, to: 20, by: 0.5) {
            let b = PipGoMeditationTimer.breath(at: Date(timeIntervalSinceReferenceDate: s))
            XCTAssert((0...1).contains(b))
        }
        XCTAssertEqual(PipGoMeditationTimer.breath(at: Date(timeIntervalSinceReferenceDate: 4)), 1, accuracy: 0.001)
    }

    func testNewAnimationsHaveArtworkAndCustomSlots() {
        for id in [PipGoAnimationID.moveRingClosed, .exerciseRingClosed, .standRingClosed, .allRingsClosed, .meditating, .meditationComplete, .standReminder] {
            let art = PipGoArtwork.artwork(for: id)
            XCTAssertNotNil(art.customPrefix, "\(id) has an owner frame slot")
            XCTAssertNotEqual(art.effect, .none)
        }
        XCTAssertEqual(PipGoArtwork.artwork(for: .allRingsClosed).effect, .confetti)
        XCTAssertEqual(PipGoArtwork.artwork(for: .meditating).effect, .breathe)
    }
}
