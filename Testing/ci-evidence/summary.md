# PIP-GO watch evidence · 2026-11-26T03:55:24Z · commit 630505996d0df88acf4a0d3927a09488242dc7a9
- Toolchain: Xcode 26.6 Build version 17F113 
- PASS · Swift package tests (PipGoCore, macOS host) (19s) · swift-test.log
    	 Executed 59 tests, with 0 failures (0 unexpected) in 0.019 (0.026) seconds
    ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
- PASS · Import owner slot art (23s) · slot-art.log
    IMPORTED activeMotion v0: 24 frame(s) @ 0.128s from EnduranceVault.gif (tinted)
    IMPORTED activeMotion v1: 24 frame(s) @ 0.225s from FeralStrengthGhoulFitnessWorkoutVaultboy.gif (tinted)
    IMPORTED allRingsClosed v0: 24 frame(s) @ 0.113s from CHampionTrophyVaultboy.gif (tinted)
    IMPORTED allRingsClosed v1: 24 frame(s) @ 0.104s from LuckyVaultboy.gif (tinted)
    IMPORTED celebration v0: 24 frame(s) @ 0.104s from LuckyVaultboy.gif (tinted)
    IMPORTED celebration v1: 24 frame(s) @ 0.113s from CHampionTrophyVaultboy.gif (tinted)
    IMPORTED clipboard v0: 24 frame(s) @ 0.113s from CalendarListofthingsVaultboy.gif (tinted)
    IMPORTED clipboard v1: 24 frame(s) @ 0.156s from SmartVaultboy.gif (tinted)
    IMPORTED cycling v0: 24 frame(s) @ 0.128s from EnduranceVault.gif (tinted)
    IMPORTED exerciseRingClosed v0: 24 frame(s) @ 0.128s from EnduranceVault.gif (tinted)
    IMPORTED idleRotation v0: 24 frame(s) @ 0.169s from CowboyVaultboy.gif (tinted)
    IMPORTED idleRotation v1: 24 frame(s) @ 0.250s from GhoulEcologyVaultBoyPRofessor.gif (tinted)
    IMPORTED idleRotation v2: 24 frame(s) @ 0.250s from MirelurkEcologyProfessorVaultBoy.gif (tinted)
    IMPORTED idleRotation v3: 24 frame(s) @ 0.150s from GHoulBoyVaultBoy.gif (tinted)
    IMPORTED lowBatteryWarning v0: 24 frame(s) @ 0.225s from GhoulBoyTransformVaultBoy.gif (tinted)
    IMPORTED lowBatteryWarning v1: 24 frame(s) @ 0.150s from GHoulBoyVaultBoy.gif (tinted)
    IMPORTED mapReading v0: 24 frame(s) @ 0.150s from MapsVaultboy.gif (tinted)
    IMPORTED medical v0: 24 frame(s) @ 0.344s from StageFrightVaultBoy.gif (tinted)
    IMPORTED meditating v0: 24 frame(s) @ 0.131s from RadiantGhoulMeditationVaultboy.gif (tinted)
    IMPORTED meditationComplete v0: 24 frame(s) @ 0.131s from RadiantGhoulMeditationVaultboy.gif (tinted)
    IMPORTED moveRingClosed v0: 24 frame(s) @ 0.104s from LuckyVaultboy.gif (tinted)
    IMPORTED moveRingClosed v1: 24 frame(s) @ 0.225s from FeralStrengthGhoulFitnessWorkoutVaultboy.gif (tinted)
    IMPORTED powerOff v0: 24 frame(s) @ 0.246s from Comeflywithmemoonvaultboy.gif (tinted)
    IMPORTED powerOn v0: 24 frame(s) @ 0.113s from Enclavestartinglogoanimation.gif (tinted)
    IMPORTED powerOn v1: 24 frame(s) @ 0.225s from EnclavePowersuitboy.gif (tinted)
    IMPORTED radioTuning v0: 24 frame(s) @ 0.129s from NewsAlertVaultboy.gif (tinted)
    IMPORTED resting v0: 24 frame(s) @ 0.075s from SubDermalArmorImperviousVautboy.gif (tinted)
    IMPORTED running v0: 24 frame(s) @ 0.128s from EnduranceVault.gif (tinted)
    IMPORTED sleeping v0: 24 frame(s) @ 0.246s from Comeflywithmemoonvaultboy.gif (tinted)
    IMPORTED standReminder v0: 24 frame(s) @ 0.078s from MorningRiserVaultboy.gif (tinted)
    IMPORTED standRingClosed v0: 24 frame(s) @ 0.078s from MorningRiserVaultboy.gif (tinted)
    IMPORTED strengthTraining v0: 24 frame(s) @ 0.225s from FeralStrengthGhoulFitnessWorkoutVaultboy.gif (tinted)
    manifest: 22 slot(s), 32 variant(s)
