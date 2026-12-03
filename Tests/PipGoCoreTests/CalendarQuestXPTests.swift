import Foundation
import XCTest
@testable import PipGoCore

final class CalendarQuestTests: XCTestCase {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        utc.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func workout(_ day: Int, hour: Int = 18, id: String = "evt-workout", title: String = "Workout") -> CalendarQuestEvent {
        CalendarQuestEvent(id: id, title: title, start: at(day, hour), isAllDay: false)
    }

    func testTodaysEventsBecomeTodaysQuestsDueAtTheirStart() throws {
        var j = FieldJournal()
        XCTAssertTrue(j.syncCalendar([workout(29), .init(id: "evt-dentist", title: "  Dentist ", start: at(29, 9), isAllDay: false)],
                                     day: at(29, 7), calendar: utc))
        XCTAssertEqual(j.quests.map(\.title), ["Dentist", "Workout"], "added in start order, titles cleaned")
        let quest = try XCTUnwrap(j.quests.first { $0.title == "Workout" })
        XCTAssertEqual(quest.due, at(29, 18))
        XCTAssertEqual(quest.cadence, .once)
        XCTAssertTrue(quest.fromCalendar)
        XCTAssertEqual(quest.source, "calendar:2026-11-29:evt-workout")
        XCTAssertNotNil(quest.art, "gets an automatic clip like any quest")
        XCTAssertTrue(j.entries.isEmpty, "imports are not logged")
        XCTAssertEqual(j.metrics(now: at(29, 8), calendar: utc).first { $0.name == "Perception" }?.value, 2, "counted as due today")
    }

    func testSyncIsIdempotentAndFollowsCalendarChanges() throws {
        var j = FieldJournal()
        j.syncCalendar([workout(29)], day: at(29, 7), calendar: utc)
        let id = try XCTUnwrap(j.quests.first?.id)
        XCTAssertFalse(j.syncCalendar([workout(29)], day: at(29, 8), calendar: utc), "same events, nothing changes")
        XCTAssertEqual(j.quests.count, 1, "no duplicates")
        j.syncCalendar([workout(29, hour: 19, title: "Leg day")], day: at(29, 9), calendar: utc)
        XCTAssertEqual(j.quests.count, 1)
        XCTAssertEqual(j.quests.first?.id, id, "same quest, so tracking follows it")
        XCTAssertEqual(j.quests.first?.title, "Leg day")
        XCTAssertEqual(j.quests.first?.due, at(29, 19))
    }

    func testDeletedEventsAndEarlierDaysAreRemovedButCompletionsCount() throws {
        var j = FieldJournal()
        j.saveQuest(FieldQuest(title: "Own quest"))
        j.syncCalendar([workout(28), .init(id: "evt-call", title: "Call home", start: at(28, 12), isAllDay: false)], day: at(28, 7), calendar: utc)
        let done = try XCTUnwrap(j.quests.first { $0.title == "Workout" })
        j.complete(done.id, now: at(28, 19), calendar: utc)
        XCTAssertEqual(j.quests.count, 3, "a completed calendar quest does not create a next occurrence")
        j.syncCalendar([workout(28)], day: at(28, 20), calendar: utc)
        XCTAssertNil(j.quests.first { $0.title == "Call home" }, "deleted event, open quest removed")
        XCTAssertNotNil(j.quests.first { $0.title == "Workout" && $0.completed != nil }, "completed today stays")
        // The next day: a repeating calendar workout gives a fresh quest; yesterday's are tidied away.
        j.syncCalendar([workout(29)], day: at(29, 6), calendar: utc)
        XCTAssertEqual(j.quests.filter(\.fromCalendar).count, 1)
        XCTAssertEqual(j.quests.first { $0.fromCalendar }?.source, "calendar:2026-11-29:evt-workout")
        XCTAssertNil(j.quests.first { $0.fromCalendar }?.completed)
        XCTAssertNotNil(j.quests.first { $0.title == "Own quest" }, "the wearer's own quests are never touched")
        XCTAssertEqual(j.completions.count, 1, "yesterday's completion is still in the log")
    }

    func testRemovedCalendarQuestStaysRemovedForTheDay() throws {
        var j = FieldJournal()
        j.syncCalendar([workout(29)], day: at(29, 7), calendar: utc)
        j.removeQuest(try XCTUnwrap(j.quests.first).id)
        XCTAssertFalse(j.syncCalendar([workout(29)], day: at(29, 8), calendar: utc))
        XCTAssertTrue(j.quests.isEmpty)
        j.syncCalendar([workout(30)], day: at(30, 7), calendar: utc)
        XCTAssertEqual(j.quests.count, 1, "the next day's occurrence appears")
        XCTAssertNil(j.hiddenCalendarQuests, "yesterday's removals are forgotten")
    }

    func testAllDayEventsAreDueAtStartOfDayAndEditsKeepTheSource() throws {
        var j = FieldJournal()
        j.syncCalendar([.init(id: "evt-hike", title: "Hike", start: at(29, 0), isAllDay: true)], day: at(29, 10), calendar: utc)
        var quest = try XCTUnwrap(j.quests.first)
        XCTAssertEqual(quest.due, at(29, 0))
        quest.objective = "Bring water"
        quest.source = nil
        j.saveQuest(quest)
        XCTAssertTrue(j.quests[0].fromCalendar, "editing the objective keeps it a calendar quest")
        XCTAssertEqual(j.quests[0].objective, "Bring water")
    }

