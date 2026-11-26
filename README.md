# PIP-GO

**0.5.0 editions**
- **SwiftUI (installable):** `Apps/PipGoWatch` with the complication in `Apps/PipGoComplication`. To install without a Mac, use [INSTALL-WINDOWS.md](Editions/SwiftUI/INSTALL-WINDOWS.md) with `Testing/ci-evidence/apps/PIP-GO-unsigned.ipa`. With a Mac, use [INSTALL.md](Editions/SwiftUI/INSTALL.md).
- **Jailbroken-watch theme (blocked: no host for S8 / watchOS 26.6.1):** [Editions/Jailbreak/README.md](Editions/Jailbreak/README.md).
- **Native build and simulator evidence:** [Testing/TEST_RESULTS.md](Testing/TEST_RESULTS.md) and `Testing/ci-evidence/`.

A Pip-Boy-inspired personal terminal for the 40 mm Apple Watch SE 2. PIP-GO 0.4.1 includes an in-app clock, five tabs, a catalog mapping 52 selected Apple Watch apps, and Vault Boy as the animated STATUS character. The catalog records what each integration can do.

Open **PIP-GO Preview.html** on this computer for the offline demo. Select **Enter terminal → STAT → STATUS** to see Vault Boy walking. Under **Activity tools**, enable **Jump-rope timer** and start it to change his animation. [View the walking loop](<Vault Boy Preview.gif>). Other tabs have a **Modules** list. The native app uses **APPS** in its section rail. Your own app-name directory is available from INV.

[Project status](Documentation/PROJECT_STATUS.md) · [All 52 mappings](Documentation/APP_INTEGRATION_MATRIX.md) · [Test results](Testing/TEST_RESULTS.md) · [Build and Claude handoff](Handoff/CLAUDE_HANDOFF.md)

The preview has been exercised on Windows. Building, signing and validating the native application requires Xcode on a compatible Mac and device testing. The standard build uses public watchOS APIs and requires no paid media, hosted service or WeatherKit subscription.
