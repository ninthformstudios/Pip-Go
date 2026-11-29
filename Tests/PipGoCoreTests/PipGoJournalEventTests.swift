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
        XCTAssertEqual(done.count, 1, "one celebration per completion, not one per stat and perk")
        XCTAssertEqual(done.first?.animation, .questCompleted, "the action taken plays its own clip")
        XCTAssertEqual(done.first?.slot, PipGoAnimationID.questCompleted.rawValue)
        let caption = done.first?.title ?? ""
        XCTAssertTrue(caption.contains("Patrol"))
        XCTAssertTrue(caption.contains("Strength 1"), "stat rises go into the caption: \(caption)")
        XCTAssertTrue(caption.contains("First Steps"), "perks go into the caption: \(caption)")
        XCTAssertFalse(caption.contains("Perception"))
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