    func testCalendarImportsDoNotCelebrateButCompletingThemDoes() throws {
        let before = FieldJournal()
        var j = before
        j.syncCalendar([workout(29), .init(id: "b", title: "Standup", start: at(29, 9), isAllDay: false)], day: at(29, 7), calendar: utc)
        XCTAssertEqual(PipGoJournalEvent.detect(from: before, to: j, now: at(29, 8)), [], "no questAdded for imports")
        let open = j
        j.complete(try XCTUnwrap(j.quests.first { $0.title == "Workout" }).id, now: at(29, 18, 30), calendar: utc)
        XCTAssertEqual(PipGoJournalEvent.detect(from: open, to: j, now: at(29, 18, 31)).first?.animation, .questCompleted)
    }

    func testJournalsSavedBeforeCalendarQuestsStillDecode() throws {
        let old = #"{"quests":[{"id":"8C9E4B0A-9D8B-4C1A-9B7E-2A1F3C5D6E7F","title":"Patrol","cadence":"once","art":"quest.neutral"}],"projects":[],"entries":[]}"#
        let j = try JSONDecoder().decode(FieldJournal.self, from: Data(old.utf8))
        XCTAssertEqual(j.quests.first?.title, "Patrol")
        XCTAssertNil(j.quests.first?.source)
        XCTAssertNil(j.hiddenCalendarQuests)
    }
}

final class PipGoXPTests: XCTestCase {
    func testLevelCurve() {
        XCTAssertEqual([1, 2, 3, 4, 5].map(PipGoLevel.xpToReach), [0, 200, 550, 1050, 1700])
        XCTAssertEqual(PipGoLevel(totalXP: 0).level, 1)
        XCTAssertEqual(PipGoLevel(totalXP: 199).level, 1)
        XCTAssertEqual(PipGoLevel(totalXP: 200).level, 2)
        let l = PipGoLevel(totalXP: 375)
        XCTAssertEqual(l.level, 2)
        XCTAssertEqual(l.intoLevel, 175)
        XCTAssertEqual(l.span, 350)
        XCTAssertEqual(l.toNext, 175)
        XCTAssertEqual(l.fraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(PipGoLevel(totalXP: -50).level, 1)
        XCTAssertEqual(PipGoLevel(totalXP: Int(Int32.max)).level, PipGoLevel.maxLevel, "capped, and terminates on huge XP")
    }

    func testXPComesFromQuestsNotesPerksAndAchievements() {
        var j = FieldJournal()
        j.saveQuest(FieldQuest(title: "Patrol"))
        j.complete(j.quests[0].id)
        j.addNote("Rad storm to the east")
        var xp = PipGoXP()
        xp.update(journal: j)
        XCTAssertEqual(xp.quests, 1)
        XCTAssertEqual(xp.notes, 1)
        XCTAssertEqual(xp.perks, 1, "First Steps")
        XCTAssertEqual(xp.total, 100 + 20 + 200)
        XCTAssertEqual(xp.level.level, 2, "first quest plus its perk is a level up")
        let total = xp.total
        j.removeQuest(j.quests[0].id)
        xp.update(journal: j)
        XCTAssertEqual(xp.total, total, "removing a finished quest never takes XP away")

        var tracker = PipGoAchievementTracker()
        let cal = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let workouts = (0..<10).map { i in
            PipGoFitnessHistory.Workout(end: now.addingTimeInterval(Double(-i - 1) * 86_400), duration: 1800)
        }
        _ = tracker.evaluate(PipGoFitnessHistory(workouts: workouts), at: now, calendar: cal)
        xp.update(achievements: tracker)
        XCTAssertEqual(xp.achievements, 1, "Field Veteran 10")
        XCTAssertEqual(xp.total, total + 250)
        XCTAssertEqual(xp.lines.map(\.count), [1, 1, 1, 1, 0], "quests, notes, perks, achievements, daily steps")
    }
}

final class PipGoStepXPTests: XCTestCase {
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        utc.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testOneXPPer100StepsAt8PM() {
        XCTAssertEqual(PipGoStepXP.xp(forSteps: 8_734), 87)
        XCTAssertEqual(PipGoStepXP.xp(forSteps: 99), 0)
        XCTAssertEqual(PipGoStepXP.cutoff(for: at(3, 9), calendar: utc), at(3, 20))
        var xp = PipGoXP()
        xp.update(stepAwards: ["2026-12-01": 10_050, "2026-12-02": 4_399])
        XCTAssertEqual(xp.stepXP, 100 + 43)
        XCTAssertEqual(xp.steps, 14_449)
        XCTAssertEqual(xp.total, 143)
        XCTAssertEqual(xp.lines.last?.xp, 143)
    }

    func testDueAfter8PMOnceAndCatchesUpMissedDays() {
        let since = at(1, 9)
        XCTAssertEqual(PipGoStepXP.dueDays(now: at(1, 19, 59), since: since, awarded: [], calendar: utc), [], "not before 8 PM")
        XCTAssertEqual(PipGoStepXP.dueDays(now: at(1, 20), since: since, awarded: [], calendar: utc), [at(1, 0)])
        XCTAssertEqual(PipGoStepXP.dueDays(now: at(1, 23), since: since, awarded: ["2026-12-01"], calendar: utc), [], "once a day")
        // Away for two days: both missed evenings are awarded at the next opening, but not today's before 8 PM.
        XCTAssertEqual(PipGoStepXP.dueDays(now: at(3, 10), since: since, awarded: [], calendar: utc), [at(1, 0), at(2, 0)])
        // Nothing before the first day counted, and nothing older than the watch's 7 days of steps.
        XCTAssertEqual(PipGoStepXP.dueDays(now: at(3, 21), since: at(3, 8), awarded: [], calendar: utc), [at(3, 0)])
        XCTAssertEqual(PipGoStepXP.dueDays(now: at(20, 21), since: since, awarded: [], calendar: utc).count, 7)
    }
}
