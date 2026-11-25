import XCTest
@testable import PipGoCore

final class WatchAppDirectoryTests: XCTestCase {
    func testBulkAdditionIsAlphabeticalAndSurvivesRestoration() {
        var directory = WatchAppDirectory()
        XCTAssertTrue(directory.names.isEmpty)
        directory.add("Timers\r\n Alarms \nTIMERS\n\nMaps")
        XCTAssertEqual(directory.names, ["Alarms", "Maps", "Timers"])
        XCTAssertEqual(WatchAppDirectory(storedValue: directory.storedValue).names, directory.names)
    }

    func testEditingKeepsOtherEntriesAndRejectsConflicts() {
        var directory = WatchAppDirectory(storedValue: "Timer\nMap")
        XCTAssertFalse(directory.rename("Timer", to: "map"))
        XCTAssertFalse(directory.rename("Timer", to: "\n"))
        XCTAssertTrue(directory.rename("Timer", to: "Timers"))
        directory.remove("Map")
        XCTAssertEqual(directory.storedValue, "Timers")
    }
}
