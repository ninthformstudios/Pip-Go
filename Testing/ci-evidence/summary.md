# PIP-GO watch evidence · 2026-11-26T01:25:09Z · commit de10098ae92b0c9a292e2ae1bc02f0a21a216c06
- Toolchain: Xcode 26.6 Build version 17F113 
- PASS · Swift package tests (PipGoCore, macOS host) (22s) · swift-test.log
    	 Executed 44 tests, with 0 failures (0 unexpected) in 0.019 (0.027) seconds
    ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
- PASS · XcodeGen default project (0s) · xcodegen.log
- PASS · Build PIP-GO (watchOS Simulator, unsigned) (21s) · build-sim.log
- PASS · Build PIP-GO (watchOS device arm64, Release, unsigned) (24s) · build-device.log
- PASS · XcodeGen health variant (0s) · xcodegen-health.log
- PASS · Build health variant (Simulator, unsigned) (17s) · build-health.log
- PASS · XcodeGen weather variant (0s) · xcodegen-weather.log
- PASS · Build weather variant (Simulator, unsigned) (15s) · build-weather.log
- PASS · Generate companion spec (1s) · companion-spec.log
- PASS · XcodeGen companion project (0s) · xcodegen-companion.log
- PASS · Build companion (iOS device + embedded watchOS app, Release, unsigned) (27s) · build-companion.log
- PASS · Check companion .ipa structure (0s) · check-ipa.log
    PASS single Payload app: ['PIP-GO.app']
    PASS iPhone bundle id com.ninthformstudios.pipgo
    PASS iPhone executable present
    PASS iPhone binary has arm64
    PASS Watch app embedded at PIP-GO.app/Watch/PIP-GO.app
    PASS watch bundle id com.ninthformstudios.pipgo.watchkitapp nested under com.ninthformstudios.pipgo
    PASS WKApplication = YES
    PASS WKWatchOnly absent (companion delivery)
    PASS WKCompanionAppBundleIdentifier = com.ninthformstudios.pipgo
    PASS WKRunsIndependentlyOfCompanionApp = YES
    PASS UIDeviceFamily = [4] (watch)
    PASS MinimumOSVersion 10.0 <= 26.6.1
    PASS watch binary archs ['arm64_32', 'arm64'] include arm64_32 (S8)
    PASS module-registry.json bundled
    PASS pipgo:// URL scheme registered
    PASS one complication extension: ['Payload/PIP-GO.app/Watch/PIP-GO.app/PlugIns/PIP-GOComplication.appex/Info.plist']
    PASS complication is a WidgetKit extension
    PASS complication id com.ninthformstudios.pipgo.watchkitapp.complication nested under com.ninthformstudios.pipgo.watchkitapp
    PASS complication binary includes arm64_32
    INFO code signatures present: 0 (0 expected for the unsigned build; the signing tool adds them)
    RESULT PASS
    sha256 5aab8baa2594ab357825fcc2994e4086741d390606a0dced636bd4cdcffd565b  ci-out/PIP-GO-unsigned.ipa
- PASS · module-registry.json bundled
    embedded: PIP-GOComplication.appex
- Simulator runtime: com.apple.CoreSimulator.SimRuntime.watchOS-26-5 · device type: com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-40mm-2nd-generation
- PASS · Install on SE 40mm simulator (4s) · install.log
- PASS · Cold launch (0s) · launch-1.log
    screenshot: screens/01-cold-launch.png
- FAIL(115) · simctl openurl pipgo://open?tab=inv&section=APPS (0s) · openurl-inv.log
- PASS · Launch with -pipgo-open pipgo://open?tab=inv&section=APPS (1s) · link-inv.log
    screenshot: screens/02-link-inv-APPS.png
- FAIL(115) · simctl openurl pipgo://open?tab=map&section=WORLD (0s) · openurl-map.log
- PASS · Launch with -pipgo-open pipgo://open?tab=map&section=WORLD (1s) · link-map.log
    screenshot: screens/02-link-map-WORLD.png
- FAIL(115) · simctl openurl pipgo://open?tab=radio&section=NOW%20PLAYING (0s) · openurl-radio.log
- PASS · Launch with -pipgo-open pipgo://open?tab=radio&section=NOW%20PLAYING (1s) · link-radio.log
    screenshot: screens/02-link-radio-NOWPLAYING.png
- FAIL(115) · simctl openurl pipgo://open?tab=data&section=LOGS (0s) · openurl-data.log
- PASS · Launch with -pipgo-open pipgo://open?tab=data&section=LOGS (0s) · link-data.log
    screenshot: screens/02-link-data-LOGS.png
- Left PIP-GO for: com.apple.NanoSettings
    screenshot: screens/03-other-app.png
- PASS · Return to PIP-GO (warm resume) (1s) · launch-2.log
    screenshot: screens/04-warm-resume.png
- PASS · Relaunch after terminate (0s) · launch-3.log
    screenshot: screens/05-cold-restore.png
- PASS · UI tests on SE 40mm simulator (90s) · uitest.log
    Test Case '-[PipGoUITests.PipGoUITests test1_ClockShowsCurrentTimeOnLaunch]' passed (6.690 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test2_TouchNavigatesAllFiveTabs]' passed (8.019 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test3_ClockShortcutOpensTab]' passed (5.144 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test4_DigitalCrownChangesTabsInTabMode]' passed (35.036 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test5_NavigationRestoresAfterTerminate]' passed (10.225 seconds).
    Test Case '-[PipGoUITests.PipGoUITests test6_ComplicationDeepLinkOpensTabAndSection]' passed (9.208 seconds).

Overall: PASS
