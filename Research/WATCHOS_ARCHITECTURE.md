# Architecture of the watch app and system

Research date 24 November 2026. The target is the owner-reported 40 mm SE (2nd generation) on watchOS 26.6.1. Device settings, build number and physical behavior await direct verification.

| Responsibility | Evidence | PIP-GO consequence |
|---|---|---|
| Application runtime | Apple documents independent watch apps with on-watch requests for permission and direct access to supported services. [Independent watchOS apps](https://developer.apple.com/documentation/watchos-apps/creating-independent-watchos-apps) | The watch target owns its SwiftUI scene, local state and journal. Health, events and location go through their respective frameworks. |
| Launcher and system UI | Apple documents the system Home Screen, app organization and face selection as wearer-controlled interfaces. [Organizing apps](https://support.apple.com/en-asia/guide/watch/apd3cd8641c2/26/watchos/26), [Watch faces](https://developer.apple.com/design/human-interface-guidelines/watch-faces) | No supported public launcher-replacement or global-theme extension was found. This conclusion concerns the published SDK. Private process names and boundaries for this exact build were not verified. |
| Wrist raise and dismissal | watchOS can keep one recently used app frontmost following inactivity. The wearer controls Return to Clock. Explicit dismissal can end this period early. [Frontmost app state](https://developer.apple.com/documentation/watchkit/taking-advantage-of-frontmost-app-state) | Restore the selected PIP-GO screen on reactivation. Record observed wrist-raise screens separately from scene transitions. |
| Updates and power | The system adjusts update cadence. On the target SE 2 the display sleeps with the wrist down. [Always On and lifecycle](https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state), [SE 2 technical specifications](https://support.apple.com/en-us/111853) | Use deadlines to compute elapsed time after wake and stop decorative animation during inactivity. |
| Privileges | watchOS enforces code signing. Entitlements specify authorized capabilities. Public services can still require runtime consent. [Apple Platform Security](https://support.apple.com/guide/security/app-code-signing-process-sec7c917bf14/web), [Entitlements](https://developer.apple.com/documentation/bundleresources/entitlements) | The sandbox contains PIP-GO's own files. A registry label or UI button grants no permission to read a different app's private data. |

## Observations to repeat

The owner saw Alarms or another app after approximately 30 seconds, several minutes, about one hour and after Wallet. A Crown press returned to the clock. Notifications were untested. These observations have no recorded PIP-GO build or timestamps. The native scene recorder provides launch and transition timestamps; the tester records the first visible surface on wake. [Experiment 001](Experiment_001_Return_To_Clock.md)

For the first PIP-GO run, record the model and software shown in Settings → General → About, per-app Return to Clock choice and PIP-GO version. Avoid recording the serial number. Compare wrist raise, explicit Crown dismissal, incoming notification, Wallet and cold relaunch separately. [Device information](https://support.apple.com/guide/watch/apdac6807516/watchos), [test protocol](DEVICE_EXPERIMENTS.md)
