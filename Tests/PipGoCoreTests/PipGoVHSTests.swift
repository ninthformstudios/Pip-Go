import XCTest
@testable import PipGoCore

/// The scan lines' VHS motion (0.9.8, 0.9.9): the lines drift at an uneven tape speed and shimmer, a hum bar rolls
/// up, a tracking band passes now and then, the bottom edge carries head-switching noise, the tape stutters every
/// few seconds (the picture jolts, a tear of noise crosses it), and both line layers get the same frame for the
/// same moment.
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

    private func onPixel(_ value: Double) -> Bool { value == (value / PipGoVHS.pixel).rounded() * PipGoVHS.pixel }

    func testSameMomentGivesTheSameFrameOnEveryLayer() {
        let early = start.addingTimeInterval((100 + 0.3) * PipGoVHS.step)
        let late = start.addingTimeInterval((100 + 0.6) * PipGoVHS.step)
        XCTAssertEqual(PipGoVHS.frame(at: early), PipGoVHS.frame(at: early))
        XCTAssertEqual(PipGoVHS.frame(at: early), PipGoVHS.frame(at: late), "one frame lasts 1/15 s")
    }

    func testEverythingStaysOnTheWatchPixelGrid() {
        for f in frames(seconds: 120) {
            XCTAssertGreaterThanOrEqual(f.roll, 0)
            XCTAssertLessThan(f.roll, PipGoVHS.pitch)
            let values: [Double] = [f.roll, f.shiftX, f.shiftY, f.bandTop ?? 0, f.tearTop ?? 0, f.humTop ?? 0]
            for value in values {
                XCTAssertTrue(onPixel(value), "half-point steps: \(value)")
            }
        }
    }

    func testLinesDriftUnevenlyAndNeverSkip() {
        let all = frames(seconds: 30)
        XCTAssertEqual(Set(all.map(\.roll)).count, 6, "every half-point position comes up")
        var down = 0, back = 0, held = 0
        for (a, b) in zip(all, all.dropFirst()) where !a.stutter && !b.stutter {
            switch forward(a.roll, b.roll) {
            case 0: held += 1
            case PipGoVHS.pixel: down += 1
            case PipGoVHS.pitch - PipGoVHS.pixel: back += 1
            default: XCTFail("steady lines move one pixel at most: \(a.roll) → \(b.roll)")
            }
        }
        XCTAssertGreaterThan(down, back * 2, "mostly down the glass: \(down) down, \(back) back")
        XCTAssertGreaterThan(back, 0, "the tape speed wavers, now and then slipping back")
        XCTAssertGreaterThan(held, 0, "and now and then pausing")
    }

    func testStuttersComeEveryFewSecondsAndJoltThePicture() {
        let all = frames(seconds: 600)
        let starts = Set(all.map(\.lastStutter)).sorted()
        XCTAssertTrue((50 ... 120).contains(starts.count), "about one every 5–12 s: \(starts.count) in 10 min")
        let gaps = zip(starts, starts.dropFirst()).map { $1 - $0 }
        XCTAssertLessThan(gaps.max() ?? 99, 20, "never more than 20 s without one")
        XCTAssertGreaterThan(gaps.min() ?? 0, Double(PipGoVHS.stutterFrames.upperBound) * PipGoVHS.step, "hiccups never overlap")

        let stuttering = all.filter(\.stutter).count
        XCTAssertTrue((3 * starts.count ... 6 * starts.count).contains(stuttering), "each lasts 3–6 frames: \(stuttering)")
        var jolts = 0, slips = 0
        for (a, b) in zip(all, all.dropFirst()) where !a.stutter && b.stutter {
            XCTAssertTrue(b.shiftX != 0 || b.shiftY != 0, "a stutter knocks the picture")
            XCTAssertNotNil(b.tearTop, "and tears a strip of noise across it")
            XCTAssertGreaterThan(b.flash, 0, "and flickers the lines")
            if b.shiftX != 0 { jolts += 1 } else if b.shiftY > 0 { slips += 1 }
        }
        XCTAssertGreaterThan(jolts, 25, "sideways jolts")
        XCTAssertGreaterThan(slips, 5, "vertical-hold slips")
        for (a, b) in zip(all, all.dropFirst()) where a.stutter && b.stutter && a.lastStutter == b.lastStutter {
            XCTAssertLessThanOrEqual(abs(b.shiftX), abs(a.shiftX), "the picture settles back")
            XCTAssertLessThanOrEqual(abs(b.shiftY), abs(a.shiftY))
        }
        for f in all where !f.stutter {
            XCTAssertEqual(f.shiftX, 0); XCTAssertEqual(f.shiftY, 0)
            XCTAssertNil(f.tearTop); XCTAssertEqual(f.flash, 0)
        }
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

    func testHumBarRollsUpAllTheTime() {
        let all = frames(seconds: 3 * PipGoVHS.humCycle)
        var wraps = 0
        for (a, b) in zip(all, all.dropFirst()) {
            guard let x = a.humTop, let y = b.humTop else { return XCTFail("the hum bar is always there") }
            if y > x { wraps += 1 } else { XCTAssertLessThan(y - x, 0.01, "it rises") }
        }
        XCTAssertTrue((2 ... 3).contains(wraps), "a new bar every \(PipGoVHS.humCycle) s: \(wraps)")
    }

    func testNoiseStaysInsideTheBandAndTheTear() {
        var streaks = 0, long = 0
        for f in frames(seconds: 60) {
            let specks = PipGoVHS.specks(in: f)
            if f.bandTop == nil && f.tearTop == nil { XCTAssertTrue(specks.isEmpty) }
            for s in specks {
                let inBand = f.bandTop.map { s.y >= $0 && s.y < $0 + PipGoVHS.bandHeight } ?? false
                let inTear = f.tearTop.map { s.y >= $0 && s.y < $0 + PipGoVHS.tearHeight } ?? false
                XCTAssertTrue(inBand || inTear, "noise only in the band or a tear")
                XCTAssertTrue((0 ..< PipGoVHS.glassWidth).contains(s.x))
                XCTAssertTrue((2 ... 36).contains(s.width))
                XCTAssertTrue((0.25 ... 0.75).contains(s.strength))
                let onLine = forward(f.roll + PipGoVHS.pitch / 2, s.y)
                XCTAssertTrue(onLine < 0.001 || PipGoVHS.pitch - onLine < 0.001, "on a faint line")
                if s.width > 15 { long += 1 }
            }
            streaks += specks.count
        }
        XCTAssertGreaterThan(streaks, 300)
        XCTAssertGreaterThan(long, 10, "now and then a long streak")
    }

    func testHeadSwitchingHugsTheBottomEdge() {
        let bottom = 197.0                          // a 40 mm screen
        var patterns = Set<[Double]>()
        for f in frames(seconds: 2) {
            let specks = PipGoVHS.headSwitching(bottom: bottom, in: f)
            XCTAssertTrue((4 ... 8).contains(specks.count))
            for s in specks {
                XCTAssertTrue((bottom - 2.5 ... bottom - 1).contains(s.y))
                XCTAssertTrue((3 ... 40).contains(s.width))
            }
            patterns.insert(specks.map(\.x))
        }
        XCTAssertGreaterThan(patterns.count, 20, "new on every frame")
    }

    func testShimmerIsSmallAndVaried() {
        var levels = Set<Double>()
        for grain in [UInt64(1), 2, 3] {
            for line in -5 ..< 80 { levels.insert(PipGoVHS.shimmer(line: line, grain: PipGoVHS.mix(grain))) }
        }
        XCTAssertEqual(levels, [-0.035, 0, 0.045])
    }

    func testStillFrameIsTheOldStaticLines() {
        let still = PipGoVHSFrame.still
        XCTAssertEqual(still.roll, 0)
        XCTAssertEqual(still.shiftX, 0)
        XCTAssertEqual(still.shiftY, 0)
        XCTAssertNil(still.bandTop)
        XCTAssertNil(still.tearTop)
        XCTAssertNil(still.humTop)
        XCTAssertFalse(still.stutter)
        XCTAssertEqual(still.flash, 0)
        XCTAssertTrue(PipGoVHS.specks(in: still).isEmpty)
        XCTAssertTrue(still.summary.contains("steady"))
    }

    /// The loop has no seam, and every Int it makes fits the 32-bit watch.
    func testLoopIsWholeAndSmall() {
        let loop = PipGoVHS.loop
        for period in [PipGoVHS.step, PipGoVHS.pitch / PipGoVHS.driftSpeed, 3.6, 1.25,
                       PipGoVHS.bandCycle, PipGoVHS.humCycle, PipGoVHS.stutterWindow] {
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
