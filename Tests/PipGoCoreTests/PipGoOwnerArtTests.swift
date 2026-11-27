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
}
