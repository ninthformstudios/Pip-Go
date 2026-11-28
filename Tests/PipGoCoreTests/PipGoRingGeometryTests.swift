import XCTest
@testable import PipGoCore

final class PipGoRingGeometryTests: XCTestCase {
    private let c = CGPoint(x: 100, y: 100)
    private func assertTip(_ f: Double, _ x: CGFloat, _ y: CGFloat, heading deg: Double, file: StaticString = #filePath, line: UInt = #line) {
        let p = PipGoRingGeometry.tip(f, radius: 50, centre: c)
        XCTAssertEqual(p.x, x, accuracy: 0.001, "x at \(f)", file: file, line: line)
        XCTAssertEqual(p.y, y, accuracy: 0.001, "y at \(f)", file: file, line: line)
        let h = PipGoRingGeometry.heading(f) * 180 / .pi
        XCTAssertEqual(h.truncatingRemainder(dividingBy: 360), deg, accuracy: 0.001, "heading at \(f)", file: file, line: line)
    }

    func testTipAndHeadingAround_The_Clock() {
        assertTip(0, 100, 50, heading: 0)          // 12 o'clock, nose pointing right (clockwise)
        assertTip(0.25, 150, 100, heading: 90)     // 3 o'clock, pointing down
        assertTip(0.5, 100, 150, heading: 180)     // 6 o'clock, pointing left
        assertTip(0.75, 50, 100, heading: 270)     // 9 o'clock, pointing up
        assertTip(1.0, 100, 50, heading: 0)        // closed: back at 12, pointing right
    }

    func testEveryTenPercentStaysOnTheRingAndAdvancesClockwise() {
        var last = -Double.infinity
        for step in 0...10 {
            let f = Double(step) / 10
            let p = PipGoRingGeometry.tip(f, radius: 50, centre: c)
            XCTAssertEqual(hypot(p.x - c.x, p.y - c.y), 50, accuracy: 0.001)
            let a = PipGoRingGeometry.tipAngle(f)
            XCTAssertGreaterThan(a, last); last = a
            // Nose is tangent: perpendicular to the radius, turned clockwise.
            let r = CGVector(dx: p.x - c.x, dy: p.y - c.y), h = PipGoRingGeometry.heading(f)
            XCTAssertEqual(Double(r.dx) * cos(h) + Double(r.dy) * sin(h), 0, accuracy: 0.001)
            XCTAssertGreaterThan(Double(r.dx) * sin(h) - Double(r.dy) * cos(h), 0, "clockwise")
        }
    }

    func testOverGoalStaysClosedButReportsActualPercent() {
        XCTAssertEqual(PipGoRingGeometry.fraction(value: 900, goal: 600), 1)
        XCTAssertEqual(PipGoRingGeometry.percent(value: 900, goal: 600), 150)
        XCTAssertEqual(PipGoRingGeometry.accessibilityValue(value: 900, goal: 600), "150 percent")
        XCTAssertEqual(PipGoRingGeometry.fraction(value: 0, goal: 600), 0)
        XCTAssertEqual(PipGoRingGeometry.fraction(value: 150, goal: 600), 0.25)
    }

    func testUnavailableReadingOrGoal() {
        XCTAssertNil(PipGoRingGeometry.fraction(value: nil, goal: 600))
        XCTAssertNil(PipGoRingGeometry.fraction(value: 100, goal: 0))
        XCTAssertNil(PipGoRingGeometry.fraction(value: 100, goal: nil))
        XCTAssertEqual(PipGoRingGeometry.accessibilityValue(value: 100, goal: 0), "unavailable")
    }

    func testLayoutMatchesReferenceOrder() {
        XCTAssertEqual(PipGoRingGeometry.bands.count, 3)
        XCTAssertGreaterThan(PipGoRingGeometry.bands[0].radius, PipGoRingGeometry.bands[1].radius)
        XCTAssertGreaterThan(PipGoRingGeometry.bands[1].radius, PipGoRingGeometry.bands[2].radius)
        XCTAssertEqual(PipGoRingGeometry.colours, [0x26F506, 0x5ACC40, 0x2EA52B])
        XCTAssertEqual(PipGoRingGeometry.bands.map(\.radius), [50.75, 35.5, 20.4])
        // README formula: x = 72 + r·sin(2πp), y = 72 − r·cos(2πp).
        for p in [0.1, 0.25, 0.4, 0.5, 0.8] {
            let t = PipGoRingGeometry.tip(p, radius: 35.5, centre: CGPoint(x: 72, y: 72))
            XCTAssertEqual(Double(t.x), 72 + 35.5 * sin(2 * .pi * p), accuracy: 0.001)
            XCTAssertEqual(Double(t.y), 72 - 35.5 * cos(2 * .pi * p), accuracy: 0.001)
        }
        XCTAssertEqual(PipGoRingSnapshot(move: 20, moveGoal: 30, exercise: 0, exerciseGoal: 30, stand: 0, standGoal: 12, moveIsMinutes: true).moveUnit, "MIN")
    }
}
