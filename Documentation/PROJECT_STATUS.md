# PIP-GO 0.4.1 · personal build

## Audit before implementation

The 0.3.1 workspace contained one independent watch app target (watchOS 10 minimum), shared Swift models and XCTest cases, XcodeGen configuration, two browser entry points and a private reference library. The owner’s 40 mm SE 2 is the target. The installed OS is reported as 26.6.1. Version and hardware have not been read from the device. Initial verification passed 18 Node tests on Windows. Swift and Xcode were absent.

The existing clock, journal, local app names, motion rules, pedometer, EventKit agenda, MapKit destination search, local radio audio and lifecycle checkpoints were retained. Gaps at the start included the capability registry, countdown, calculator, time zones, recordings, contacts and distributable artwork. The active implementation uses the modular views in Apps/PipGoWatch/Views. Earlier experimental PipGo*View mockups stay excluded in project.yml.

## Current implementation

The single watch application now shares its 52-entry catalog with the browser. Seven entries implement local or public-framework features directly, 23 offer a partial integration and 22 describe a hardware limitation or an integration absent from this build. No external handoff has passed the physical watch test. These counts describe the source implementation. The [matrix](APP_INTEGRATION_MATRIX.md) gives the exact scope of each entry.

Standard builds include arithmetic, stopwatch, countdown, time zones, app-local notes and voice recordings, authorized contact names, schedule and reminders, MapKit, compass, step count, system playback controls, photo selection, Shortcuts and user-confirmed communication actions. Optional configurations add selected Health samples or WeatherKit. Selecting a catalog entry alone does not request private data.

The first launch opens the in-app clock. Vault Boy walks by default in STAT → STATUS. This personal build restores the eight walk frames and four jump-rope frames from the 0.3.1 handoff. Testing used the 324 × 394 browser viewport. The native build, signing, system dialogs and physical hardware remain pending. See [test results](../Testing/TEST_RESULTS.md) and [the Claude handoff](../Handoff/CLAUDE_HANDOFF.md).
