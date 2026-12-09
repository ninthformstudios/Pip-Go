import XCTest
@testable import PipGoCore

final class PipGoOwnerArtTests: XCTestCase {
    private let art = PipGoOwnerArt(slots: [
        "allRingsClosed": [.init(prefix: "allRingsClosed", frames: 10, interval: 0.1), .init(prefix: "allRingsClosedV1_", frames: 4, interval: 0.2)],
        "powerOn": [.init(prefix: "powerOn", frames: 20, interval: 0.05), .init(prefix: "powerOnV1_", frames: 60, interval: 0.1)],
        "idleRotation": [.init(prefix: "idleRotation", frames: 8, interval: 0.1), .init(prefix: "idleRotationV1_", frames: 8, interval: 0.1)],
    ])

    func testRotationByTime() {
        XCTAssertEqual(art.variant("allRingsClosed", at: Date(timeIntervalSinceReferenceDate: 5))?.prefix, "allRingsClosed")
        XCTAssertEqual(art.variant("allRingsClosed", at: Date(timeIntervalSinceReferenceDate: 35))?.prefix, "allRingsClosedV1_")
        XCTAssertEqual(art.variant("allRingsClosed", at: Date(timeIntervalSinceReferenceDate: 65))?.prefix, "allRingsClosed")
        XCTAssertNil(art.variant("medical", at: .now))
    }

    func testOneShotRotation() {
        XCTAssertEqual(art.variant("powerOn", occurrence: 0)?.prefix, "powerOn")
        XCTAssertEqual(art.variant("powerOn", occurrence: 1)?.prefix, "powerOnV1_")
        XCTAssertEqual(art.variant("powerOn", occurrence: 2)?.prefix, "powerOn")
        XCTAssertEqual(art.variant("powerOn", occurrence: -1)?.prefix, "powerOnV1_")
    }

    func testIdleRotationIncludesBuiltInWalk() {
        XCTAssertNil(art.idleVariant(at: Date(timeIntervalSinceReferenceDate: 1)), "slot 0 is the built-in walk")
        XCTAssertEqual(art.idleVariant(at: Date(timeIntervalSinceReferenceDate: 31))?.prefix, "idleRotation")
        XCTAssertEqual(art.idleVariant(at: Date(timeIntervalSinceReferenceDate: 61))?.prefix, "idleRotationV1_")
        XCTAssertNil(art.idleVariant(at: Date(timeIntervalSinceReferenceDate: 91)))
        XCTAssertNil(PipGoOwnerArt().idleVariant(at: .now))
    }

    func testFrameNamesAndSplash() {
        let v = PipGoOwnerArt.Variant(prefix: "powerOnV1_", frames: 60, interval: 0.1)
        XCTAssertEqual(v.frameName(at: Date(timeIntervalSinceReferenceDate: 0.25), playing: true), "powerOnV1_2")
        XCTAssertEqual(v.frameName(at: Date(timeIntervalSinceReferenceDate: 0.25), playing: false), "powerOnV1_0")
        XCTAssertEqual(PipGoOwnerArt.splashDuration(v), 3)
        XCTAssertEqual(PipGoOwnerArt.splashDuration(.init(prefix: "p", frames: 5, interval: 0.1)), 1)
    }

    func testManifestDecodes() throws {
        let json = #"{"slots":{"powerOff":[{"prefix":"powerOff","frames":12,"interval":0.08,"source":"x.gif"}]}}"#
        let decoded = try JSONDecoder().decode(PipGoOwnerArt.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.variants("powerOff").first?.frames, 12)
    }

    func testStillFrameAndBuiltInWalk() {
        let v = PipGoOwnerArt.Variant(prefix: "walk_", frames: 10, interval: 0.1, still: 6)
        XCTAssertEqual(v.frameName(at: .now, playing: false), "walk_6")
        XCTAssertEqual(PipGoOwnerArt.Variant(prefix: "x", frames: 3, interval: 0.1, still: 9).frameName(at: .now, playing: false), "x2", "clamped")
        let walk = PipGoOwnerArt.builtInWalk
        XCTAssertEqual(walk.interval, 0.15, "original export timing")
        XCTAssertEqual(walk.frameName(at: .now, playing: false), "Walk4", "widest stride for Reduce Motion")
        XCTAssertEqual(walk.duration, 1.2, accuracy: 0.0001)
        let box = PipGoOwnerArt.builtInWalkBox
        XCTAssertTrue(CGRect(origin: .zero, size: PipGoOwnerArt.builtInWalkCanvas).contains(box))
    }

