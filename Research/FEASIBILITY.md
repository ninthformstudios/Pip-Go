# PIP-GO feasibility assessment

Assessment date: **2026-11-22**

Budget constraint: **$0**

Target: **Apple Watch SE 2, 40 mm, watchOS 26.6.1**

## Executive conclusion

PIP-GO is feasible as a modular, Pip-Boy-inspired SwiftUI watchOS app with five tabs, accessible animation rules, state restoration, a browser prototype, and a lifecycle/frontmost diagnostic harness. It is not feasible through public APIs as a native watch-face replacement, an indefinitely frontmost app, or an Always On experience on Apple Watch SE 2.

The current Windows workspace can produce and validate source, tests, documentation, and the browser prototype. A qualifying Mac with Xcode and the physical watch remain mandatory for the actual watchOS build, signing, installation, and frontmost experiment.

## Scope matrix

| Capability | Feasibility | Confidence | Engineering consequence |
| --- | --- | --- | --- |
| Modular SwiftUI watchOS app | Feasible | High | Use a small app shell, shared theme/components, feature views, and testable policy models. |
| Five-tab PIP-GO UI | Feasible | High | Optimize hit regions and information density for 40 mm; tabs remain normal app navigation. |
| Pip-Boy visual styling | Feasible within accessibility/performance limits | High | Prefer vector SwiftUI shapes, restrained glow, strong contrast, and no licensed game assets. |
| Animation rules engine and unit tests | Feasible | High | Make policy a pure function of lifecycle/cadence/accessibility inputs; stop perpetual motion. |
| Restore last selected tab | Feasible | High | Persist compact state; describe it as restoration, not runtime persistence. |
| Frontmost test harness | Feasible as diagnostics | High | Log phase/timing and run the Return to Clock matrix; never promise the result in advance. |
| Remain visible indefinitely | Not feasible for a normal third-party app | High | System/user controls frontmost state; documented maximum is finite. |
| Always On on Apple Watch SE 2 | Not available | High | Screen turns off; do not design acceptance criteria around dimmed wrist-down content. |
| Native watch-face replacement | Not available through documented public APIs (inference) | Medium-high | Build an app; consider a WidgetKit complication as launcher/glance later. |
| Use extended runtime for themed persistence | Not legitimate | High | Do not add a false self-care, mindfulness, physical-therapy, or smart-alarm session. |
| Browser prototype | Feasible | High | Validate layout, content hierarchy, and pure policy logic, not watchOS lifecycle or performance. |
| Build/sign/install from Windows | Not feasible | High | Transfer to a qualifying Mac/Xcode lane. |
| Personal device test at $0 | Feasible with conditions | High | Free Personal Team requires a Mac/Xcode and expires/reprovisions every 7 days. |
| TestFlight/App Store distribution at $0 | Not feasible under normal membership terms | High | Exclude distribution from the current scope. |

## What “frontmost persistence” can honestly mean

For PIP-GO, frontmost persistence means measuring and optimizing the supported return experience:

- the wearer chooses an available Return to Clock setting;
- PIP-GO remains the most recently used app only as long as watchOS allows;
- the app stops expensive motion while inactive;
- a terminated app restores its last tab when relaunched; and
- the harness records what actually happened on the SE 2.

It does not mean firmware modification, suppressing the clock, bypassing the Digital Crown, or acquiring first-party app privileges.

## The Alarms comparison

The user-observed Alarms experiment is useful as a question generator: “Under which settings and states did a first-party app return after wrist raise?” It is not an entitlement specification for PIP-GO. Until the exact Alarms protocol and PIP-GO comparison are both executed and logged, parity remains **unknown**.

Even after a matching observation, the claim must stay narrow: the two apps behaved alike in that measured scenario. It would not prove indefinite behavior or native-face status.

## Cost plan

The $0 path can include:

- local source development and browser testing;
- Xcode and Swift tooling on an available compatible Mac;
- a free Apple developer account/Personal Team; and
- installation on the user's own paired devices.

The tradeoff is weekly reprovisioning/reinstallation and no TestFlight/App Store distribution. Borrowing or using an already-owned qualifying Mac preserves the $0 software/account budget; buying or renting Mac access is outside the stated budget.

## Gates before claiming completion

1. **Source gate:** repository contains consistently named PIP-GO targets, modular views, policy models, tests, and no private API or false background mode.
2. **Windows-verifiable gate:** cross-platform checks and browser prototype tests pass with recorded commands/results.
3. **Mac gate:** the named PIP-GO scheme builds and unit tests pass in Xcode against a documented destination.
4. **Device gate:** a signed build installs and launches on the 40 mm SE 2.
5. **Experiment gate:** the lifecycle/Return to Clock matrix is executed and its log is preserved.
6. **Claim gate:** the README and Claude handoff distinguish verified, observed, inferred, and still-unknown behavior.

Until gates 3–5 run, the honest status is: **implementation prepared; actual watchOS build and SE 2 behavior await Mac/Xcode/device verification**.

## References

See [SOURCES.md](SOURCES.md), [WATCHOS_RESTRICTIONS.md](WATCHOS_RESTRICTIONS.md), [BUILD_AND_SIGNING.md](BUILD_AND_SIGNING.md), and [DEVICE_EXPERIMENTS.md](DEVICE_EXPERIMENTS.md).
