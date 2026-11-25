# PIP-GO Frontmost Persistence Test

Status: **not run on PIP-GO**

Target: Apple Watch SE (2nd generation), 40 mm, watchOS 26.6.1.

This is a behavioral experiment, not a promise that PIP-GO can replace the system watch face. Apple controls frontmost duration and the Digital Crown button.

## Preconditions

1. Build, sign, and install PIP-GO from Xcode on a compatible Mac.
2. On the watch, open **Settings → General → Return to Clock → PIP-GO** and select **After 1 Hour** if that option is offered.
3. Disable Low Power Mode for the baseline run and record the battery percentage.
4. Open PIP-GO's waveform diagnostics button and verify a new `launched` or `becameActive` record appears.
5. Test one variable at a time. Do not infer a result from the previous Apple Alarms experiment.

## Matrix

| Case | Action after opening PIP-GO | Expected measurement | Result |
|---|---|---|---|
| A | Lower wrist for about 30 seconds; raise wrist | Note whether PIP-GO or the clock appears | Not run |
| B | Lower wrist for several minutes; raise wrist | Note whether PIP-GO or the clock appears | Not run |
| C | Lower wrist for about one hour; raise wrist | Note whether PIP-GO or the clock appears | Not run |
| D | Press Digital Crown once | System clock is expected; record actual result | Not run |
| E | Open Wallet, dismiss it, then raise wrist | Note which interface returns | Not run |
| F | Receive and dismiss a notification | Note which interface returns | Not run |
| G | Enable Low Power Mode and repeat A/B | Compare with baseline | Not run |

After each case, open diagnostics and tap **MARK WRIST-RAISE CHECK**. Photograph or transcribe the visible lifecycle rows and record the exact time, battery, Return to Clock setting, and any interruption.

## Pass criteria

The harness passes when it launches, restores the last selected tab, records lifecycle transitions, and allows all observations to be recorded. Frontmost persistence is reported as a measured duration/condition, never as an unconditional pass/fail capability.
