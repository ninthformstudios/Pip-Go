import XCTest
@testable import PipGoCore

final class PipGoAchievementTests: XCTestCase {
    private var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    private func day(_ offset: Int, hour: Int = 12) -> Date {
        cal.date(byAdding: .day, value: offset, to: cal.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: hour))!)!
    }
    private func rings(move: Double, ex: Double = 0, stand: Double = 0) -> PipGoRingSnapshot {
        .init(move: move, moveGoal: 500, exercise: ex, exerciseGoal: 30, stand: stand, standGoal: 12)
    }
    private func days(_ n: Int, ending offset: Int = 0, _ make: (Int) -> PipGoRingSnapshot) -> [PipGoFitnessHistory.Day] {
        (0..<n).map { i in .init(date: day(offset - (n - 1 - i)), rings: make(i)) }
    }

    func testFirstEvaluationIsSilentBaseline() {
        var t = PipGoAchievementTracker()
        let h = PipGoFitnessHistory(days: days(10) { _ in rings(move: 600, ex: 40, stand: 12) },
                                    workouts: (0..<12).map { .init(end: day(-$0 - 1), duration: 1800) })
        XCTAssertEqual(t.evaluate(h, at: day(0), calendar: cal), [], "existing achievements recorded silently")
        XCTAssertNotNil(t.record(.steadyMover7))
        XCTAssertNotNil(t.record(.fieldVeteran10))
        XCTAssertNotNil(t.record(.perfectWeek))
    }

    func testMilestoneFiresOnceWhenCrossed() {
        var t = PipGoAchievementTracker()
        _ = t.evaluate(PipGoFitnessHistory(days: days(6) { _ in rings(move: 600) }), at: day(0), calendar: cal)
        XCTAssertEqual(t.evaluate(PipGoFitnessHistory(days: days(7, ending: 1) { _ in rings(move: 600) }), at: day(1), calendar: cal), [.steadyMover7])
        XCTAssertEqual(t.evaluate(PipGoFitnessHistory(days: days(8, ending: 2) { _ in rings(move: 600) }), at: day(2), calendar: cal), [])
    }

    func testOverchargedAndPersonalBestRepeatOncePerDay() {
        var t = PipGoAchievementTracker()
        _ = t.evaluate(PipGoFitnessHistory(days: days(3, ending: -1) { _ in rings(move: 600) }), at: day(-1, hour: 23), calendar: cal)
        var h = PipGoFitnessHistory(days: days(3, ending: -1) { _ in rings(move: 600) } + [.init(date: day(0), rings: rings(move: 1100))])
        XCTAssertEqual(Set(t.evaluate(h, at: day(0), calendar: cal)), [.overcharged, .personalBest])
        h.days[h.days.count - 1].rings.move = 1200
        XCTAssertEqual(t.evaluate(h, at: day(0, hour: 18), calendar: cal), [], "once per day")
        XCTAssertEqual(t.record(.overcharged)?.count, 1)
    }

    func testPerfectWeekNeedsAllRingsAndStreakEndsTodayOrYesterday() {
        let closed = rings(move: 600, ex: 40, stand: 12)
        XCTAssertTrue(PipGoAchievementTracker.qualifying(PipGoFitnessHistory(days: days(7) { _ in closed }), at: day(0), calendar: cal).contains(.perfectWeek))
        XCTAssertFalse(PipGoAchievementTracker.qualifying(PipGoFitnessHistory(days: days(7) { $0 == 3 ? rings(move: 600, ex: 40, stand: 2) : closed }), at: day(0), calendar: cal).contains(.perfectWeek))
        XCTAssertTrue(PipGoAchievementTracker.qualifying(PipGoFitnessHistory(days: days(7, ending: -1) { _ in closed } + [.init(date: day(0), rings: rings(move: 10))]), at: day(0, hour: 9), calendar: cal).contains(.perfectWeek),
                      "an unfinished today does not break the week")
    }

    func testWorkoutMilestonesAndMarathon() {
        let w = (0..<50).map { PipGoFitnessHistory.Workout(end: day(-$0 - 1), duration: 1800) } + [.init(end: day(0, hour: 8), duration: 7200)]
        let q = PipGoAchievementTracker.qualifying(PipGoFitnessHistory(workouts: w), at: day(0), calendar: cal)
        XCTAssertTrue(q.isSuperset(of: [.fieldVeteran10, .fieldVeteran50, .marathonSession]))
        XCTAssertFalse(q.contains(.fieldVeteran100))
    }

    func testCalmMindFromMeditationStreak() {
        let sessions = (0..<7).map { PipGoMindfulness.Session(start: day(-$0, hour: 7), end: day(-$0, hour: 7).addingTimeInterval(300)) }
        let q = PipGoAchievementTracker.qualifying(PipGoFitnessHistory(mindfulness: .init(sessions: sessions)), at: day(0), calendar: cal)
        XCTAssertTrue(q.contains(.calmMind7))
        XCTAssertFalse(q.contains(.calmMind30))
    }

    func testTrackerPersists() throws {
        var t = PipGoAchievementTracker()
        _ = t.evaluate(PipGoFitnessHistory(days: days(7) { _ in rings(move: 600) }), at: day(0), calendar: cal)
        XCTAssertEqual(try JSONDecoder().decode(PipGoAchievementTracker.self, from: JSONEncoder().encode(t)), t)
    }

    func testAchievementsQueueWithOwnSlotAndTitle() {
        var q = PipGoCelebrationQueue(duration: 8)
        q.enqueue([.moveRingClosed], at: day(0))
        q.enqueue(achievements: [.perfectWeek], at: day(0))
        XCTAssertEqual(q.current(at: day(0).addingTimeInterval(1)), .moveRingClosed)
        let item = q.currentItem(at: day(0).addingTimeInterval(9))
        XCTAssertEqual(item?.animation, .achievementEarned)
        XCTAssertEqual(item?.slot, "achievement.perfectWeek")
        XCTAssertEqual(item?.title, "Perfect Week")
        XCTAssertEqual(PipGoAnimationEngine().decide(for: .init(appInUse: true)).animation, .appInUse)
        XCTAssertEqual(PipGoAnimationEngine().decide(for: .init(calendarCategory: .work, appInUse: true)).animation, .clipboard, "calendar outranks app-in-use")
    }
}
