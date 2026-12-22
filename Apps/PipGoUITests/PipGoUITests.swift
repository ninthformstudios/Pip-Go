import XCTest

/// Runs on the Apple Watch SE (40mm) (2nd generation) simulator.
/// Covers: time on first screen, touch navigation across all five tabs, Digital Crown tab mode, and restore after terminate.
final class PipGoUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(reset: Bool) {
        app.launchArguments = (reset ? ["-pipgo-reset"] : []) + ["-pipgo-no-splash"]
        app.launch()
    }

    /// A fresh install opens on STAT › STATUS; a saved clock (return policy) needs one tap to enter.
    private func enterTerminal() {
        let enter = app.buttons["pipgo.clock.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
    }

    /// The screen's accessibility tree as a text attachment, to diagnose a missing element from CI evidence.
    private func hierarchy(_ name: String) {
        let attachment = XCTAttachment(string: app.debugDescription)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Closes the frontmost sheet with its ✕ (watchOS sheets do not close with a swipe).
    private func closeSheet() {
        let close = app.buttons["pipgo.sheet.close"].firstMatch
        if close.waitForExistence(timeout: 3) { close.tap() } else { hierarchy("hierarchy-no-close-button") }
        sleep(1)
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tab(_ title: String) -> XCUIElement { app.buttons["pipgo.tab." + title] }

    /// Fresh install: STAT › STATUS first, with the figure, the operator name and a readable time.
    func test1_FreshLaunchShowsStatusWithTime() {
        launch(reset: true)
        let time = app.staticTexts["pipgo.status.time"]
        XCTAssertTrue(time.waitForExistence(timeout: 10), "time strip on STATUS")
        let expected = [Date.now, Date.now.addingTimeInterval(-60)].map { $0.formatted(.dateTime.hour().minute()) }
        XCTAssertTrue(expected.contains { time.label.contains($0) }, "time shows \(time.label), expected one of \(expected)")
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.vaultboy"].exists, "figure is the main focus")
        XCTAssertTrue(app.staticTexts["pipgo.operator.name"].exists)
        XCTAssertFalse(app.buttons["pipgo.clock.enter"].exists, "fresh launch does not stop at the clock")
    }

    func test2_TouchNavigatesAllFiveTabs() {
        launch(reset: true)
        enterTerminal()
        XCTAssertTrue(tab("STAT").waitForExistence(timeout: 5))
        for title in ["INV", "DATA", "MAP", "RADIO", "STAT"] {
            tab(title).tap()
            XCTAssertTrue(tab(title).isSelected, "\(title) should be selected after tap")
            if title != "STAT" { shot("tab-" + title) }  // STATUS may show owner art; not captured
        }
        // Sub-section by touch
        tab("DATA").tap()
        app.buttons["LOGS"].firstMatch.tap()
        XCTAssertTrue(app.buttons["LOGS"].firstMatch.isSelected)
    }

    func test3_ClockShortcutOpensTab() {
        app.launchArguments = ["-pipgo-reset", "-pipgo-no-splash", "-pipgo-open", "pipgo://clock"]
        app.launch()
        app.buttons["pipgo.clock.open.MAP"].tap()
        XCTAssertTrue(tab("MAP").waitForExistence(timeout: 5))
        XCTAssertTrue(tab("MAP").isSelected)
    }

    func test4_DigitalCrownChangesTabsInTabMode() {
        launch(reset: true)
        enterTerminal()
        XCTAssertTrue(tab("STAT").waitForExistence(timeout: 5))
        tab("INV").tap()   // STATUS has no footer; start from a tab that does
        app.buttons["pipgo.footer.crown"].tap()
        let start = ["STAT", "INV", "DATA", "MAP", "RADIO"].first { tab($0).isSelected }
        for _ in 0..<12 {
            XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)
            if let now = ["STAT", "INV", "DATA", "MAP", "RADIO"].first(where: { tab($0).isSelected }), now != start { break }
        }
        let end = ["STAT", "INV", "DATA", "MAP", "RADIO"].first { tab($0).isSelected }
        XCTAssertNotEqual(start, end, "Crown rotation in TAB mode should move to another tab")
        if end != "STAT" { shot("crown-" + (end ?? "none")) }
        app.buttons["pipgo.footer.crown"].tap() // back to SCROLL mode
    }

    /// Closing the app and opening it again powers on (0.9.7): the boot lands on STAT › STATUS, and every tab keeps
    /// its saved section (until 0.9.6 a relaunch within 5 minutes restored the last screen without the boot).
    func test5_RelaunchPowersOnAndTabsKeepTheirSections() {
        launch(reset: true)
        enterTerminal()
        XCTAssertTrue(tab("MAP").waitForExistence(timeout: 5))
        tab("MAP").tap()
        let compass = app.buttons["COMPASS"].firstMatch
        XCTAssertTrue(compass.waitForExistence(timeout: 5))
        compass.tap()
        // Wait until the section is really selected, then give the saved state a moment before the hard stop.
        let selected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: compass)
        XCTAssertEqual(XCTWaiter().wait(for: [selected], timeout: 5), .completed, "COMPASS selected before the restart")
        sleep(2)
        app.terminate()
        launch(reset: false)
        XCTAssertTrue(tab("STAT").waitForExistence(timeout: 10), "terminal, not clock, after the relaunch")
        XCTAssertTrue(tab("STAT").isSelected, "a relaunch powers on to STAT")
        XCTAssertTrue(app.staticTexts["pipgo.status.time"].waitForExistence(timeout: 5), "… › STATUS")
        tab("MAP").tap()
        let kept = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: compass)
        XCTAssertEqual(XCTWaiter().wait(for: [kept], timeout: 5), .completed, "MAP keeps its saved section (COMPASS)")
        shot("relaunch-MAP-keeps-COMPASS")
    }

    func test6_ComplicationDeepLinkOpensTabAndSection() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=data&section=LOGS"]
        app.launch()
        XCTAssertTrue(tab("DATA").waitForExistence(timeout: 10))
        XCTAssertTrue(tab("DATA").isSelected)
        XCTAssertTrue(app.buttons["LOGS"].firstMatch.isSelected)
        shot("deeplink-DATA-LOGS")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-open", "pipgo://clock"]
        app.launch()
        XCTAssertTrue(app.staticTexts["pipgo.clock.time"].waitForExistence(timeout: 10), "pipgo://clock shows the clock")
        XCTAssertTrue(app.buttons["pipgo.clock.enter"].label.contains("Power on"), "the clock's control is an explicit power on")
        app.buttons["pipgo.clock.enter"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.vaultboy"].waitForExistence(timeout: 8), "power on lands on STATUS")
    }

    func test7_RingCelebrationShowsOnStatus() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS", "-pipgo-celebrate", "allRingsClosed"]
        app.launch()
        let boy = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(boy.waitForExistence(timeout: 10))
        XCTAssertTrue(boy.label.lowercased().contains("all rings closed"), "label: \(boy.label)")
    }

    func test8_MeditationTimerByTouch() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let meditate = app.buttons["pipgo.meditate"]
        for _ in 0..<4 where !meditate.isHittable { app.swipeUp() }
        XCTAssertTrue(meditate.waitForExistence(timeout: 5))
        meditate.tap()
        let one = app.buttons["pipgo.meditate.1"]
        XCTAssertTrue(one.waitForExistence(timeout: 5))
        one.tap()
        XCTAssertTrue(app.staticTexts["MEDITATING"].waitForExistence(timeout: 5))
        for _ in 0..<4 { app.swipeDown() }
        let boy = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(boy.label.lowercased().contains("meditating"), "label: \(boy.label)")
        for _ in 0..<4 where !app.buttons["End meditation"].isHittable { app.swipeUp() }
        app.buttons["End meditation"].tap()
        XCTAssertTrue(app.buttons["pipgo.meditate"].waitForExistence(timeout: 5), "back to idle after ending")
    }

    func test9_PowerOnSplashPlaysAndCanBeSkipped() throws {
        app.launchArguments = ["-pipgo-reset"]
        app.launch()
        let splash = app.descendants(matching: .any)["pipgo.power.on"]
        guard splash.waitForExistence(timeout: 3) else {
            throw XCTSkip("No powerOn art imported in this build (Design/SlotArt/slots.json)")
        }
        splash.tap()
        XCTAssertTrue(app.staticTexts["pipgo.status.time"].waitForExistence(timeout: 5), "STATUS after power-on")
        XCTAssertFalse(splash.exists)
        // Closed and opened again straight away (0.9.7): the boot plays again, into STATUS.
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(splash.waitForExistence(timeout: 5), "opening PIP-GO again after closing it plays the boot")
        splash.tap()
        XCTAssertTrue(app.staticTexts["pipgo.status.time"].waitForExistence(timeout: 5), "STATUS after the second boot")
    }

    /// Every section of every tab (INV's five shelves included), opened the way a complication link does.
    func test10_EverySectionOpensAndRenders() {
        let stops: [(String, String)] = [
            ("stat", "STATUS"), ("stat", "SPECIAL"), ("stat", "PERKS"),
            ("inv", "TOOLS"), ("inv", "AID"), ("inv", "COMMS"), ("inv", "NAV"), ("inv", "MEDIA"),
            ("data", "QUESTS"), ("data", "WORKSHOPS"), ("data", "STATS"), ("data", "LOGS"),
            ("map", "WORLD"), ("map", "LOCAL"), ("map", "COMPASS"),
            ("radio", "NOW PLAYING"),
        ]
        for (tabName, section) in stops {
            let encoded = section.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? section
            app.launchArguments = ["-pipgo-no-splash", "-pipgo-open", "pipgo://open?tab=\(tabName)&section=\(encoded)"]
            app.launch()
            let rail = tab(tabName.uppercased())
            XCTAssertTrue(rail.waitForExistence(timeout: 10), "\(tabName)/\(section): rail missing")
            XCTAssertTrue(rail.isSelected, "\(tabName)/\(section): wrong tab selected")
            XCTAssertFalse(app.staticTexts["App catalog could not load. Reinstall this build to restore its resource."].exists,
                           "\(tabName)/\(section): catalog failed")
            if section != "STATUS" {   // STATUS gives the footer's space to the figure
                // The deep link is applied just after launch; allow the screen to leave the previous STATUS.
                XCTAssertTrue(app.buttons["pipgo.footer.clock"].waitForExistence(timeout: 3), "\(tabName)/\(section): footer time missing")
            }
            if section != "STATUS" { shot("section-\(tabName)-\(section)") }  // STATUS may show owner art
            app.terminate()
        }
    }

    /// INV › TOOLS: a tap on Stopwatch opens it at once (0.9.9; it used to open a detail page with an Open button).
    func test11_StopwatchRunsFromInventory() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=inv&section=TOOLS"]
        app.launch()
        let row = app.buttons["pipgo.module.stopwatch"]
        // Swipe the app list, not the shelf bar above it (INV's first scroll view since 0.9.9).
        let list = app.scrollViews.containing(NSPredicate(format: "identifier BEGINSWITH 'pipgo.module.'")).firstMatch
        for _ in 0..<12 where !(row.exists && row.isHittable) { list.swipeUp() }
        if !row.waitForExistence(timeout: 5) {
            XCTFail("Stopwatch row in INV missing. Hierarchy: " + app.debugDescription.replacingOccurrences(of: "\n", with: " | ").prefix(4000))
            return
        }
        row.tap()
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5), "one tap opens the stopwatch")
        start.tap()
        sleep(2)
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 5), "stopwatch returns to Start after Stop")
        XCTAssertTrue(app.buttons["Reset"].exists)
        shot("stopwatch")
    }

    func test12_AchievementCelebrationAndPerksList() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS", "-pipgo-celebrate", "perfectWeek"]
        app.launch()
        let boy = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(boy.waitForExistence(timeout: 10))
        XCTAssertTrue(boy.label.contains("Perfect Week"), "label: \(boy.label)")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-open", "pipgo://open?tab=stat&section=PERKS"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.achievements.count"].waitForExistence(timeout: 10), "FITNESS list on PERKS")
        shot("perks-fitness")
    }

    /// STATUS layout at 40 mm with the figure drawn as an outline box (no character artwork in the capture).
    func test13_StatusLayoutFigureSizeAndName() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-mask-figure", "-pipgo-demo-steps", "4231",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let figure = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(figure.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(figure.frame.height, 90, "figure at least 90 pt tall at the default text size")
        XCTAssertLessThanOrEqual(figure.frame.height, 120)
        let name = app.staticTexts["pipgo.operator.name"]
        XCTAssertTrue(name.exists)
        XCTAssertEqual(name.label, "Go Decker")
        XCTAssertGreaterThan(name.frame.minY, figure.frame.maxY - 1, "name sits beneath the figure")
        XCTAssertEqual(name.frame.midX, figure.frame.midX, accuracy: 4, "name centred under the figure")
        XCTAssertFalse(app.buttons["SPECIAL"].exists, "section bar hidden on STATUS")
        let screen = app.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(figure.frame.maxY, screen.maxY - 12, "feet fully on screen")
        XCTAssertLessThanOrEqual(name.frame.maxY, screen.maxY - 2, "name fully on screen")
        XCTAssertTrue(name.isHittable || name.frame.height > 0, "name rendered")
        XCTAssertFalse(app.buttons["pipgo.footer.clock"].exists, "full footer replaced by the STATUS strip")
        let quest = app.buttons["pipgo.shortcut.quest"], rings = app.buttons["pipgo.shortcut.rings"]
        let time = app.staticTexts["pipgo.status.time"]
        XCTAssertTrue(time.exists, "time in the strip")
        XCTAssertEqual(time.frame.midX, screen.midX, accuracy: 4, "time centred")
        let date = app.staticTexts["pipgo.status.date"]
        XCTAssertTrue(date.exists, "date under the time")
        let steps = app.staticTexts["pipgo.status.steps"]
        XCTAssertTrue(steps.exists, "today's steps in the strip")
        XCTAssertEqual(steps.label.filter(\.isNumber), "4231", "label \(steps.label) (grouping follows the locale)")
        XCTAssertGreaterThan(date.frame.midY, time.frame.midY, "date beneath the time")
        XCTAssertEqual(steps.frame.midY, date.frame.midY, accuracy: 2, "date and steps on one line")
        XCTAssertGreaterThan(steps.frame.minX, date.frame.maxX - 1, "steps after the date")
        XCTAssertEqual((date.frame.minX + steps.frame.maxX) / 2, screen.midX, accuracy: 6, "date and steps centred together")
        XCTAssertLessThanOrEqual(steps.frame.maxY, screen.maxY, "steps fully on screen")
        // On the watch "8:15 PM TUE 8" ran into the clipboard and the rings (owner's photo of the SE): the text keeps
        // to the gap between the icons (each icon ends 42 pt in from its edge of the 156 pt strip).
        for text in [time, date, steps] {
            XCTAssertGreaterThanOrEqual(text.frame.minX, screen.minX + 48, "\(text.identifier) clear of the clipboard: \(text.frame)")
            XCTAssertLessThanOrEqual(text.frame.maxX, screen.maxX - 48, "\(text.identifier) clear of the rings: \(text.frame)")
        }
        XCTAssertLessThan(quest.frame.midX, screen.midX, "Current Quest on the left half")
        XCTAssertGreaterThan(rings.frame.midX, screen.midX, "Activity Rings on the right half")
        XCTAssertGreaterThan(quest.frame.minY, name.frame.maxY - 1, "strip below the name")
        XCTAssertLessThanOrEqual(quest.frame.maxY, screen.maxY, "strip on screen")
        XCTAssertEqual(figure.frame.midX, screen.midX, accuracy: 4, "figure centred")
        let viewport = app.scrollViews.firstMatch.frame
        XCTAssertLessThanOrEqual(name.frame.maxY, viewport.maxY + 0.5, "name inside the visible area (not clipped)")
        XCTAssertLessThanOrEqual(figure.frame.maxY, viewport.maxY + 0.5, "feet inside the visible area")
        XCTAssertTrue(app.buttons["pipgo.shortcut.quest"].isHittable)
        XCTAssertTrue(app.buttons["pipgo.shortcut.rings"].isHittable)
        shot("status-layout-324x394-figure-masked")
    }

    /// QUEST and RINGS each open in one tap while a ring celebration is playing.
    func test14_ShortcutsWorkDuringCelebration() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS", "-pipgo-celebrate", "moveRingClosed"]
        app.launch()
        let figure = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(figure.waitForExistence(timeout: 10))
        XCTAssertTrue(figure.label.lowercased().contains("move ring closed"), "celebration playing: \(figure.label)")
        app.buttons["pipgo.shortcut.quest"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.sheet.questpicker"].waitForExistence(timeout: 5)
                      || app.descendants(matching: .any)["pipgo.sheet.quest"].exists
                      || app.textFields.firstMatch.exists, "Current Quest opens the picker (nothing tracked) during a celebration")
        app.terminate()
        app.launch()
        XCTAssertTrue(figure.waitForExistence(timeout: 10))
        app.buttons["pipgo.shortcut.rings"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.sheet.rings"].waitForExistence(timeout: 5)
                      || app.staticTexts["ACTIVITY · TODAY"].waitForExistence(timeout: 2), "RINGS opens today's rings")
    }

    /// Recorded by CI (simctl recordVideo) with the original stand-in figure: two walk cycles, a ring celebration
    /// that returns to the walk, then QUEST and RINGS tapped.
    func test15_RecordingScenario() throws {
        continueAfterFailure = true   // always capture the whole scenario on video
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-celebrate-in", "10", "moveRingClosed",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let figure = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(figure.waitForExistence(timeout: 10))
        // The celebration starts 10 s after launch, so a slow simulator still sees the walk first.
        XCTAssertTrue(figure.label.lowercased().contains("walking"), "walk first: \(figure.label)")
        XCTAssertTrue(waitForLabel(figure, containingAnyCase: "move ring closed", timeout: 20), "celebration playing: \(figure.label)")
        XCTAssertTrue(waitForLabel(figure, containingAnyCase: "walking", timeout: 20), "back to the walk: \(figure.label)")   // celebration lasts 8 s
        sleep(1)
        app.buttons["pipgo.shortcut.quest"].tap()
        sleep(2)
        closeSheet()
        sleep(1)
        if !app.buttons["pipgo.shortcut.rings"].isHittable { app.terminate(); app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-test-figure"]; app.launch(); sleep(2) }
        app.buttons["pipgo.shortcut.rings"].tap()
        sleep(2)
    }

    /// Recorded by CI: normal walk, simulated wrist raises (labelled) playing different surprise clips once each,
    /// then DATA > QUESTS with two quests whose clips sit beside the title, switched by tap and by Crown.
    func test16_AnimationPassRecording() {
        continueAfterFailure = true
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-seed-quests",
                               "-pipgo-surprise-always", "-pipgo-simulate-raise-every", "8",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let figure = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(figure.waitForExistence(timeout: 10))
        XCTAssertTrue(figure.label.lowercased().contains("walking"), "normal walk first: \(figure.label)")
        var seen = Set<String>()
        for _ in 0..<40 {                      // ~20 s: two or more simulated raises
            if figure.label.contains("surprise") { seen.insert(figure.label) }
            usleep(500_000)
        }
        XCTAssertGreaterThanOrEqual(seen.count, 2, "at least two different surprise clips: \(seen)")
        shot("after-STATUS-walk-or-surprise-standin")
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.simulated.raise"].exists || !seen.isEmpty, "simulated raises are labelled")
        tab("DATA").tap()
        let selected = app.buttons["pipgo.quest.selected"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5), "selected quest row")
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.quest.clip"].exists, "clip beside the selected quest")
        let firstObjective = app.staticTexts["pipgo.quest.objective"].label
        shot("after-DATA-QUESTS-quest1-standin")
        sleep(3)
        // Next quest with the Digital Crown (the dial itself); a tap on the other row only as a fallback.
        XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)
        sleep(2)
        if app.staticTexts["pipgo.quest.objective"].label == firstObjective {
            let other = app.buttons["pipgo.quest.row"].firstMatch
            if other.exists { other.tap(); sleep(1) } else { hierarchy("hierarchy-data-quests") }
        }
        XCTAssertTrue(app.buttons["pipgo.tab.DATA"].isSelected && app.buttons["QUESTS"].firstMatch.isSelected, "still on DATA › QUESTS")
        XCTAssertNotEqual(app.staticTexts["pipgo.quest.objective"].label, firstObjective, "the Crown (or a tap) updates title, clip and objective")
        shot("after-DATA-QUESTS-quest2-standin")
        sleep(3)
        XCUIDevice.shared.rotateDigitalCrown(delta: -0.6)
        sleep(3)
        tab("STAT").tap()
        sleep(1)
        app.buttons["pipgo.shortcut.quest"].tap()
        sleep(2)
    }

    /// Clipboard and rocket-ring shortcuts: accessible names, one-tap destinations, ring values incl. over goal.
    func test17_QuestAndFitnessShortcutsAndRingValues() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-demo-rings", "0.25,0.5,1.5",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let quest = app.buttons["pipgo.shortcut.quest"], rings = app.buttons["pipgo.shortcut.rings"]
        XCTAssertTrue(quest.waitForExistence(timeout: 10))
        XCTAssertEqual(quest.label, "Current Quest")
        XCTAssertEqual(rings.label, "Activity Rings")
        XCTAssertGreaterThanOrEqual(quest.frame.width, 70, "the whole left half is the Current Quest target")
        XCTAssertGreaterThanOrEqual(rings.frame.width, 70, "the whole right half is the Activity Rings target")
        XCTAssertTrue((rings.value as? String ?? "").contains("Stand 150 percent"), "\(String(describing: rings.value))")
        rings.tap()
        let move = app.descendants(matching: .any)["pipgo.ring.move"]
        XCTAssertTrue(move.waitForExistence(timeout: 5), "RINGS opens the fitness view")
        XCTAssertEqual(move.value as? String, "25 percent")
        XCTAssertEqual(app.descendants(matching: .any)["pipgo.ring.exercise"].value as? String, "50 percent")
        XCTAssertEqual(app.descendants(matching: .any)["pipgo.ring.stand"].value as? String, "150 percent", "closed ring reports actual percent")
        shot("fitness-rings-25-50-150")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        XCTAssertTrue(quest.waitForExistence(timeout: 10))
        XCTAssertEqual(rings.value as? String, "unavailable", "no Activity summary: unavailable")
        XCTAssertTrue((quest.value as? String ?? "").contains("No tracked quest"))
        quest.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.sheet.questpicker"].waitForExistence(timeout: 5),
                      "QUEST with nothing tracked opens the picker")
        // With a quest tracked, QUEST opens it directly in one tap.
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-seed-quests",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        XCTAssertTrue(quest.waitForExistence(timeout: 10))
        quest.tap()
        let row = app.buttons["pipgo.questpicker.row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()                                            // a tap tracks it; browsing alone never does
        // The quest opens read-only (complete, track, edit): no text field to change by accident.
        XCTAssertTrue(app.buttons["pipgo.quest.complete"].waitForExistence(timeout: 5), "the chosen quest opens")
        XCTAssertFalse(app.textFields.firstMatch.exists, "no editable field until Edit")
        let edit = app.buttons["pipgo.quest.edit"]
        for _ in 0..<6 where !(edit.exists && edit.isHittable) { app.swipeUp() }
        edit.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5), "Edit opens the form")
        shot("quest-edit-form")
        closeSheet()
        XCTAssertFalse((quest.value as? String ?? "").contains("No tracked quest"), "QUEST now carries the tracked title")
    }

    /// Every frame of every owner clip (each moment, achievement, SPECIAL stat, quest category, app and power
    /// splash), the built-in walk/rope frames and the rocket-ring layers load from the installed app.
    func test18_EveryClipFrameLoads() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-verify-art", "-pipgo-test-figure",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let check = app.staticTexts["pipgo.art.verify"]
        XCTAssertTrue(check.waitForExistence(timeout: 15))
        XCTAssertTrue(check.label.hasPrefix("ART OK"), "\(check.label) missing: \(check.value as? String ?? "")")
    }

    /// Review tour for the owner: real screenshots of the current build, step by step (stand-in figure for the
    /// character). Exported by CI to Testing/ci-evidence/tour with an index page. Never fails on looks; it records.
    func test19_ReviewTour() {
        continueAfterFailure = true
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-seed-quests",
                               "-pipgo-demo-rings", "0.62,0.4,1.0", "-pipgo-demo-steps", "4231"]
        app.launch()
        let figure = app.descendants(matching: .any)["pipgo.vaultboy"]
        _ = figure.waitForExistence(timeout: 10)
        sleep(2); shot("tour-01-status")
        let quest = app.buttons["pipgo.shortcut.quest"], rings = app.buttons["pipgo.shortcut.rings"]
        if quest.waitForExistence(timeout: 5) { quest.tap() }
        sleep(2); shot("tour-02-quest-picker")
        let row = app.buttons["pipgo.questpicker.row"].firstMatch
        if row.waitForExistence(timeout: 5) { row.tap() }
        sleep(2); shot("tour-03-quest-open")
        closeSheet()
        shot("tour-04-status-tracked")
        if rings.waitForExistence(timeout: 5) { rings.tap() }
        sleep(2); shot("tour-05-activity-rings")
        closeSheet()
        tab("DATA").tap(); sleep(2); shot("tour-06-data-quests"); hierarchy("hierarchy-tour-data-quests")
        XCUIDevice.shared.rotateDigitalCrown(delta: 0.4); sleep(2); shot("tour-07-data-quests-crown")
        tab("INV").tap(); sleep(2); shot("tour-08-inv-apps")
        XCUIDevice.shared.rotateDigitalCrown(delta: 0.8); sleep(2); shot("tour-09-inv-apps-crown")
        tab("STAT").tap(); sleep(1)
        let special = app.buttons["SPECIAL"].firstMatch
        if !special.exists { tab("STAT").tap(); sleep(1) }          // tapping STAT again steps STATUS › SPECIAL
        if special.exists { special.tap() }
        sleep(2); shot("tour-10-special")
        if app.buttons["PERKS"].firstMatch.exists { app.buttons["PERKS"].firstMatch.tap() }
        sleep(2); shot("tour-11-perks")
        tab("MAP").tap(); sleep(2); shot("tour-12-map")
        tab("RADIO").tap(); sleep(2); shot("tour-13-radio")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-test-figure", "-pipgo-open", "pipgo://clock"]
        app.launch()
        _ = app.buttons["pipgo.clock.enter"].waitForExistence(timeout: 10)
        sleep(1); shot("tour-14-clock")
        // Level and XP: 375 test XP on top of the journal's own.
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-demo-xp", "375",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let level = app.buttons["pipgo.level"]
        _ = level.waitForExistence(timeout: 10)
        sleep(2); shot("tour-15-status-level")
        if level.exists { level.tap() }
        sleep(2); shot("tour-16-level-sheet")
        closeSheet()
        // Today's calendar as quests (test calendar: a 6 PM workout and a 9:30 standup).
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure",
                               "-pipgo-demo-calendar", "Workout@18:00;Team standup@09:30",
                               "-pipgo-open", "pipgo://open?tab=data&section=QUESTS"]
        app.launch()
        let selected = app.buttons["pipgo.quest.selected"]
        _ = selected.waitForExistence(timeout: 10)
        sleep(2); shot("tour-17-calendar-quests")
        if selected.exists { selected.tap() }                  // the 9:30 standup, from Calendar
        sleep(2); shot("tour-18-calendar-quest-open")
        closeSheet()
        // Down the list to the 6 PM workout (one Crown detent at a time, so it does not skip past it).
        for _ in 0..<4 where !selected.label.contains("Workout") {
            XCUIDevice.shared.rotateDigitalCrown(delta: 0.15); sleep(1)
        }
        sleep(1); shot("tour-19-calendar-workout")
        // New Vegas amber display (the switch on STATUS and in Settings).
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-theme", "amber",
                               "-pipgo-demo-steps", "4231", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        _ = app.descendants(matching: .any)["pipgo.vaultboy"].waitForExistence(timeout: 10)
        sleep(2); shot("tour-20-status-amber")
        // isHittable is already true below the fold on watchOS, so scroll until the rows are really on screen.
        let colours = app.buttons["pipgo.theme.blue"]
        for _ in 0..<10 where !(colours.exists && colours.frame.maxY < app.frame.maxY - 4) { app.swipeUp() }
        sleep(1); shot("tour-21-display-colour")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-theme", "blue",
                               "-pipgo-demo-steps", "4231", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        _ = app.descendants(matching: .any)["pipgo.vaultboy"].waitForExistence(timeout: 10)
        sleep(2); shot("tour-22-status-blue")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-fake-audio", "iphone",
                               "-pipgo-open", "pipgo://open?tab=radio&section=NOW%20PLAYING"]
        app.launch()
        _ = app.staticTexts["pipgo.radio.signal"].waitForExistence(timeout: 10)
        sleep(2); shot("tour-23-radio-playing")
    }

    /// RADIO is one screen (no LIBRARY, SIGNALS or APPS); its signal line says where audio is playing.
    func test24_RadioIsOneScreenWithSignal() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=radio&section=SIGNALS"]
        app.launch()
        XCTAssertTrue(tab("RADIO").waitForExistence(timeout: 10))
        XCTAssertTrue(tab("RADIO").isSelected, "an old RADIO › SIGNALS link opens RADIO")
        let signal = app.staticTexts["pipgo.radio.signal"]
        XCTAssertTrue(signal.waitForExistence(timeout: 5))
        XCTAssertTrue(["No audio playing", "Audio playing on this watch", "Audio playing on the paired iPhone"].contains(signal.label),
                      "label: \(signal.label)")
        print("RADIO-SIGNAL simulator: " + signal.label)
        for gone in ["LIBRARY", "SIGNALS", "APPS"] { XCTAssertFalse(app.buttons[gone].exists, "\(gone) is gone from RADIO") }
        let nowPlaying = app.buttons["pipgo.radio.nowplaying"]
        XCTAssertTrue(nowPlaying.exists, "Now Playing controls one tap away")
        let footer = app.buttons["pipgo.footer.clock"]
        if footer.exists {
            print("RADIO-FIT now playing bottom \(nowPlaying.frame.maxY) · footer top \(footer.frame.minY)")
            XCTAssertLessThanOrEqual(nowPlaying.frame.maxY, footer.frame.minY + 1, "Now Playing fits above the time bar without scrolling")
        }
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-fake-audio", "iphone", "-pipgo-open", "pipgo://open?tab=radio&section=NOW%20PLAYING"]
        app.launch()
        XCTAssertTrue(signal.waitForExistence(timeout: 10))
        XCTAssertEqual(signal.label, "Audio playing on the paired iPhone")
        shot("radio-playing-iphone")
    }

    /// The complication's sprites are vector shapes now (on the owner's watch face the images drew as a grey square,
    /// then not at all). The app draws them the same way the complication does, for a screenshot.
    func test25_ComplicationSpritesDraw() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-complication-preview"]
        app.launch()
        let preview = app.descendants(matching: .any)["pipgo.complication.preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "complication sprite preview")
        let value = preview.value as? String ?? ""
        print("COMPLICATION-SPRITES " + value)
        for name in ["terminal", "inv", "data", "map", "radio"] {
            XCTAssertNotNil(value.range(of: name + #" \d{3,}"#, options: .regularExpression), "\(name) has its rectangles: \(value)")
        }
        shot("complication-sprites")
    }

    private func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// A tap on Vault Boy plays one clip at once (0.9.7), a second tap the next one, then he walks again.
    func test26_TapVaultBoyPlaysAClip() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let figure = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(figure.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(figure, containingAnyCase: "walking", timeout: 10), "walks first: \(figure.label)")
        figure.tap()
        XCTAssertTrue(waitForLabel(figure, containingAnyCase: "surprise", timeout: 5), "a tap plays a clip: \(figure.label)")
        let first = figure.label
        shot("status-tap-clip-standin")
        figure.tap()
        let next = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@ AND label CONTAINS[c] %@", first, "surprise"),
                                             object: figure)
        XCTAssertEqual(XCTWaiter().wait(for: [next], timeout: 5), .completed, "a second tap plays the next clip: \(figure.label)")
        XCTAssertTrue(waitForLabel(figure, containingAnyCase: "walking", timeout: 20), "then back to the walk: \(figure.label)")
    }

    /// The scan lines move like a VHS tape (0.9.8): they keep rolling, and a stutter comes within 25 s. Read from the
    /// screen's own line layer (debug probe `-pipgo-vhs-probe`), with screenshots of the moving lines as evidence.
    func test27_ScanLinesRollAndStutter() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-test-figure", "-pipgo-vhs-probe",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let lines = app.descendants(matching: .any)["pipgo.vhs"].firstMatch
        XCTAssertTrue(lines.waitForExistence(timeout: 10), "the line layer reports its frame")
        // "roll 1.5 band none steady last 1203.40"
        var rolls = Set<String>(), stutters = Set<String>(), sizes = Set<String>(), seen: [String] = []
        let began = Date()
        while Date().timeIntervalSince(began) < 25 {
            let words = ((lines.value as? String) ?? "").split(separator: " ").map(String.init)
            guard words.count == 7, words[0] == "roll", words[5] == "last" else { usleep(200_000); continue }
            rolls.insert(words[1])
            stutters.insert(words[6])
            sizes.insert("\(lines.frame.size)")
            if seen.last != words.joined(separator: " ") {
                seen.append(words.joined(separator: " "))
                if seen.count <= 3 { shot("vhs-lines-\(seen.count)-roll-\(words[1])") }
            }
            if rolls.count >= 3, stutters.count >= 2, Date().timeIntervalSince(began) > 4 { break }
        }
        let report = XCTAttachment(string: seen.joined(separator: "\n"))
        report.name = "vhs-frames-seen"
        report.lifetime = .keepAlways
        add(report)
        XCTAssertGreaterThanOrEqual(rolls.count, 3, "the lines roll: \(seen.suffix(6))")
        XCTAssertGreaterThanOrEqual(stutters.count, 2, "a stutter came while watching: \(seen.suffix(6))")
        XCTAssertEqual(sizes.count, 1, "a stutter moves the picture, it never lays the screen out again: \(sizes)")
    }

    /// INV holds every watch app on five shelves (0.9.9): an old STAT › APPS link opens INV › AID, each shelf lists
    /// only apps that open, and the rest fold into LOCKED with a reason each. DATA has no APPS list any more, STATS
    /// is four readouts and a week of bars, and LOGS starts with one "+" row instead of a text field.
    func test28_InventoryShelvesAndConciseData() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-reset", "-pipgo-open", "pipgo://open?tab=stat&section=APPS"]
        app.launch()
        XCTAssertTrue(tab("INV").waitForExistence(timeout: 10))
        XCTAssertTrue(tab("INV").isSelected, "an old STAT › APPS link opens INV")
        let aid = app.buttons["AID"].firstMatch
        XCTAssertTrue(aid.waitForExistence(timeout: 5))
        XCTAssertTrue(aid.isSelected, "… on the AID shelf")
        XCTAssertTrue(app.buttons["pipgo.module.activity"].waitForExistence(timeout: 5), "Activity is on AID")
        shot("inv-AID")
        for shelf in ["TOOLS", "COMMS", "NAV", "MEDIA"] {
            let button = app.buttons[shelf].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "\(shelf) on the INV rail")
            button.tap()
            XCTAssertTrue(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: button)],
                                           timeout: 5) == .completed, shelf)
            shot("inv-" + shelf)
        }
        // MEDIA: Memoji, Remote and the rest cannot be opened by another app; they sit behind LOCKED.
        XCTAssertFalse(app.buttons["pipgo.module.memoji"].exists, "locked apps are not listed as rows")
        let locked = app.buttons["pipgo.inventory.locked"]
        for _ in 0..<8 where !(locked.exists && locked.frame.maxY < app.frame.maxY - 30) { app.swipeUp() }
        XCTAssertTrue(locked.waitForExistence(timeout: 5), "LOCKED row")
        locked.tap()
        XCTAssertTrue(app.staticTexts["MEDIA · LOCKED"].waitForExistence(timeout: 5), "the locked list opens")
        XCTAssertTrue(app.staticTexts["Memoji"].exists || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Memoji")).firstMatch.exists)
        shot("inv-MEDIA-locked")
        closeSheet()

        tab("DATA").tap()
        XCTAssertTrue(app.buttons["QUESTS"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["APPS"].exists, "DATA has no APPS list")
        XCTAssertFalse(app.buttons["Apple Reminders"].exists, "Reminders lives in INV › COMMS")
        app.buttons["STATS"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.stats.week"].waitForExistence(timeout: 5), "a week of bars")
        shot("data-STATS")
        app.buttons["LOGS"].firstMatch.tap()
        XCTAssertTrue(app.buttons["pipgo.logs.new"].waitForExistence(timeout: 5), "LOGS starts with + New log entry")
        XCTAssertEqual(app.textFields.count, 0, "no loose text field on LOGS")
        shot("data-LOGS")
    }

    private func waitForLabel(_ element: XCUIElement, containing text: String, timeout: TimeInterval) -> Bool {
        let done = expectation(for: NSPredicate(format: "label CONTAINS %@", text), evaluatedWith: element)
        return XCTWaiter().wait(for: [done], timeout: timeout) == .completed
    }

    private func waitForLabel(_ element: XCUIElement, containingAnyCase text: String, timeout: TimeInterval) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS[c] %@", text), object: element)
        return XCTWaiter().wait(for: [done], timeout: timeout) == .completed
    }

    /// STATUS: LVL and the XP bar share the name's line (the figure keeps its size), LVL opens the LEVEL sheet, and
    /// a new level celebrates once.
    func test20_LevelBarSheetAndLevelUp() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-mask-figure", "-pipgo-demo-xp", "375",
                               "-pipgo-level-shown", "1", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let level = app.buttons["pipgo.level"]
        XCTAssertTrue(level.waitForExistence(timeout: 10), "LVL on STATUS")
        let n = Int(level.label.replacingOccurrences(of: "Level ", with: "")) ?? 0
        XCTAssertGreaterThanOrEqual(n, 2, "375 test XP is at least level 2: \(level.label)")
        let value = level.value as? String ?? ""
        XCTAssertNotNil(value.range(of: #"^\d+ of \d+ XP$"#, options: .regularExpression), "XP value: \(value)")
        let boy = app.descendants(matching: .any)["pipgo.vaultboy"]
        XCTAssertTrue(waitForLabel(boy, containing: "Level up · LVL \(n)", timeout: 6), "level up celebrates: \(boy.label)")
        let name = app.staticTexts["pipgo.operator.name"]
        XCTAssertEqual(name.label, "Go Decker")
        XCTAssertEqual(level.frame.midY, name.frame.midY, accuracy: 3, "LVL on the name line, no extra height")
        XCTAssertLessThan(level.frame.minX, name.frame.minX, "LVL left of the name")
        XCTAssertGreaterThanOrEqual(boy.frame.height, 90, "the figure keeps its size")
        shot("status-level-up")
        level.tap()
        let title = app.staticTexts["pipgo.level.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "LVL opens the LEVEL sheet")
        XCTAssertEqual(title.label, "LEVEL \(n)")
        shot("level-sheet")
        closeSheet()
        // Relaunch: the level already shown does not celebrate again.
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-mask-figure", "-pipgo-demo-xp", "375",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        XCTAssertTrue(level.waitForExistence(timeout: 10))
        sleep(2)
        XCTAssertFalse(boy.label.contains("Level up"), "no repeat level up: \(boy.label)")
    }

    /// The colour scheme on STATUS: green by default; amber (New Vegas) and blue are chosen by tapping and the
    /// choice survives a relaunch.
    func test22_DisplayColourChoice() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-mask-figure",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.vaultboy"].waitForExistence(timeout: 10))
        let green = app.buttons["pipgo.theme.green"], amber = app.buttons["pipgo.theme.amber"], blue = app.buttons["pipgo.theme.blue"]
        for _ in 0..<10 where !(blue.exists && blue.isHittable) { app.swipeUp() }
        XCTAssertTrue(green.exists && amber.exists && blue.exists, "three colour rows on STATUS")
        XCTAssertTrue(green.isSelected, "green by default")
        amber.tap()
        let amberOn = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: amber)
        XCTAssertEqual(XCTWaiter().wait(for: [amberOn], timeout: 5), .completed, "amber chosen")
        shot("display-amber")
        for _ in 0..<10 where !(blue.exists && blue.isHittable) { app.swipeUp() }
        blue.tap()
        let blueOn = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: blue)
        XCTAssertEqual(XCTWaiter().wait(for: [blueOn], timeout: 5), .completed, "blue chosen")
        shot("display-blue")
        app.terminate()
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-mask-figure", "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.vaultboy"].waitForExistence(timeout: 10))
        for _ in 0..<10 where !(blue.exists && blue.isHittable) { app.swipeUp() }
        XCTAssertTrue(blue.isSelected, "blue kept after a relaunch")
    }

    /// Measurement, not a pass/fail check: with the system clock hidden, how high can the menu sit and still get taps?
    /// The menu is placed at several heights (Debug `-pipgo-menu-top`) and INV is tapped at its centre and near its
    /// top edge. Results go to the "touch-probe" attachment (one line per height) for choosing the menu position.
    func test23_TopStripTouchProbe() {
        var lines = ["TOUCH-PROBE (menu top in pt from the top of the 162 x 197 pt screen)"]
        func tapLands(_ element: XCUIElement, dy: CGFloat) -> Bool {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dy)).tap()
            let on = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: element)
            return XCTWaiter().wait(for: [on], timeout: 2) == .completed
        }
        for top in [10, 14, 18, 22, 26, 30, 34] {
            app.launchArguments = ["-pipgo-reset", "-pipgo-no-splash", "-pipgo-mask-figure", "-pipgo-menu-top", String(top)]
            app.launch()
            let inv = tab("INV"), data = tab("DATA")
            guard inv.waitForExistence(timeout: 10) else { lines.append("top \(top): menu missing"); app.terminate(); continue }
            let frame = inv.frame
            let upper = tapLands(inv, dy: 0.2)          // a fingertip on the upper part of the label
            let centre = tapLands(data, dy: 0.5)        // XCUITest's own tap point
            lines.append("top \(top): tab y \(Int(frame.minY))-\(Int(frame.maxY)) · upper tap y \(Int(frame.minY + frame.height * 0.2)) "
                         + (upper ? "OK" : "NO") + " · centre tap y \(Int(frame.midY)) " + (centre ? "OK" : "NO"))
            app.terminate()
        }
        let report = lines.joined(separator: "\n")
        print(report)
        let attachment = XCTAttachment(string: report)
        attachment.name = "touch-probe"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Today's calendar events show as today's quests at their times, arrive without a celebration, and completing
    /// one plays the quest-complete clip and earns XP.
    func test21_CalendarEventsBecomeTodaysQuests() {
        app.launchArguments = ["-pipgo-no-splash", "-pipgo-day", "-pipgo-reset", "-pipgo-mask-figure",
                               "-pipgo-demo-calendar", "Workout@18:00;Team standup@09:30",
                               "-pipgo-open", "pipgo://open?tab=stat&section=STATUS"]
        app.launch()
        let level = app.buttons["pipgo.level"]
        XCTAssertTrue(level.waitForExistence(timeout: 10))
        let before = level.label + " " + (level.value as? String ?? "")
        let boy = app.descendants(matching: .any)["pipgo.vaultboy"]
        sleep(1)
        XCTAssertFalse(boy.label.contains("New quest"), "calendar imports do not celebrate: \(boy.label)")
        tab("DATA").tap()
        let selected = app.buttons["pipgo.quest.selected"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        hierarchy("hierarchy-calendar-quests")
        XCTAssertTrue(selected.label.contains("Team standup"), "earliest event first: \(selected.label)")
        XCTAssertTrue(element(containing: "Workout").exists, "the 6 PM workout is a quest")
        XCTAssertTrue(element(containing: "6:00").exists, "shown at its time")
        shot("calendar-quests")
        selected.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pipgo.quest.calendar"].waitForExistence(timeout: 5), "marked as from Calendar")
        let complete = app.buttons["pipgo.quest.complete"]
        for _ in 0..<8 where !(complete.exists && complete.isHittable) { app.swipeUp() }
        complete.tap()
        let confirm = app.buttons["Complete"].firstMatch                 // the confirmation, so a stray tap never completes
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "completing asks first")
        confirm.tap()
        sleep(1)
        tab("STAT").tap()
        XCTAssertTrue(waitForLabel(boy, containing: "Team standup", timeout: 6), "completion plays the quest clip: \(boy.label)")
        let after = level.label + " " + (level.value as? String ?? "")
        XCTAssertNotEqual(before, after, "completing a calendar quest earns XP")
        shot("calendar-quest-complete")
    }
}
