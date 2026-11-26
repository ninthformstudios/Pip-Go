# PIP-GO watch evidence · 2026-11-26T04:06:18Z · commit 65d0baf73ba6b31a93f63990ffe6c21516c33f07
- Toolchain: Xcode 26.6 Build version 17F113 
- PASS · Swift package tests (PipGoCore, macOS host) (25s) · swift-test.log
    	 Executed 59 tests, with 0 failures (0 unexpected) in 0.020 (0.027) seconds
    ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
- PASS · Import owner slot art (62s) · slot-art.log
    IMPORTED EnduranceVault.gif: 96 frame(s) @ 0.040s (tinted)
    IMPORTED FeralStrengthGhoulFitnessWorkoutVaultboy.gif: 96 frame(s) @ 0.056s (tinted)
    SLOT activeMotion: EnduranceVault.gif | FeralStrengthGhoulFitnessWorkoutVaultboy.gif
    IMPORTED CHampionTrophyVaultboy.gif: 90 frame(s) @ 0.040s (tinted)
    IMPORTED LuckyVaultboy.gif: 83 frame(s) @ 0.040s (tinted)
    SLOT allRingsClosed: CHampionTrophyVaultboy.gif | LuckyVaultboy.gif
    SLOT celebration: LuckyVaultboy.gif | CHampionTrophyVaultboy.gif
    IMPORTED CalendarListofthingsVaultboy.gif: 90 frame(s) @ 0.040s (tinted)
    IMPORTED SmartVaultboy.gif: 96 frame(s) @ 0.040s (tinted)
    SLOT clipboard: CalendarListofthingsVaultboy.gif | SmartVaultboy.gif
    SLOT cycling: EnduranceVault.gif
    SLOT exerciseRingClosed: EnduranceVault.gif
    IMPORTED CowboyVaultboy.gif: 96 frame(s) @ 0.042s (tinted)
    IMPORTED GhoulEcologyVaultBoyPRofessor.gif: 96 frame(s) @ 0.062s (tinted)
    IMPORTED MirelurkEcologyProfessorVaultBoy.gif: 96 frame(s) @ 0.062s (tinted)
    IMPORTED GHoulBoyVaultBoy.gif: 96 frame(s) @ 0.040s (tinted)
    SLOT idleRotation: CowboyVaultboy.gif | GhoulEcologyVaultBoyPRofessor.gif | MirelurkEcologyProfessorVaultBoy.gif | GHoulBoyVaultBoy.gif
    IMPORTED GhoulBoyTransformVaultBoy.gif: 96 frame(s) @ 0.056s (tinted)
    SLOT lowBatteryWarning: GhoulBoyTransformVaultBoy.gif | GHoulBoyVaultBoy.gif
    IMPORTED MapsVaultboy.gif: 96 frame(s) @ 0.040s (tinted)
    SLOT mapReading: MapsVaultboy.gif
    IMPORTED StageFrightVaultBoy.gif: 96 frame(s) @ 0.086s (tinted)
    SLOT medical: StageFrightVaultBoy.gif
    IMPORTED RadiantGhoulMeditationVaultboy.gif: 96 frame(s) @ 0.040s (tinted)
    SLOT meditating: RadiantGhoulMeditationVaultboy.gif
    SLOT meditationComplete: RadiantGhoulMeditationVaultboy.gif
    SLOT moveRingClosed: LuckyVaultboy.gif | FeralStrengthGhoulFitnessWorkoutVaultboy.gif
    IMPORTED Comeflywithmemoonvaultboy.gif: 96 frame(s) @ 0.062s (tinted)
    SLOT powerOff: Comeflywithmemoonvaultboy.gif
    IMPORTED Enclavestartinglogoanimation.gif: 90 frame(s) @ 0.040s (tinted)
    IMPORTED EnclavePowersuitboy.gif: 96 frame(s) @ 0.056s (tinted)
    SLOT powerOn: Enclavestartinglogoanimation.gif | EnclavePowersuitboy.gif
    IMPORTED NewsAlertVaultboy.gif: 96 frame(s) @ 0.040s (tinted)
    SLOT radioTuning: NewsAlertVaultboy.gif
    IMPORTED SubDermalArmorImperviousVautboy.gif: 60 frame(s) @ 0.040s (tinted)
    SLOT resting: SubDermalArmorImperviousVautboy.gif
    SLOT running: EnduranceVault.gif
    SLOT sleeping: Comeflywithmemoonvaultboy.gif
    IMPORTED MorningRiserVaultboy.gif: 47 frame(s) @ 0.040s (tinted)
    SLOT standReminder: MorningRiserVaultboy.gif
    SLOT standRingClosed: MorningRiserVaultboy.gif
    SLOT strengthTraining: FeralStrengthGhoulFitnessWorkoutVaultboy.gif
    frames: 1804 images, 35.8 MB before asset compilation
    manifest: 22 slot(s), 32 variant(s)
