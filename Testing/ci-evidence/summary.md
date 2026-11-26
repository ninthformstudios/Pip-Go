# PIP-GO watch evidence · 2026-11-26T02:55:49Z · commit d48a27d05c3f2390c6252f3fa631f515e34a3f84
- Toolchain: Xcode 26.6 Build version 17F113 
- PASS · Swift package tests (PipGoCore, macOS host) (19s) · swift-test.log
    	 Executed 54 tests, with 0 failures (0 unexpected) in 0.019 (0.025) seconds
    ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
- PASS · XcodeGen default project (0s) · xcodegen.log
- PASS · Build PIP-GO (watchOS Simulator, unsigned) (23s) · build-sim.log
- PASS · Build PIP-GO (watchOS device arm64, Release, unsigned) (24s) · build-device.log
- PASS · XcodeGen health variant (0s) · xcodegen-health.log
- PASS · Build health variant (Simulator, unsigned) (16s) · build-health.log
- PASS · XcodeGen weather variant (0s) · xcodegen-weather.log
- PASS · Build weather variant (Simulator, unsigned) (16s) · build-weather.log
- PASS · Generate companion specs (1s) · companion-spec.log
- PASS · XcodeGen companion (default) (0s) · xcodegen-companion-default.log
- PASS · Build companion default (iOS device + embedded watchOS app, Release) (27s) · build-companion-default.log
- PASS · Check PIP-GO-unsigned.ipa structure (0s) · check-ipa-default.log
    sha256 6d62af6c3625c42b22cb925efcf232283e4f09837c35fe57f3f7a846e9d7518c  ci-out/PIP-GO-unsigned.ipa
- PASS · XcodeGen companion (health) (0s) · xcodegen-companion-health.log
- PASS · Build companion health (iOS device + embedded watchOS app, Release) (25s) · build-companion-health.log
- PASS · Check PIP-GO-health-unsigned.ipa structure (0s) · check-ipa-health.log
    PASS HealthKit entitlement embedded in watch app
    sha256 eae1da411b868855e56a4b83bb5dd9a02f0866e913db5b274d112e5715d8bb9e  ci-out/PIP-GO-health-unsigned.ipa
- PASS · module-registry.json bundled
    embedded: PIP-GOComplication.appex
- Simulator runtime: com.apple.CoreSimulator.SimRuntime.watchOS-26-5 · device type: com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-40mm-2nd-generation
- PASS · Install on SE 40mm simulator (4s) · install.log
- PASS · Cold launch (0s) · launch-1.log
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
