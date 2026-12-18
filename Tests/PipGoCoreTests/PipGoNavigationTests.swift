import XCTest
@testable import PipGoCore

final class PipGoNavigationTests: XCTestCase {
    func testDeepLinkParsesTabAndSection() throws {
        let link = try XCTUnwrap(PipGoDeepLink(url: URL(string: "pipgo://open?tab=data&section=logs")!))
        XCTAssertEqual(link.tab, .data)
        XCTAssertEqual(link.section, "LOGS")
        XCTAssertFalse(link.showsClock)
    }

    func testDeepLinkFallsBackToFirstSectionAndRejectsOtherSchemes() throws {
        let link = try XCTUnwrap(PipGoDeepLink(url: URL(string: "pipgo://open?tab=MAP&section=nowhere")!))
        var state = PipGoNavigationState()
        state.apply(link)
        XCTAssertEqual(state.section(for: .map), "WORLD", "unknown section falls back to the first")
        let category = try XCTUnwrap(PipGoDeepLink(url: URL(string: "pipgo://open?tab=stat&section=medical")!))
        var withOptions = PipGoNavigationState()
        withOptions.apply(category, options: ["STATUS", "MEDICAL", "SPECIAL", "PERKS"])
        XCTAssertEqual(withOptions.section(for: .stat, options: ["STATUS", "MEDICAL", "SPECIAL", "PERKS"]), "MEDICAL", "listed sections are reachable")
        XCTAssertNil(PipGoDeepLink(url: URL(string: "https://open?tab=map")!))
        XCTAssertNil(PipGoDeepLink(url: URL(string: "pipgo://delete")!))
        XCTAssertEqual(PipGoDeepLink(url: URL(string: "pipgo://clock")!)?.showsClock, true)
    }

    /// Links saved before 0.9.9 (a complication, a shortcut) to a tab's APPS list open that tab's INV shelf.
    func testOldAppsLinksOpenTheirInventoryShelf() throws {
        let expected: [(String, String)] = [("stat", "AID"), ("inv", "TOOLS"), ("data", "COMMS"), ("map", "NAV"), ("radio", "MEDIA")]
        for (tab, shelf) in expected {
            let link = try XCTUnwrap(PipGoDeepLink(url: URL(string: "pipgo://open?tab=\(tab)&section=APPS")!))
            XCTAssertEqual(link.tab, .inv, tab)
            XCTAssertEqual(link.section, shelf, tab)
            var state = PipGoNavigationState()
            state.apply(link)
            XCTAssertEqual(state.tab, .inv)
            XCTAssertEqual(state.section(for: .inv), shelf)
        }
    }

    func testDeepLinkRoundTrips() {
        for tab in PipGoTab.allCases {
            for section in tab.sections {
                let link = PipGoDeepLink(tab: tab, section: section)
                XCTAssertEqual(PipGoDeepLink(url: link.url), link, link.url.absoluteString)
            }
        }
    }

    func testStateRestoresAfterEncoding() {
        var state = PipGoNavigationState()
        state.open(.stat, section: "PERKS")
        state.open(.map, section: "COMPASS")
        let restored = PipGoNavigationState.decode(state.encoded())
        XCTAssertEqual(restored, state)
        XCTAssertEqual(restored?.tab, .map)
        XCTAssertEqual(restored?.section(for: .stat), "PERKS")
        XCTAssertEqual(restored?.section(for: .data), "QUESTS")
        XCTAssertFalse(restored?.clockVisible ?? true)
        XCTAssertNil(PipGoNavigationState.decode(Data("junk".utf8)))
    }

    func testRetiredRadioSectionsOpenNowPlaying() {
        // 0.9.3 and earlier saved LIBRARY or SIGNALS; RADIO is now the one NOW PLAYING screen.
        let saved = PipGoNavigationState(tab: .radio, sections: ["RADIO": "SIGNALS"], clockVisible: false)
        XCTAssertEqual(saved.section(for: .radio), "NOW PLAYING")
        var state = PipGoNavigationState()
        state.open(.radio, section: "LIBRARY")
        XCTAssertEqual(state.section(for: .radio), "NOW PLAYING")
    }

    func testReturnPolicyThresholds() {
        let left = Date(timeIntervalSince1970: 1_000)
        func returning(after seconds: TimeInterval, _ policy: PipGoReturnPolicy) -> Bool {
            var state = PipGoNavigationState(tab: .data, clockVisible: false)
            state.enterBackground(at: left)
            state.becomeActive(at: left.addingTimeInterval(seconds), policy: policy)
            XCTAssertNil(state.backgroundedAt)
            XCTAssertEqual(state.tab, .data, "the tab is never lost")
            return state.clockVisible
        }
        XCTAssertFalse(returning(after: 86_400, .lastScreen))
        XCTAssertFalse(returning(after: 119, .clockAfterTwoMinutes))
        XCTAssertTrue(returning(after: 120, .clockAfterTwoMinutes))
        XCTAssertFalse(returning(after: 3_599, .clockAfterOneHour))
        XCTAssertTrue(returning(after: 3_600, .clockAfterOneHour))
        XCTAssertTrue(returning(after: 0, .alwaysClock))
    }

    func testActivationWithoutBackgroundKeepsScreen() {
        var state = PipGoNavigationState(tab: .inv, clockVisible: false)
        XCTAssertFalse(state.becomeActive(at: .now, policy: .clockAfterTwoMinutes))
        XCTAssertFalse(state.clockVisible)
    }

