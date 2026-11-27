import XCTest
@testable import PipGoCore

final class PipGoJournalEventTests: XCTestCase {
    func testQuestLifecycleRaisesEvents() {
        var j = FieldJournal()
        let before = j
        j.saveQuest(FieldQuest(title: "Patrol the perimeter"))
        let added = PipGoJournalEvent.detect(from: before, to: j)
        XCTAssertEqual(added.map(\.animation), [.questAdded])
        XCTAssertTrue(added[0].title.contains("Patrol"))

        let open = j
        let quest = j.quests[0]
        j.complete(quest.id)
        let done = PipGoJournalEvent.detect(from: open, to: j)
        XCTAssertTrue(done.contains { $0.animation == .questCompleted })
        XCTAssertTrue(done.contains { $0.slot == "stat.strength" }, "Strength counts completions")
        XCTAssertTrue(done.contains { $0.slot == "stat.endurance" })
        XCTAssertTrue(done.contains { $0.animation == .perkEarned && $0.title.contains("First Steps") })
        XCTAssertFalse(done.contains { $0.slot == "stat.perception" })
    }

    func testNoChangeNoEvents() {
        let j = FieldJournal()
        XCTAssertEqual(PipGoJournalEvent.detect(from: j, to: j), [])
        XCTAssertEqual(PipGoJournalEvent.specialSlots.count, 7)
    }

    func testQueueKeepsSlotAndTitle() {
        var q = PipGoCelebrationQueue(duration: 8)
        let t = Date(timeIntervalSince1970: 1_000)
        q.enqueue(.statIncreased, slot: "stat.luck", title: "Luck 2", at: t)
        XCTAssertEqual(q.currentItem(at: t.addingTimeInterval(1))?.slot, "stat.luck")
        XCTAssertEqual(PipGoAnimationEngine().decide(for: .init(celebration: .questCompleted)).animation, .questCompleted)
    }
}
