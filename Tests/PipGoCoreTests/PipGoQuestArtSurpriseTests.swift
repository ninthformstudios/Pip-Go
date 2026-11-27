import XCTest
@testable import PipGoCore

final class PipGoQuestArtSurpriseTests: XCTestCase {
    func testQuestCategoriesAndNeutral() {
        XCTAssertEqual(PipGoQuestArt.automaticSlot(title: "Morning run", objective: nil), "quest.category.fitness")
        XCTAssertEqual(PipGoQuestArt.automaticSlot(title: "Read the field manual", objective: nil), "quest.category.study")
        XCTAssertEqual(PipGoQuestArt.automaticSlot(title: "Thing", objective: "pay the water bill"), "quest.category.errands")
        XCTAssertEqual(PipGoQuestArt.automaticSlot(title: "Patrol the perimeter", objective: nil), "quest.neutral")
    }

    func testStableIndex() {
        let id = UUID(uuidString: "6B0C4D1E-2F3A-4B5C-8D9E-0F1A2B3C4D5E")!
        let a = PipGoQuestArt.index(for: id, count: 4)
        XCTAssertEqual(a, PipGoQuestArt.index(for: id, count: 4), "same on every call/launch")
        XCTAssertTrue((0..<4).contains(a))
        XCTAssertEqual(PipGoQuestArt.index(for: id, count: 1), 0)
    }

    func testAssignmentSurvivesTitleEdit() {
        var j = FieldJournal()
        j.saveQuest(FieldQuest(title: "Morning run"))
        let q = j.quests[0]
        XCTAssertEqual(q.art, "quest.category.fitness")
        var edited = q; edited.title = "Read a book"
        j.saveQuest(edited)
        XCTAssertEqual(j.quests[0].art, "quest.category.fitness", "renaming keeps the clip")
        var explicit = j.quests[0]; explicit.art = PipGoQuestArt.explicitSlot(file: "SmartVaultboy.gif")
        j.saveQuest(explicit)
        XCTAssertEqual(j.quests[0].art, "clip:SmartVaultboy.gif")
    }

    func testOlderQuestsGetFallback() throws {
        let legacy = #"{"quests":[{"id":"6B0C4D1E-2F3A-4B5C-8D9E-0F1A2B3C4D5E","title":"Fix the radio","cadence":"once"}],"projects":[],"entries":[]}"#
        var j = try JSONDecoder().decode(FieldJournal.self, from: Data(legacy.utf8))
        XCTAssertNil(j.quests[0].art)
        XCTAssertTrue(j.assignMissingArt())
        XCTAssertEqual(j.quests[0].art, "quest.category.home")
        XCTAssertFalse(j.assignMissingArt(), "only once")
    }

    func testSurpriseEligibility() {
        XCTAssertTrue(PipGoSurprise.isEligible(statusWasShowing: true, firstActivationSinceLaunch: false, inactiveFor: 30, reduceMotion: false))
        XCTAssertFalse(PipGoSurprise.isEligible(statusWasShowing: true, firstActivationSinceLaunch: true, inactiveFor: 30, reduceMotion: false), "cold launch")
        XCTAssertFalse(PipGoSurprise.isEligible(statusWasShowing: false, firstActivationSinceLaunch: false, inactiveFor: 30, reduceMotion: false), "other tab")
        XCTAssertFalse(PipGoSurprise.isEligible(statusWasShowing: true, firstActivationSinceLaunch: false, inactiveFor: 0.5, reduceMotion: false), "flicker")
        XCTAssertFalse(PipGoSurprise.isEligible(statusWasShowing: true, firstActivationSinceLaunch: false, inactiveFor: nil, reduceMotion: false), "redraw")
        XCTAssertFalse(PipGoSurprise.isEligible(statusWasShowing: true, firstActivationSinceLaunch: false, inactiveFor: 30, reduceMotion: true))
    }

    func testSurpriseOddsGapAndShuffleBag() {
        var s = PipGoSurprise()
        let t0 = Date(timeIntervalSince1970: 0)
        var seq = [0.9]  // above 0.25: no clip
        XCTAssertNil(s.roll(pool: ["a", "b", "c"], now: t0) { seq.removeFirst() })
        var values: [Double] = Array(repeating: 0.1, count: 50)
        let r: () -> Double = { values.removeFirst() }
        var played: [String] = []
        for k in 0..<3 { if let c = s.roll(pool: ["a", "b", "c"], now: t0.addingTimeInterval(Double(k) * 61), random: r) { played.append(c) } }
        XCTAssertEqual(Set(played), ["a", "b", "c"], "no repeats until the pool is exhausted")
        XCTAssertNil(s.roll(pool: ["a", "b", "c"], now: t0.addingTimeInterval(2 * 61 + 30), random: r), "60 s minimum gap")
        XCTAssertNotNil(s.roll(pool: ["a", "b", "c"], now: t0.addingTimeInterval(4 * 61), random: r), "new bag after exhaustion")
    }

    func testProductionOddsAreQuarter() {
        XCTAssertEqual(PipGoSurprise.odds, 0.25)
        XCTAssertEqual(PipGoSurprise.minimumGap, 60)
    }
}
