import XCTest
@testable import PipGoCore

final class PipGoTabTests: XCTestCase {
    func testCrownIndexClampsAtBothEnds() {
        XCTAssertEqual(PipGoTab.clamped(index: -100), .stat)
        XCTAssertEqual(PipGoTab.clamped(index: 100), .radio)
    }

    func testMovingBetweenTabsIsStable() {
        XCTAssertEqual(PipGoTab.stat.moving(by: 1), .inv)
        XCTAssertEqual(PipGoTab.map.moving(by: -2), .inv)
        XCTAssertEqual(PipGoTab.radio.moving(by: 1), .radio)
    }

    func testRestoresOnlySectionsBelongingToEachTab() {
        XCTAssertEqual(PipGoTab.allCases.flatMap(\.sections).count, 16)
        XCTAssertEqual(PipGoTab.radio.sections, ["NOW PLAYING"])
        XCTAssertEqual(PipGoTab.inv.sections, ["TOOLS", "AID", "COMMS", "NAV", "MEDIA"])
        XCTAssertEqual(PipGoTab.data.sections, ["QUESTS", "WORKSHOPS", "STATS", "LOGS"])
        XCTAssertEqual(PipGoTab.inv.restoredSection("APPS"), "TOOLS", "the old single INV list opens on TOOLS")
        for tab in PipGoTab.allCases {
            XCTAssertEqual(tab.restoredSection("obsolete"), tab.sections.first)
            for section in tab.sections { XCTAssertEqual(tab.restoredSection(section), section) }
        }
    }

    func testCanonicalTitles() {
        XCTAssertEqual(PipGoTab.allCases.map(\.title), ["STAT", "INV", "DATA", "MAP", "RADIO"])
    }
}