    func testJumpRopeJoinsExerciseAndIdleRandomizersOnce() {
        let imported = PipGoOwnerArt.Variant(prefix: "artEnduranceVault_", frames: 76, interval: 0.0403, source: "EnduranceVault.gif")
        let art = PipGoOwnerArt(slots: ["activeMotion": [imported], "idleRotation": [imported], "running": [imported]])
            .withBuiltInRope().withBuiltInRope()
        XCTAssertEqual(art.variants("activeMotion"), [imported, PipGoOwnerArt.builtInRope], "exercise randomizer, once")
        XCTAssertEqual(art.variants("idleRotation"), [imported, PipGoOwnerArt.builtInRope], "wrist-raise pool, once")
        XCTAssertEqual(art.variants("running"), [imported], "other slots untouched")
        XCTAssertEqual(art.importedSources, ["EnduranceVault.gif"], "the quest picker lists files only")
        XCTAssertEqual(PipGoOwnerArt().withBuiltInRope().variants("activeMotion"), [PipGoOwnerArt.builtInRope])
    }

    func testJumpRopeLoopsItsFourFrames() {
        let rope = PipGoOwnerArt.builtInRope
        XCTAssertEqual((0..<8).map(rope.imageName), ["Rope0", "Rope1", "Rope2", "Rope3", "Rope0", "Rope1", "Rope2", "Rope3"])
        XCTAssertEqual(rope.duration, 3.2, accuracy: 0.001, "four loops as a one-shot surprise")
        XCTAssertTrue(rope.isBuiltIn)
        XCTAssertEqual(rope.frameName(at: Date(timeIntervalSinceReferenceDate: 1.05), playing: true), "Rope1")
        XCTAssertEqual(PipGoOwnerArt.Variant(prefix: "art_", frames: 3, interval: 0.1).imageName(2), "art_2", "imported clips unchanged")
    }

    /// Clips scaled by Vault Boy are wider than whole-scene ones; a narrow preview crops around him at full height.
    func testPreviewCropKeepsVaultBoyInView() throws {
        let scene = PipGoOwnerArt.Variant(prefix: "a", frames: 1, interval: 0.1)
        XCTAssertEqual(scene.canvasAspect, 240.0 / 372.0, accuracy: 0.0001, "older manifests: 240 x 372")
        XCTAssertEqual(scene.cropOffset(width: 40, height: 50), (40 - 50 * 240.0 / 372.0) / 2, accuracy: 0.001, "fits: centred")
        let left = PipGoOwnerArt.Variant(prefix: "b", frames: 1, interval: 0.1, aspect: 1.45, figureX: 0.2)
        XCTAssertEqual(left.cropOffset(width: 40, height: 50), 0, accuracy: 0.001, "near the left edge: no empty margin")
        let right = PipGoOwnerArt.Variant(prefix: "c", frames: 1, interval: 0.1, aspect: 1.45, figureX: 0.8)
        XCTAssertEqual(right.cropOffset(width: 40, height: 50), 40 - 72.5, accuracy: 0.001, "near the right edge")
        let middle = PipGoOwnerArt.Variant(prefix: "d", frames: 1, interval: 0.1, aspect: 1.45, figureX: 0.5)
        XCTAssertEqual(middle.cropOffset(width: 40, height: 50), 20 - 36.25, accuracy: 0.001, "centred on him")
        let json = #"{"slots":{"x":[{"prefix":"artX_","frames":2,"interval":0.05,"source":"X.gif","still":0,"aspect":1.2,"figureX":0.3,"figure":0.92}]}}"#
        let art = try JSONDecoder().decode(PipGoOwnerArt.self, from: Data(json.utf8))
        XCTAssertEqual(art.slots["x"]?.first?.aspect, 1.2)
        XCTAssertEqual(art.slots["x"]?.first?.figureX, 0.3)
    }
}

