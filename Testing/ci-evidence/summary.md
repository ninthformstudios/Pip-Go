# PIP-GO watch evidence · 2026-11-26T03:01:51Z · commit 86d6ed8c8363e43f04b0be484ff7e1894e34f518
- Toolchain: Xcode 26.6 Build version 17F113 
- PASS · Swift package tests (PipGoCore, macOS host) (25s) · swift-test.log
    	 Executed 54 tests, with 0 failures (0 unexpected) in 0.024 (0.032) seconds
    ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
- PASS · Import owner slot art (0s) · slot-art.log
    import-slot-art: no slot images found
- PASS · XcodeGen default project (0s) · xcodegen.log
- PASS · Build PIP-GO (watchOS Simulator, unsigned) (27s) · build-sim.log
- PASS · Build PIP-GO (watchOS device arm64, Release, unsigned) (32s) · build-device.log
- PASS · XcodeGen health variant (0s) · xcodegen-health.log
- PASS · Build health variant (Simulator, unsigned) (22s) · build-health.log
- PASS · XcodeGen weather variant (0s) · xcodegen-weather.log
- PASS · Build weather variant (Simulator, unsigned) (20s) · build-weather.log
- PASS · Generate companion specs (0s) · companion-spec.log
- PASS · XcodeGen companion (default) (0s) · xcodegen-companion-default.log
- PASS · Build companion default (iOS device + embedded watchOS app, Release) (39s) · build-companion-default.log
- PASS · Check PIP-GO-unsigned.ipa structure (0s) · check-ipa-default.log
    sha256 f06536dfef7a684bf1bd46d400acb840238ba34ca04dfb948011e7e8291c22ab  ci-out/PIP-GO-unsigned.ipa
- PASS · XcodeGen companion (health) (0s) · xcodegen-companion-health.log
- PASS · Build companion health (iOS device + embedded watchOS app, Release) (36s) · build-companion-health.log
- PASS · Check PIP-GO-health-unsigned.ipa structure (0s) · check-ipa-health.log
    PASS HealthKit entitlement embedded in watch app
    sha256 d23bb8c399d8836e07de78cba21361d1c17ed3466ba398f5e3cf12677d4d7525  ci-out/PIP-GO-health-unsigned.ipa
- PASS · module-registry.json bundled
    embedded: PIP-GOComplication.appex
- Simulator runtime: com.apple.CoreSimulator.SimRuntime.watchOS-26-5 · device type: com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-40mm-2nd-generation
- PASS · Install on SE 40mm simulator (6s) · install.log
- PASS · Cold launch (2s) · launch-1.log
    screenshot: screens/01-cold-launch.png
- FAIL(115) · simctl openurl pipgo://open?tab=inv&section=APPS (0s) · openurl-inv.log
- PASS · Launch with -pipgo-open pipgo://open?tab=inv&section=APPS (0s) · link-inv.log
    screenshot: screens/02-link-inv-APPS.png
- FAIL(115) · simctl openurl pipgo://open?tab=map&section=WORLD (0s) · openurl-map.log
- PASS · Launch with -pipgo-open pipgo://open?tab=map&section=WORLD (0s) · link-map.log
    screenshot: screens/02-link-map-WORLD.png
- FAIL(115) · simctl openurl pipgo://open?tab=radio&section=NOW%20PLAYING (0s) · openurl-radio.log
- PASS · Launch with -pipgo-open pipgo://open?tab=radio&section=NOW%20PLAYING (0s) · link-radio.log
    screenshot: screens/02-link-radio-NOWPLAYING.png
- FAIL(115) · simctl openurl pipgo://open?tab=data&section=LOGS (0s) · openurl-data.log
- PASS · Launch with -pipgo-open pipgo://open?tab=data&section=LOGS (0s) · link-data.log
    screenshot: screens/02-link-data-LOGS.png
- Left PIP-GO for: com.apple.NanoSettings
    screenshot: screens/03-other-app.png
- PASS · Return to PIP-GO (warm resume) (0s) · launch-2.log
    screenshot: screens/04-warm-resume.png
- PASS · Relaunch after terminate (0s) · launch-3.log
    screenshot: screens/05-cold-restore.png
- PASS · UI tests on SE 40mm simulator (120s) · uitest.log
    Test Case '-[PipGoUITests.PipGoUITests test1_ClockShowsCurrentTimeOnLaunch]' passed (6.969 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test2_TouchNavigatesAllFiveTabs]' passed (8.977 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test3_ClockShortcutOpensTab]' passed (5.581 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test4_DigitalCrownChangesTabsInTabMode]' passed (41.249 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test5_NavigationRestoresAfterTerminate]' passed (10.509 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test6_ComplicationDeepLinkOpensTabAndSection]' passed (9.408 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test7_RingCelebrationShowsOnStatus]' passed (4.976 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test8_MeditationTimerByTouch]' passed (13.806 seconds).

Overall: PASS
