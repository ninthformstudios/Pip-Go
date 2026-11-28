import Foundation
import XCTest
@testable import PipGoCore

final class FieldJournalTests: XCTestCase {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func day(_ number: Int) -> Date {
        utc.date(from: DateComponents(year: 2026, month: 3, day: number))!
    }

    func testFilePersistsLocalEditsAndRejectsUnreadableData() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = FieldJournalFile(url: directory.appendingPathComponent("records.json"))
        XCTAssertNil(try file.load())
        var journal = FieldJournal()
        let workshop = Workshop(title: "Garden")
        journal.saveProject(workshop)
        var quest = FieldQuest(title: "  Water seedlings  ", objective: "North bed", projectID: workshop.id)
        journal.saveQuest(quest)
        XCTAssertEqual(journal.quests.first?.title, "Water seedlings")
        quest.title = "Check soil"
        journal.saveQuest(quest)
        journal.addNote("Field observation")
        try file.save(journal)
        XCTAssertEqual(try file.load(), journal)
        let damaged = Data("unreadable record".utf8)
        try damaged.write(to: file.url)
        XCTAssertThrowsError(try file.load())
        XCTAssertEqual(try Data(contentsOf: file.url), damaged)
    }

    func testWeeklyCompletionSkipsMissedDatesAndCannotDuplicateSuccessor() throws {
        var journal = FieldJournal()
        let workshop = Workshop(title: "Fieldwork")
        journal.saveProject(workshop)
        let quest = FieldQuest(title: "Inventory", objective: "Count supplies", projectID: workshop.id,
                               due: day(1), cadence: .weekly)
        journal.saveQuest(quest)
        journal.complete(quest.id, now: day(17), calendar: utc)
        journal.complete(quest.id, now: day(17), calendar: utc)
        XCTAssertEqual(journal.quests.count, 2)
        XCTAssertEqual(journal.completions.count, 1)
        let next = try XCTUnwrap(journal.quests.first { $0.completed == nil })
        XCTAssertNotEqual(next.id, quest.id)
        XCTAssertEqual(next.projectID, workshop.id)
        XCTAssertEqual(next.objective, quest.objective)
        XCTAssertEqual(next.due, day(22))
        XCTAssertEqual(next.cadence, .weekly)
        XCTAssertEqual(journal.milestones(workshop.id).done, 1)
        XCTAssertEqual(journal.milestones(workshop.id).total, 2)
    }

    func testDailyRepeatWithoutDueDateAnchorsToCompletionDay() throws {
        var journal = FieldJournal()
        let quest = FieldQuest(title: "Read", cadence: .daily)
        journal.saveQuest(quest)
        journal.complete(quest.id, now: day(14).addingTimeInterval(3600), calendar: utc)
        let next = try XCTUnwrap(journal.quests.first { $0.completed == nil })
        XCTAssertEqual(next.due, day(15))
    }

    func testCompletingReturnsTheNextOccurrenceSoTrackingCanFollow() throws {
        var journal = FieldJournal()
        let weekly = FieldQuest(title: "Laundry", due: day(14), cadence: .weekly)
        journal.saveQuest(weekly)
        let next = try XCTUnwrap(journal.complete(weekly.id, now: day(14), calendar: utc))
        let occurrence = try XCTUnwrap(journal.quests.first { $0.id == next })
        XCTAssertNil(occurrence.completed)
        XCTAssertEqual(occurrence.due, day(21))
        XCTAssertEqual(occurrence.art, journal.quests.first { $0.id == weekly.id }?.art, "same art on every occurrence")
        let once = FieldQuest(title: "Post letter")
        journal.saveQuest(once)
        XCTAssertNil(journal.complete(once.id), "a one-off has no next occurrence")
        XCTAssertNil(journal.complete(weekly.id), "completing twice does nothing")
    }

    func testProjectDeletionKeepsQuestsAndCompletedHistory() {
        var journal = FieldJournal()
        let project = Workshop(title: "Pines")
        journal.saveProject(project)
        let quest = FieldQuest(title: "Find route", projectID: project.id)
        journal.saveQuest(quest)
        journal.complete(quest.id)
        journal.removeProject(project.id)
        XCTAssertTrue(journal.projects.isEmpty)
        XCTAssertEqual(journal.quests.count, 1)
        XCTAssertNil(journal.quests.first?.projectID)
        journal.removeQuest(quest.id)
        XCTAssertEqual(journal.completions.map(\.text), ["Find route"])
        XCTAssertTrue(journal.perks[0].earned)
    }

    func testSPECIALAndPerksReflectJournalActivityAcrossDayBoundaries() {
        var journal = FieldJournal()
        XCTAssertEqual(journal.metrics().map(\.name),
                       ["Strength", "Perception", "Endurance", "Charisma", "Intelligence", "Agility", "Luck"])
        XCTAssertTrue(journal.metrics().allSatisfy { $0.value == 0 })
        journal.saveProject(Workshop(title: "Fieldwork"))
        for number in [1, 3, 9, 9] {
            let q = FieldQuest(title: "Survey")
            journal.saveQuest(q, now: day(number))
            journal.complete(q.id, now: day(number), calendar: utc)
        }
        journal.saveQuest(FieldQuest(title: "Due today", due: day(9)))
        journal.saveQuest(FieldQuest(title: "Due tomorrow", due: day(10)))
        for text in ["one", "two", "three"] { journal.addNote(text) }
        XCTAssertEqual(journal.metrics(now: day(9), calendar: utc).map(\.value), [4, 1, 3, 1, 3, 3, 2])
        XCTAssertEqual(journal.perks.filter(\.earned).map(\.name), ["First Steps", "Field Scribe"])
    }

    func testBlankInputAndUnchangedEditsCreateNoHistory() {
        var journal = FieldJournal()
        journal.addNote("  ")
        journal.saveQuest(FieldQuest(title: "\n"))
        journal.saveProject(Workshop(title: " "))
        XCTAssertEqual(journal, FieldJournal())
        let quest = FieldQuest(title: "Dry run", projectID: UUID())
        journal.saveQuest(quest)
        journal.saveQuest(quest)
        XCTAssertEqual(journal.entries.count, 1)
        XCTAssertNil(journal.quests.first?.projectID)
    }
}