/// arm64_32 (the SE 2nd generation): frame maths must never turn the seconds since 2001 divided by a frame
/// length into an Int (about 5.4 billion for the walk in late 2026; Int tops out at 2,147,483,647 there).
final class PipGoFrameClockTests: XCTestCase {
    func testSameFrameAsTheOldMathsButSmallNumbers() {
        // 2001 to 2060, odd offsets, the intervals the app uses.
        for seconds in stride(from: 0.0, through: 1_900_000_000, by: 77_777_777.123) {
            let date = Date(timeIntervalSinceReferenceDate: seconds)
            for (interval, count) in [(0.04, 90), (0.15, 8), (0.2, 16), (1.0, 1), (30, 3), (0.056, 96)] {
                let expected = count > 1 ? Int(seconds / interval) % count : 0     // fine on this 64-bit test host
                let got = PipGoFrameClock.index(at: date, interval: interval, count: count)
                XCTAssertTrue((0..<max(count, 1)).contains(got))
                // Floating point may put a boundary instant in the neighbouring frame; never further.
                let distance = min(abs(got - expected), count - abs(got - expected))
                XCTAssertLessThanOrEqual(distance, 1, "t=\(seconds) interval=\(interval)")
            }
        }
    }

    func testValuesStayWithin32Bits() {
        let late2026 = Date(timeIntervalSinceReferenceDate: 818_000_000)
        XCTAssertGreaterThan(818_000_000 / 0.15, Double(Int32.max), "the old maths overflowed a 32-bit Int")
        XCTAssertEqual(PipGoFrameClock.index(at: late2026, interval: 0.15, count: 8), Int(818_000_000 / 0.15) % 8)
        XCTAssertEqual(PipGoFrameClock.index(at: Date(timeIntervalSinceReferenceDate: -5), interval: 1, count: 4), 3, "before 2001")
        XCTAssertEqual(PipGoFrameClock.index(at: late2026, interval: 0, count: 8), 0)
        XCTAssertEqual(PipGoOwnerArt.builtInWalk.frameName(at: late2026, playing: true), "Walk" + String(Int(818_000_000 / 0.15) % 8))
        XCTAssertTrue(PipGoFrameClock.firstHalf(of: 2, at: Date(timeIntervalSinceReferenceDate: 818_000_000.5)))
        XCTAssertFalse(PipGoFrameClock.firstHalf(of: 2, at: Date(timeIntervalSinceReferenceDate: 818_000_001.5)))
    }
}

final class PipGoSurprisePoolTests: XCTestCase {
    func testEveryStatusClipOnceAndNoFullScreenOnlyClip() {
        func v(_ source: String, _ prefix: String) -> PipGoOwnerArt.Variant { .init(prefix: prefix, frames: 2, interval: 0.1, source: source) }
        let art = PipGoOwnerArt(slots: [
            "boot": [v("Logo.gif", "artLogoFull_")],
            "powerOn": [v("Logo.gif", "artLogoFull_"), v("Armour.gif", "artArmourFull_")],
            "workshopCreated": [v("Armour.gif", "artArmour_")],
            "celebration": [v("Lucky.gif", "artLucky_"), v("Trophy.gif", "artTrophy_")],
            "achievementEarned": [v("Trophy.gif", "artTrophy_")],
        ]).withBuiltInRope()
        let pool = art.surprisePool
        XCTAssertEqual(Set(pool.map(\.source)), ["Armour.gif", "Lucky.gif", "Trophy.gif", PipGoOwnerArt.builtInRope.source])
        XCTAssertEqual(pool.count, 4, "each clip once")
        XCTAssertEqual(pool.first { $0.source == "Armour.gif" }?.prefix, "artArmour_", "the STATUS-sized variant, not the full-screen one")
        var surprise = PipGoSurprise()
        var played: [String] = []
        for i in 0..<4 {
            played += [surprise.roll(pool: pool.map(\.source), now: Date(timeIntervalSince1970: Double(i) * 1000), odds: 1, gap: 0,
                                     random: { 0.42 })].compactMap { $0 }
        }
        XCTAssertEqual(Set(played).count, 4, "every clip plays once before any repeats: \(played)")
    }

    /// The importer draws Vault Boy on every clip canvas at the size the app draws the walk: one constant, two places.
    func testFigureScaleMatchesTheImporter() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let script = try String(contentsOf: root.appendingPathComponent("tools/import-slot-art.py"), encoding: .utf8)
        XCTAssertTrue(script.contains("\nFIGURE_SCALE = \(PipGoOwnerArt.figureScale)\n"),
                      "tools/import-slot-art.py FIGURE_SCALE must equal PipGoOwnerArt.figureScale (\(PipGoOwnerArt.figureScale))")
        XCTAssertGreaterThan(PipGoOwnerArt.figureScale, 0.8)
        XCTAssertLessThanOrEqual(PipGoOwnerArt.figureScale, 1)
    }
}
