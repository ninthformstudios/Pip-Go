# Remaining acceptance work

1. Generate, compile and launch the watch app on a compatible Mac. Record the exact Xcode and SDK versions, simulator destination, Swift test output and first actionable error.
2. Run the [physical checklist](../Tests/Manual/DEVICE_ACCEPTANCE.md) on the target 40 mm SE 2. Capture permission-denied, empty, offline and restored-state behavior.
3. Measure motion classification latency, frame pacing, battery use, text and controls at large type sizes. Compare the default walk against the eight source poses. Verify sensor delivery stops on exit from STAT.
4. Measure Return to Clock and interruptions. Record PIP-GO results alongside the reported Apple Alarms baseline.
5. Future features: user-initiated workout recording, per-workout original or cleared clips, opt-in calendar classifications, additional tools and a complication. Validate eligibility under the owner's free signing profile before adding capabilities.

