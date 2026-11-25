import XCTest
@testable import PipGoCore

final class FieldUtilityTests: XCTestCase {
    private let posix = Locale(identifier: "en_US_POSIX")

    func testDecimalCalculatorAndLocale() throws {
        XCTAssertEqual(try FieldArithmetic.evaluate("0.1", .add, "0.2", locale: posix),
                       Decimal(string: "0.3", locale: posix)!)
        XCTAssertEqual(try FieldArithmetic.evaluate("2", .subtract, "5", locale: posix), -3)
        XCTAssertEqual(try FieldArithmetic.evaluate("-4", .multiply, "2.5", locale: posix), -10)
        XCTAssertEqual(try FieldArithmetic.evaluate("6,6", .divide, "3,3", locale: Locale(identifier: "fr_FR")), 2)
    }

    func testCalculatorRejectsInvalidAndOutOfRangeValues() {
        for bad in ["", "1.2.3", "--1", "12abc", "1 4", String(repeating: "9", count: 40)] {
            XCTAssertThrowsError(try FieldArithmetic.evaluate(bad, .add, "2", locale: posix))
        }
        XCTAssertThrowsError(try FieldArithmetic.evaluate("22", .divide, "0", locale: posix))
    }

    func testStopwatchContinuesAfterReopeningAndClampsBackwardClockChanges() {
        let now = Date(timeIntervalSince1970: 1000)
        XCTAssertEqual(FieldTime.stopwatch(started: 900, accumulated: 15, now: now), 115)
        XCTAssertEqual(FieldTime.stopwatch(started: 0, accumulated: 15, now: now), 15)
        XCTAssertEqual(FieldTime.stopwatch(started: 1020, accumulated: 15, now: now), 15)
        XCTAssertEqual(FieldTime.duration(3661.7), "1:01:01")
        XCTAssertEqual(FieldTime.duration(59.1), "0:59")
    }

    func testDeadlineSurvivesRelaunchAndReachesZeroOnlyAtDeadline() throws {
        let date = Date(timeIntervalSince1970: 1000)
        let original = FieldCountdown(seconds: 60, now: date)
        let restored = try JSONDecoder().decode(FieldCountdown.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(restored, original)
        XCTAssertEqual(restored.remaining(at: date.addingTimeInterval(0.02)), 60)
        XCTAssertEqual(restored.remaining(at: date.addingTimeInterval(59.99)), 1)
        XCTAssertEqual(restored.remaining(at: date.addingTimeInterval(60)), 0)
        XCTAssertEqual(restored.remaining(at: date.addingTimeInterval(1000)), 0)
    }

    func testWorldClockUsesSelectedZoneAcrossMidnight() {
        let date = Date(timeIntervalSince1970: 3600)
        let style = Date.FormatStyle().day().locale(posix)
        XCTAssertEqual(FieldTime.worldDate(date, zone: .gmt, style: style), "1")
        XCTAssertEqual(FieldTime.worldDate(date, zone: TimeZone(secondsFromGMT: -8 * 3600)!, style: style), "31")
    }
}
