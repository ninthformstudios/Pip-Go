import XCTest
@testable import PipGoCore

/// The scan lines' VHS motion (0.9.8): the lines roll down, a tracking band passes now and then, they stutter every
/// few seconds, and both line layers get the same frame for the same moment.
final class PipGoVHSTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 818_000_000)     // December 2026

    private func frames(seconds: Double, from origin: Double = 0) -> [PipGoVHSFrame] {
        (0 ..< Int(seconds / PipGoVHS.step)).map {
            PipGoVHS.frame(at: start.addingTimeInterval(origin + (Double($0) + 0.5) * PipGoVHS.step))
        }
    }

    /// `(b - a)` reduced to 0 ..< pitch.
    private func forward(_ a: Double, _ b: Double) -> Double {
        let d = (b - a).truncatingRemainder(dividingBy: PipGoVHS.pitch)
        return d < 0 ? d + PipGoVHS.pitch : d
    }

    func testSameMomentGivesTheSameFrameOnEveryLayer() {
        let early = start.addingTimeInterval((100 + 0.3) * PipGoVHS.step)
        let late = start.addingTimeInterval((100 + 0.6) * PipGoVHS.step)
        XCTAssertEqual(PipGoVHS.frame(at: early), PipGoVHS.frame(at: early))
        XCTAssertEqual(PipGoVHS.frame(at: early), PipGoVHS.frame(at: late), "one frame lasts 1/15 s")
    }

    func testLinesStayOnTheWatchPixelGrid() {
        for f in frames(seconds: 120) {
            XCTAssertGreaterThanOrEqual(f.roll, 0)
            XCTAssertLessThan(f.roll, PipGoVHS.pitch)
            XCTAssertEqual(f.roll, (f.roll / PipGoVHS.pixel).rounded() * PipGoVHS.pixel, "half-point steps")
            if let top = f.bandTop { XCTAssertEqual(top, (top / PipGoVHS.pixel).rounded() * PipGoVHS.pixel) }
        }
    }

    func testLinesCreepDownTheGlassBetweenStutters() {
        let all = frames(seconds: 30)
        XCTAssertEqual(Set(all.map(\.roll)).count, 6, "every half-point position comes up")
        var steps = 0
        for (a, b) in zip(all, all.dropFirst()) where !a.stutter && !b.stutter {
            XCTAssertTrue([0, PipGoVHS.pixel].contains(forward(a.roll, b.roll)), "steady roll moves down: \(a.roll) → \(b.roll)")
            steps += 1
        }
        XCTAssertGreaterThan(steps, 300)
    }

    func testStuttersComeEveryFewSecondsAndJumpTheLines() {
        let all = frames(seconds: 600)
        let starts = Set(all.map(\.lastStutter)).sorted()
        XCTAssertTrue((50 ... 120).contains(starts.count), "about one every 5–12 s: \(starts.count) in 10 min")
        let gaps = zip(starts, starts.dropFirst()).map { $1 - $0 }
        XCTAssertLessThan(gaps.max() ?? 99, 20, "never more than 20 s without one")
        XCTAssertGreaterThan(gaps.min() ?? 0, Double(PipGoVHS.stutterFrames) * PipGoVHS.step, "hiccups never overlap")

        let stuttering = all.filter(\.stutter).count
        XCTAssertTrue((2 * starts.count ... 5 * starts.count).contains(stuttering), "each lasts a few frames: \(stuttering)")
        var jumps = 0
        for (a, b) in zip(all, all.dropFirst()) where !a.stutter && b.stutter {
            XCTAssertFalse([0, PipGoVHS.pixel].contains(forward(a.roll, b.roll)), "a stutter moves the lines off their creep")
            XCTAssertGreaterThan(b.flash, 0, "and flickers them")
            jumps += 1
        }
        XCTAssertGreaterThan(jumps, 40)
        XCTAssertTrue(all.filter { !$0.stutter }.allSatisfy { $0.flash == 0 }, "steady lines never flicker")
    }

    func testTrackingBandDriftsDownAndLeaves() {
        let all = frames(seconds: 3 * PipGoVHS.bandCycle)
        let shown = all.filter { $0.bandTop != nil }.count
        XCTAssertEqual(Double(shown) / Double(all.count), PipGoVHS.bandTravel / PipGoVHS.bandCycle, accuracy: 0.02)
        var passes = 0, previous: Double?
        var lowest = Double.infinity, highest = -Double.infinity
        for f in all {
            guard let top = f.bandTop else { previous = nil; continue }
            if previous == nil { passes += 1 }
            if !f.stutter {
                if let previous { XCTAssertGreaterThanOrEqual(top, previous, "the band only moves down") }
                previous = top
                lowest = min(lowest, top)
                highest = max(highest, top)
            }
        }
        XCTAssertEqual(passes, 3)
        XCTAssertLessThan(lowest, 0, "enters from above the top edge")
        XCTAssertGreaterThan(highest, PipGoVHS.glassHeight - 10, "leaves below the bottom edge")
    }

    func testNoiseFlecksStayInsideTheBand() {
        var flecks = 0
        for f in frames(seconds: PipGoVHS.bandCycle) {
            let specks = PipGoVHS.specks(in: f)
            guard let top = f.bandTop else { XCTAssertTrue(specks.isEmpty); continue }
            for s in specks {
                XCTAssertGreaterThanOrEqual(s.y, top)
                XCTAssertLessThan(s.y, top + PipGoVHS.bandHeight)
                XCTAssertTrue((0 ..< PipGoVHS.glassWidth).contains(s.x))
                XCTAssertTrue((2 ... 10).contains(s.width))
                let onLine = forward(f.roll + PipGoVHS.pitch / 2, s.y)
                XCTAssertTrue(onLine < 0.001 || PipGoVHS.pitch - onLine < 0.001, "on a faint line")
            }
            flecks += specks.count
        }
        XCTAssertGreaterThan(flecks, 100)
    }

    func testStillFrameIsTheOldStaticLines() {
        XCTAssertEqual(PipGoVHSFrame.still.roll, 0)
        XCTAssertNil(PipGoVHSFrame.still.bandTop)
        XCTAssertFalse(PipGoVHSFrame.still.stutter)
        XCTAssertEqual(PipGoVHSFrame.still.flash, 0)
        XCTAssertTrue(PipGoVHS.specks(in: .still).isEmpty)
        XCTAssertTrue(PipGoVHSFrame.still.summary.contains("steady"))
    }

    /// The loop has no seam, and every Int it makes fits the 32-bit watch.
    func testLoopIsWholeAndSmall() {
        let loop = PipGoVHS.loop
        for period in [PipGoVHS.step, PipGoVHS.pitch / PipGoVHS.rollSpeed, PipGoVHS.bandCycle, PipGoVHS.stutterWindow] {
            let count = loop / period
            XCTAssertEqual(count, count.rounded(), accuracy: 1e-6, "\(period) s divides the loop")
        }
        XCTAssertLessThan(loop / PipGoVHS.step, Double(Int32.max))
        for seconds in [-1_000_000.0, 0, 4_000_000_000, 9_000_000_000] {
            let f = PipGoVHS.frame(at: Date(timeIntervalSinceReferenceDate: seconds))
            XCTAssertTrue((0 ..< PipGoVHS.pitch).contains(f.roll))
        }
    }
}
