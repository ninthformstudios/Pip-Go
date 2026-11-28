# PIP-GO 0.7

A Pip-Boy-style terminal for the 40 mm Apple Watch SE (2nd gen), watchOS 26.6.1. Personal, non-profit build.

**Install (Windows, no Mac, $0):** [Editions/SwiftUI/INSTALL-WINDOWS.md](Editions/SwiftUI/INSTALL-WINDOWS.md) with
`Testing/ci-evidence/apps/PIP-GO-health-unsigned.ipa` (fallback `PIP-GO-unsigned.ipa`). With a Mac: [INSTALL.md](Editions/SwiftUI/INSTALL.md).

**What's in it**
- Clock first; time visible on every screen. Five tabs (STAT, INV, DATA, MAP, RADIO) in #00E700 on #101710, touch and Crown, saved navigation, one-tap complication.
- STAT › STATUS: walking Vault Boy (owner frames) with "Go Decker" beneath; QUEST (owner clipboard sprite) opens the tracked quest, RINGS (owner's rocket rings, animated from their layers) opens today's Activity; time strip.
- Owner GIFs in `Design/SlotArt` (mapped by `slots.json`) play for rings, workouts, meditation, quests, SPECIAL stats, perks, achievements, calendar, map, radio, battery, night, power on/off, all 52 apps, and occasional wrist-raise surprises.
- DATA › QUESTS: selected quest with its clip beside the title and the objective below.

**Status and evidence:** [Testing/TEST_RESULTS.md](Testing/TEST_RESULTS.md), [Testing/ART_TRACE.md](Testing/ART_TRACE.md), `Testing/ci-evidence/`.
Jailbroken-watch theme: blocked (no host for S8 / watchOS 26.6.1) — [Editions/Jailbreak/README.md](Editions/Jailbreak/README.md).

[Project status](Documentation/PROJECT_STATUS.md) · [All 52 mappings](Documentation/APP_INTEGRATION_MATRIX.md) · [Test results](Testing/TEST_RESULTS.md) · [Build and Claude handoff](Handoff/CLAUDE_HANDOFF.md)

The preview has been exercised on Windows. Building, signing and validating the native application requires Xcode on a compatible Mac and device testing. The standard build uses public watchOS APIs and requires no paid media, hosted service or WeatherKit subscription.