- PASS · XcodeGen default project (0s) · xcodegen.log
- PASS · Build PIP-GO (watchOS Simulator, unsigned) (33s) · build-sim.log
- PASS · Build PIP-GO (watchOS device arm64, Release, unsigned) (31s) · build-device.log
- PASS · XcodeGen health variant (0s) · xcodegen-health.log
- PASS · Build health variant (Simulator, unsigned) (26s) · build-health.log
- PASS · XcodeGen weather variant (0s) · xcodegen-weather.log
- PASS · Build weather variant (Simulator, unsigned) (28s) · build-weather.log
- PASS · Generate companion specs (1s) · companion-spec.log
- PASS · XcodeGen companion (default) (0s) · xcodegen-companion-default.log
- PASS · Build companion default (iOS device + embedded watchOS app, Release) (39s) · build-companion-default.log
- PASS · Check PIP-GO-unsigned.ipa structure (0s) · check-ipa-default.log
    sha256 cb7959608d95e91f6d4214f2277486dac46fea2bc6b3080576c71ee0c6e9705e  ci-out/PIP-GO-unsigned.ipa
    size PIP-GO-unsigned.ipa:  25M · watch app  32M
- PASS · XcodeGen companion (health) (0s) · xcodegen-companion-health.log
- PASS · Build companion health (iOS device + embedded watchOS app, Release) (33s) · build-companion-health.log
- PASS · Check PIP-GO-health-unsigned.ipa structure (0s) · check-ipa-health.log
    PASS HealthKit entitlement embedded in watch app
    sha256 d5a567e36d81a2fe9f895c0d3fa93c08d988f1b8d8c49b60ffe44db87904772c  ci-out/PIP-GO-health-unsigned.ipa
    size PIP-GO-health-unsigned.ipa:  25M · watch app  32M
- PASS · module-registry.json bundled
    embedded: PIP-GOComplication.appex
- Simulator runtime: com.apple.CoreSimulator.SimRuntime.watchOS-26-5 · device type: com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-40mm-2nd-generation
- PASS · Install on SE 40mm simulator (5s) · install.log
- PASS · Cold launch (1s) · launch-1.log
    screenshot: screens/01-cold-launch.png
- FAIL(115) · simctl openurl pipgo://open?tab=inv&section=APPS (0s) · openurl-inv.log
- PASS · Launch with -pipgo-open pipgo://open?tab=inv&section=APPS (0s) · link-inv.log
    screenshot: screens/02-link-inv-APPS.png
- FAIL(115) · simctl openurl pipgo://open?tab=map&section=WORLD (0s) · openurl-map.log
- PASS · Launch with -pipgo-open pipgo://open?tab=map&section=WORLD (0s) · link-map.log
    screenshot: screens/02-link-map-WORLD.png
- FAIL(115) · simctl openurl pipgo://open?tab=radio&section=NOW%20PLAYING (1s) · openurl-radio.log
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
- PASS · UI tests on SE 40mm simulator (129s) · uitest.log
    Test Case '-[PipGoUITests.PipGoUITests test1_ClockShowsCurrentTimeOnLaunch]' passed (6.872 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test2_TouchNavigatesAllFiveTabs]' passed (7.978 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test3_ClockShortcutOpensTab]' passed (5.146 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test4_DigitalCrownChangesTabsInTabMode]' passed (41.181 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test5_NavigationRestoresAfterTerminate]' passed (10.001 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test6_ComplicationDeepLinkOpensTabAndSection]' passed (9.151 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test7_RingCelebrationShowsOnStatus]' passed (4.985 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test8_MeditationTimerByTouch]' passed (13.430 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test9_PowerOnSplashPlaysAndCanBeSkipped]' passed (5.990 seconds).

Overall: PASS
