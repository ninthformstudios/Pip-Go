# PIP-GO device experiments

Verified protocol date: **2026-11-22**

Target device: **Apple Watch SE 2, 40 mm, watchOS 26.6.1**

## Evidence labels

Every result must use one of these labels:

- **Observed:** directly seen and timestamped on the named device.
- **Documented:** stated by an Apple source in `SOURCES.md`.
- **Inferred:** reasoned from documented public APIs.
- **Unknown:** not yet run or not controlled well enough to interpret.

Do not merge labels. In particular, an observation from Apple's Alarms app is not documentation of a third-party entitlement.

## Experiment 0 — preserve the existing Alarms observation

The owner reported testing Apple Alarms with Return to Clock set to After 1 Hour. Alarms appeared again after about 30 seconds, several minutes, about one hour, and after dismissing Wallet. Pressing the Crown showed the watch face. Notification behavior was untested. Exact timestamps and repeat counts were not recorded.

Record:

- experiment date and local time;
- watch model and exact watchOS build;
- Alarms app state (list, active timer/alarm, ringing, snoozed, or other);
- Return to Clock default and per-app setting;
- how the app was opened;
- whether the wrist was lowered, the screen was covered, or the Crown was pressed;
- elapsed wrist-down time;
- what appeared at the next wrist raise; and
- whether the experiment was repeated with the same result.

Interpretation rule: the result describes **Apple's Alarms app under those conditions only**. It becomes a hypothesis for PIP-GO, never proof of parity.

## Experiment 1 — lifecycle event integrity

Purpose: validate that PIP-GO's harness sees transitions and restores state.

1. Launch PIP-GO and select each tab once.
2. Leave a non-default tab selected.
3. Lower and raise the wrist after 15 seconds.
4. Cover the display with a palm, then reopen PIP-GO.
5. Press the Digital Crown, then reopen PIP-GO.
6. Open another app, then reopen PIP-GO.
7. If practical, reboot the watch and reopen PIP-GO.

Pass criteria:

- lifecycle rows have monotonic timestamps and recognized phases;
- no unbounded duplicate-event flood occurs;
- the last selected tab restores after a fresh launch;
- animation reports static/non-live outside active state; and
- no step claims that state restoration kept the process alive.

## Experiment 2 — Return to Clock matrix

Purpose: measure system-controlled frontmost behavior rather than assuming it.

For each Return to Clock choice exposed by watchOS for PIP-GO, run the same sequence:

1. Set the choice in Watch Settings and record its exact label.
2. Launch PIP-GO from the app launcher.
3. Select the DATA or MAP tab so the result is visually unmistakable.
4. Lower the wrist without covering the display or pressing the Crown.
5. Raise after 15 seconds, 2 minutes, 10 minutes, and, if the setting permits, 60 minutes.
6. Record PIP-GO, clock face, launcher, or other result at each interval.
7. Repeat once after launching from a PIP-GO complication if one exists.

Reset/relaunch between intervals if necessary so one observation cannot affect the next.

Pass criteria: results and timestamps are captured. PIP-GO does not need to remain frontmost to “pass”; the purpose is to discover the actual boundary.

## Experiment 3 — explicit dismissal controls

With PIP-GO active, run separate trials for:

- pressing the Digital Crown;
- covering the display with the palm;
- opening a notification; and
- opening another app.

Raise the wrist again after 15 seconds and record the result. Apple documents these actions as capable of ending frontmost status; this experiment validates the behavior on this OS build.

## Experiment 4 — animation policy

Test at least these conditions:

| Condition | Expected PIP-GO policy |
| --- | --- |
| Active, Reduce Motion off | Brief purposeful motion allowed. |
| Active, Reduce Motion on | Static/fade/color alternatives; no sweep, scale, spin, or perpetual pulse. |
| Inactive/frontmost | Stable final frame; no free-running timer animation. |
| Relaunched after background | Correct restored tab; animation starts only after active. |

Because Apple Watch SE 2 has no Always On display, do not list a dimmed wrist-down screenshot as an SE 2 requirement. Test `isLuminanceReduced` with previews/simulator or a compatible Always On watch only if one is available.

## Experiment 5 — 40 mm usability

On the physical 40 mm watch:

- activate every tab with a deliberate tap;
- try the interface while walking slowly in a safe area;
- enable larger Dynamic Type sizes;
- enable VoiceOver and traverse the five tabs;
- confirm each tab has a distinct spoken label and selected state;
- check that content is not clipped by rounded edges; and
- confirm the browser prototype's visual density did not force sub-minimum watch controls.

Record failures by screen and control, not as a single “small text” note.

## Suggested harness row

Each diagnostic row should contain only compact, non-sensitive values:

```text
sequence | wall-clock timestamp | monotonic elapsed | event | scene phase |
selected tab | animation mode | reduce motion | luminance reduced | build ID
```

Keep the ring buffer bounded. A diagnostic harness that exhausts storage or causes high-frequency rendering would invalidate the experiment.

## Results table

Populate on the Mac/device lane; leave unknowns explicit.

| ID | Result | Evidence label | Notes/artifact |
| --- | --- | --- | --- |
| Alarms-0 | Owner-reported results above | Observed by owner | No controlled timestamp log. |
| PIP-GO-1 | Pending signed device build | Unknown | Lifecycle and restoration. |
| PIP-GO-2 | Pending signed device build | Unknown | Return to Clock matrix. |
| PIP-GO-3 | Pending signed device build | Unknown | Explicit dismissal. |
| PIP-GO-4 | Pending signed device build | Unknown | Animation/Reduce Motion. |
| PIP-GO-5 | Pending signed device build | Unknown | 40 mm usability. |
