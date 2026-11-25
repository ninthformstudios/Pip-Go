# PIP-GO watch evidence · 2026-11-25T22:31:36Z · commit 4e9c242d684d189c3f0d83e84b8c6510601818b5
- Toolchain: Xcode 26.6 Build version 17F113 
- PASS · Swift package tests (PipGoCore, macOS host) (22s) · swift-test.log
    	 Executed 44 tests, with 0 failures (0 unexpected) in 0.018 (0.025) seconds
    ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
- PASS · XcodeGen default project (0s) · xcodegen.log
- PASS · Build PIP-GO (watchOS Simulator, unsigned) (20s) · build-sim.log
- PASS · Build PIP-GO (watchOS device arm64, Release, unsigned) (23s) · build-device.log
- PASS · XcodeGen health variant (0s) · xcodegen-health.log
- PASS · Build health variant (Simulator, unsigned) (16s) · build-health.log
- PASS · XcodeGen weather variant (0s) · xcodegen-weather.log
- PASS · Build weather variant (Simulator, unsigned) (15s) · build-weather.log
- PASS · module-registry.json bundled
    embedded: PIP-GOComplication.appex
- Simulator runtime: com.apple.CoreSimulator.SimRuntime.watchOS-26-5 · device type: com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-40mm-2nd-generation
- PASS · Install on SE 40mm simulator (4s) · install.log
- PASS · Cold launch (1s) · launch-1.log
    screenshot: screens/01-cold-launch.png
- FAIL(115) · Open pipgo://open?tab=stat&section=STATUS (0s) · openurl-stat.log
    screenshot: screens/02-link-stat-STATUS.png
- FAIL(115) · Open pipgo://open?tab=inv&section=APPS (0s) · openurl-inv.log
    screenshot: screens/02-link-inv-APPS.png
- FAIL(115) · Open pipgo://open?tab=data&section=QUESTS (0s) · openurl-data.log
    screenshot: screens/02-link-data-QUESTS.png
- FAIL(115) · Open pipgo://open?tab=map&section=WORLD (1s) · openurl-map.log
    screenshot: screens/02-link-map-WORLD.png
- FAIL(115) · Open pipgo://open?tab=radio&section=NOW%20PLAYING (0s) · openurl-radio.log
    screenshot: screens/02-link-radio-NOWPLAYING.png
- FAIL(115) · Open pipgo://open?tab=data&section=LOGS (0s) · openurl-data.log
    screenshot: screens/02-link-data-LOGS.png
- Left PIP-GO for: com.apple.NanoSettings
    screenshot: screens/03-other-app.png
- PASS · Return to PIP-GO (warm resume) (1s) · launch-2.log
    screenshot: screens/04-warm-resume.png
- PASS · Relaunch after terminate (0s) · launch-3.log
    screenshot: screens/05-cold-restore.png
- PASS · UI tests on SE 40mm simulator (84s) · uitest.log
    Test Case '-[PipGoUITests.PipGoUITests test1_ClockShowsCurrentTimeOnLaunch]' passed (6.655 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test2_TouchNavigatesAllFiveTabs]' passed (12.355 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test3_ClockShortcutOpensTab]' passed (5.332 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test4_DigitalCrownChangesTabsInTabMode]' passed (35.197 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test5_NavigationRestoresAfterTerminate]' passed (10.190 seconds).

Overall: PASS