- PASS · XcodeGen default project (0s) · xcodegen.log
- PASS · Build PIP-GO (watchOS Simulator, unsigned) (24s) · build-sim.log
- PASS · Build PIP-GO (watchOS device arm64, Release, unsigned) (26s) · build-device.log
- PASS · XcodeGen health variant (0s) · xcodegen-health.log
- PASS · Build health variant (Simulator, unsigned) (18s) · build-health.log
- PASS · XcodeGen weather variant (0s) · xcodegen-weather.log
- PASS · Build weather variant (Simulator, unsigned) (18s) · build-weather.log
- PASS · Generate companion specs (0s) · companion-spec.log
- PASS · XcodeGen companion (default) (1s) · xcodegen-companion-default.log
- PASS · Build companion default (iOS device + embedded watchOS app, Release) (30s) · build-companion-default.log
- PASS · Check PIP-GO-unsigned.ipa structure (0s) · check-ipa-default.log
    sha256 28027d92f9d7a7b8fd01b386fce9ba8d1b6c76a7f0d57e33c79f25ce32dd9d49  ci-out/PIP-GO-unsigned.ipa
- PASS · XcodeGen companion (health) (0s) · xcodegen-companion-health.log
- PASS · Build companion health (iOS device + embedded watchOS app, Release) (28s) · build-companion-health.log
- PASS · Check PIP-GO-health-unsigned.ipa structure (0s) · check-ipa-health.log
    PASS HealthKit entitlement embedded in watch app
    sha256 bbaf883a5aa9d147014d4d926ff0cbf6bb47206ac9cf12b5d3abf28b8c77a52d  ci-out/PIP-GO-health-unsigned.ipa
- PASS · module-registry.json bundled
    embedded: PIP-GOComplication.appex
- Simulator runtime: com.apple.CoreSimulator.SimRuntime.watchOS-26-5 · device type: com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-40mm-2nd-generation
- PASS · Install on SE 40mm simulator (4s) · install.log
- PASS · Cold launch (1s) · launch-1.log
    screenshot: screens/01-cold-launch.png
- FAIL(115) · simctl openurl pipgo://open?tab=inv&section=APPS (1s) · openurl-inv.log
- PASS · Launch with -pipgo-open pipgo://open?tab=inv&section=APPS (0s) · link-inv.log
    screenshot: screens/02-link-inv-APPS.png
- FAIL(115) · simctl openurl pipgo://open?tab=map&section=WORLD (0s) · openurl-map.log
- PASS · Launch with -pipgo-open pipgo://open?tab=map&section=WORLD (0s) · link-map.log
    screenshot: screens/02-link-map-WORLD.png
- FAIL(115) · simctl openurl pipgo://open?tab=radio&section=NOW%20PLAYING (0s) · openurl-radio.log
- PASS · Launch with -pipgo-open pipgo://open?tab=radio&section=NOW%20PLAYING (0s) · link-radio.log
    screenshot: screens/02-link-radio-NOWPLAYING.png
- FAIL(115) · simctl openurl pipgo://open?tab=data&section=LOGS (1s) · openurl-data.log
- PASS · Launch with -pipgo-open pipgo://open?tab=data&section=LOGS (0s) · link-data.log
    screenshot: screens/02-link-data-LOGS.png
- Left PIP-GO for: com.apple.NanoSettings
    screenshot: screens/03-other-app.png
- PASS · Return to PIP-GO (warm resume) (0s) · launch-2.log
    screenshot: screens/04-warm-resume.png
- PASS · Relaunch after terminate (0s) · launch-3.log
    screenshot: screens/05-cold-restore.png
- PASS · UI tests on SE 40mm simulator (117s) · uitest.log
    Test Case '-[PipGoUITests.PipGoUITests test1_ClockShowsCurrentTimeOnLaunch]' passed (6.926 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test2_TouchNavigatesAllFiveTabs]' passed (7.726 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test3_ClockShortcutOpensTab]' passed (5.090 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test4_DigitalCrownChangesTabsInTabMode]' passed (35.096 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test5_NavigationRestoresAfterTerminate]' passed (10.074 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test6_ComplicationDeepLinkOpensTabAndSection]' passed (9.169 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test7_RingCelebrationShowsOnStatus]' passed (4.872 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test8_MeditationTimerByTouch]' passed (13.696 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test9_PowerOnSplashPlaysAndCanBeSkipped]' passed (6.391 seconds).

Overall: PASS