    func testDeepLinkApplication() {
        var state = PipGoNavigationState()
        state.apply(PipGoDeepLink(tab: .stat, section: "PERKS"))
        XCTAssertEqual(state.tab, .stat)
        XCTAssertEqual(state.section(for: .stat), "PERKS")
        XCTAssertFalse(state.clockVisible)
        state.apply(PipGoDeepLink(showsClock: true))
        XCTAssertTrue(state.clockVisible)
        XCTAssertEqual(state.tab, .stat)
    }

    func testTabTitleLookup() {
        XCTAssertEqual(PipGoTab(title: "radio"), .radio)
        XCTAssertEqual(PipGoTab(title: "1"), .inv)
        XCTAssertNil(PipGoTab(title: "vats"))
    }
}

final class PipGoActivityContextTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    func testWorkoutElapsedExcludesPauses() {
        var session = PipGoWorkoutSession(kind: .running, startedAt: t0)
        XCTAssertEqual(session.elapsed(at: t0.addingTimeInterval(60)), 60)
        session.pause(at: t0.addingTimeInterval(60))
        XCTAssertNil(session.animationWorkout)
        XCTAssertEqual(session.elapsed(at: t0.addingTimeInterval(600)), 60)
        session.resume(at: t0.addingTimeInterval(90))
        XCTAssertEqual(session.animationWorkout, .running)
        XCTAssertEqual(session.elapsed(at: t0.addingTimeInterval(150)), 120)
        XCTAssertEqual(PipGoWorkoutSession.elapsedLabel(3_725), "1:02:05")
        XCTAssertEqual(PipGoWorkoutSession.elapsedLabel(65), "01:05")
    }

    func testWorkoutSessionPersists() throws {
        let session = PipGoWorkoutSession(kind: .cycling, startedAt: t0, pausedAt: nil, pausedTotal: 12)
        let data = try JSONEncoder().encode(session)
        XCTAssertEqual(try JSONDecoder().decode(PipGoWorkoutSession.self, from: data), session)
    }

    func testWorkoutDrivesAnimationAboveCalendarAndMotion() {
        let engine = PipGoAnimationEngine()
        let decision = engine.decide(for: .init(workout: .strength, observedMotion: .walking, calendarCategory: .work))
        XCTAssertEqual(decision.animation, .strengthTraining)
        XCTAssertEqual(engine.decide(for: .init(observedMotion: .walking, calendarCategory: .medical)).animation, .medical)
    }

    func testCalendarClassifier() {
        let c = PipGoCalendarClassifier()
        func ev(_ title: String, _ cal: String = "") -> PipGoCalendarClassifier.Event {
            .init(title: title, calendarTitle: cal, start: t0, end: t0.addingTimeInterval(3600))
        }
        XCTAssertEqual(c.category(for: ev("Dentist checkup")), .medical)
        XCTAssertEqual(c.category(for: ev("Team standup", "Work")), .work)
        XCTAssertEqual(c.category(for: ev("Sam", "Birthdays")), .birthday)
        XCTAssertEqual(c.category(for: ev("Sam's birthday party")), .birthday)
        XCTAssertEqual(c.category(for: ev("Dinner with family")), .personal)
        XCTAssertEqual(c.category(for: ev("Dryer repair")), .uncategorized, "dr must match whole words only")
        XCTAssertEqual(c.category(for: ev("Doctor and then a meeting")), .medical, "medical outranks work")
    }

    func testCurrentEventWindow() {
        let c = PipGoCalendarClassifier()
        let meeting = PipGoCalendarClassifier.Event(title: "Client meeting", start: t0.addingTimeInterval(600), end: t0.addingTimeInterval(4200))
        let allDayTrip = PipGoCalendarClassifier.Event(title: "Trip", start: t0.addingTimeInterval(-3600), end: t0.addingTimeInterval(80_000), isAllDay: true)
        let bday = PipGoCalendarClassifier.Event(title: "Alex birthday", start: t0.addingTimeInterval(-3600), end: t0.addingTimeInterval(80_000), isAllDay: true)
        XCTAssertEqual(c.current(from: [meeting, allDayTrip], at: t0)?.1, .work, "starts within the 15 min lead")
        XCTAssertNil(c.current(from: [meeting, allDayTrip], at: t0.addingTimeInterval(-600)))
        XCTAssertEqual(c.current(from: [bday], at: t0)?.1, .birthday)
        XCTAssertNil(c.current(from: [meeting], at: t0.addingTimeInterval(4200)))
    }

    func testArtworkFrames() {
        let walk = PipGoArtwork.artwork(for: .walking)
        XCTAssertEqual(walk.frameName(at: Date(timeIntervalSinceReferenceDate: 0.31), playing: true), "Walk2")
        XCTAssertEqual(walk.frameName(at: Date(timeIntervalSinceReferenceDate: 0.31), playing: false), "Walk0")
        XCTAssertEqual(PipGoArtwork.artwork(for: .activeMotion).framePrefix, "Rope")
        for animation in PipGoAnimationID.allCases {
            let art = PipGoArtwork.artwork(for: animation)
            XCTAssertTrue(["Walk", "Rope"].contains(art.framePrefix))
            XCTAssertLessThanOrEqual(art.frameCount, art.framePrefix == "Walk" ? 8 : 4)
            XCTAssertFalse(art.label.isEmpty)
        }
    }
}
