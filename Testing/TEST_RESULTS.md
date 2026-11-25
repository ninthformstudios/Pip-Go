# Verification record · PIP-GO

## 0.4.1 personal build

All 22 Node tests passed. Reference hashes match the archived Vault Boy frames, and each native image matches the corresponding browser image. In both the offline HTML file and served preview, Edge displayed all eight walk frames and all four rope frames, verified the displayed image bytes, exercised Reduce Motion and opened all 52 catalog entries. The exported GIF has eight frames. Native build and physical-watch acceptance require Xcode and the owner’s SE 2.

## 0.4.0 baseline

Run on Windows, 24 November 2026. Target device supplied by the owner: Apple Watch SE 2, 40 mm, reported watchOS 26.6.1. No paired watch or Apple SDK was exercised.

| Check | Actual result |
|---|---|
| Baseline before implementation | 18 JavaScript unit tests passed. |
| Current model and registry tests | `node tools/verify.mjs` passed 22 tests. Includes the 52 expected app names in the right tabs, metadata shape, unsupported hardware, arithmetic, navigation, lifecycle and recurring tasks. |
| Art resources | The same verifier checked 8 distinct walk frames and 4 distinct rope frames byte-for-byte against the native image sets. The offline exporter checked the 8-frame scout GIF. |
| Standalone Edge interaction | `node tools/test-offline-preview.cjs` passed at 324 × 394. A fresh session opened the clock and matched browser time, entered the terminal and opened every one of the 52 mapped app details. Verified calculator result, persisted countdown deadline and time zone, owner directory edits, animation frame changes, Reduce Motion, recurrence, note persistence, local audio and Apple Maps search URL. No external HTTP requests during the offline pass. Captured 22 PNGs. |
| Served Edge interaction | `node tools/test-offline-preview.cjs --served` passed the same interaction suite using the local server and shared registry URL. |
| Swift syntax only | Tree-sitter Swift parsed 54 source and test files under Apps, Sources and Tests without grammar errors. This checks syntax only. No type check, framework link or native test execution is implied. |
| Native configuration checks | Both optional entitlement files parsed as property lists. The default spec includes microphone, motion, contacts, EventKit and location purpose strings. The registry contains exactly 52 matrix entries. |
| Swift tests, watchOS build and install | Pending. No Swift compiler, Xcode, watchOS SDK, simulator or connected SE 2 was available in this environment. Native tests have been added for the real registry, build capability gates, SE 2 exclusions, recipient URL validation, arithmetic, stopwatch restoration, countdown and time zones. |
| Physical permission and system flows | Pending for Health, Weather, EventKit, photo selection, contacts, microphone, Maps directions, call/SMS confirmation, audio routing, notification delivery and wrist-raise behavior. Browser results do not qualify these handoffs. |

## Next verification gate

Run the simulator script in [the handoff](../Handoff/CLAUDE_HANDOFF.md), retain the first build/test failure if any, and verify the default and optional configurations individually. Then record exact model, software and build in [device acceptance](../Tests/Manual/DEVICE_ACCEPTANCE.md). Include permission granted, denied, unavailable hardware, no samples, interruption and relaunch outcomes. Use the separate [frontmost experiment](../Research/Experiment_001_Return_To_Clock.md) for first-visible-screen observations.
