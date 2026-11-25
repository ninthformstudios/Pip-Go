# PIP-GO watchOS restrictions

Verified: **2026-11-22**

## Product boundary

PIP-GO is a themed SwiftUI watchOS **app** inspired by a wrist computer. It is not firmware, a system modification, or a native watch-face replacement. It must operate entirely through Apple's public APIs and normal app lifecycle.

Apple documents public extension points for watchOS apps, WidgetKit complications, widgets, notifications, and configured Apple watch faces. It does not document a public API that lets a third-party app install or replace the system watch face. The “no native replacement” conclusion is therefore an **inference from the public API surface**, with medium-high confidence, rather than a quoted prohibition.

Engineering consequence: the closest supported experience is:

1. a normal full-screen PIP-GO app;
2. state restoration that returns to the last selected PIP-GO tab;
3. user-selected Return to Clock behavior; and
4. optionally, a future PIP-GO complication on an Apple-provided face that launches the app.

## Frontmost behavior is not persistence

When a wearer lowers their wrist, a normal watchOS app can become inactive while remaining the frontmost app. Apple states that the default period is about two minutes and that the wearer controls the Return to Clock setting. In watchOS 8 and later, the maximum documented frontmost period is one hour. Pressing the Digital Crown, covering the display, opening a notification, or choosing another app can cause an earlier transition.

PIP-GO therefore cannot guarantee that it will appear on every wrist raise. The app can:

- preserve the selected tab and compact UI state;
- record lifecycle transitions for an honest device experiment;
- stop expensive work when inactive/backgrounded; and
- explain the relevant Return to Clock setting to the tester.

PIP-GO cannot:

- set Return to Clock on the user's behalf;
- request the deprecated global timeout extension on modern watchOS;
- prevent the wearer or system from leaving the app; or
- describe a one-hour user setting as “always” or “permanent.”

Confidence: **high**, based on Apple's frontmost-state, lifecycle, and Always On documentation.

## Apple Watch SE 2 has no Always On display

Apple explicitly states that Always On is unavailable on Apple Watch SE. On the user's Apple Watch SE 2 40 mm, the screen turns off when the app becomes inactive; it cannot continue visibly presenting a dimmed PIP-GO interface while the wrist is down.

The source code may still respond to `isLuminanceReduced` so that PIP-GO behaves correctly on other supported watches. That portable code must not be marketed as an SE 2 Always On feature.

Confidence: **high**.

## Extended runtime is not a loophole

`WKExtendedRuntimeSession` is limited to real self-care, mindfulness, physical-therapy, and smart-alarm experiences. Apple says to choose a session type according to the app's intended purpose, not the runtime behavior a developer wants. Those sessions also have finite time limits and resource enforcement.

PIP-GO's themed interface is not one of those activities. The project must not add a false Background Modes declaration or start an extended session merely to stay active. A future feature may use an extended runtime session only if it actually implements and documents an eligible user activity, with separate review and tests.

Confidence: **high**.

## The Alarms observation is not a third-party entitlement

The project brief refers to an **observed Alarms experiment**. The repository available during this review contains no controlled event log with its exact settings, steps, elapsed time, or result, so the observation is not independently reproducible yet.

Keep these evidence categories separate:

- **Observed first-party behavior:** what Apple's Alarms app visibly did on the user's watch under the user's settings. Preserve it as a dated observation once its exact steps and timestamps are recorded.
- **Documented third-party behavior:** what Apple promises through public watchOS APIs and lifecycle documentation.
- **Assumption to test:** whether a normal third-party PIP-GO build behaves the same way under an equivalent Return to Clock setting.

Apple's own apps may integrate with system services or use privileges unavailable to third-party software. Even a repeatable Alarms result does not prove that PIP-GO can obtain identical persistence. `WKExtendedRuntimeSession` also has a documented smart-alarm category, but that does not authorize a non-alarm app to adopt the category.

Confidence in the separation rule: **high**. Confidence in PIP-GO matching the Alarms result: **unknown until a signed build is tested on the SE 2**.

## Lifecycle and state restoration

The system can suspend and later purge the app. PIP-GO should use SwiftUI's `scenePhase` to apply these rules:

| Phase | PIP-GO policy |
| --- | --- |
| Active | Permit short, purposeful animation and live UI updates. |
| Inactive | Pause timers and perpetual motion; show a stable final frame; record the transition. |
| Background | Persist the selected tab and small test-harness state; stop UI work; assume termination may follow. |

State restoration is not execution persistence. Saving a tab selection makes relaunch less disruptive, but does not keep code running.

## Animation policy

PIP-GO's animation rules engine should combine scene phase, `TimelineView` cadence, Reduce Motion, reduced luminance, and an in-app low-power/static override.

- Live cadence + active + Reduce Motion off: brief sweeps, value transitions, and restrained pulses are allowed.
- Seconds cadence: remove subsecond detail and continuous sweeps.
- Minutes cadence, inactive, or background: static presentation only.
- Reduce Motion on: avoid scaling, spinning, multi-axis, parallax, and ongoing motion; use color, opacity, labels, and haptics as alternatives.
- No animation may be the only carrier of status.

Confidence: **high**.

## 40 mm interaction constraints

The 40 mm SE layout is the primary constraint, not a scaled-down afterthought. Use safe-area-aware, resizable layouts and Dynamic Type. Interactive controls should normally provide a 44×44 pt hit region; Apple's documented minimum is 28×28 pt. The five-tab rail may use compact visible glyphs only if their actual hit regions remain usable and accessible.

Confidence: **high**.

## Primary references

See [SOURCES.md](SOURCES.md) for direct Apple URLs, claim mapping, and confidence levels.
