# Experiment 001 · Return to Clock

Owner report for a 40 mm SE 2, watchOS 26.6.1. With After 1 Hour selected, Alarms was visible after about 30 seconds, several minutes, roughly an hour and after Wallet. A Crown press showed the system clock. Notifications were untested. The first two entries in the supplied summary say “other app”. The earlier project record identifies Alarms. No timestamped third-party app run is available.

PIP-GO persists the main tab, per-tab selection and clock surface. Scene phase records and manual wrist-raise checkpoints are stored on device. UserDefaults restores navigation after termination. Map pin state uses SceneStorage. A scene activation alone cannot identify what appeared on wrist raise.

On the SE, log the app version, Return to Clock setting, date/time, wrist position and starting screen. Launch PIP-GO, lower the wrist, wait each interval, raise it and record the first visible screen before touching it. Repeat for Crown, Wallet, a notification, backgrounding and termination. Compare restore settings independently. The SE 2 lacks an Always-On display; test dimmed cadence on a supporting model separately. The companion [device protocol](DEVICE_EXPERIMENTS.md) contains the observation worksheet.

The in-app clock runs while watchOS presents the app. A WidgetKit complication supplies data to an eligible slot on an Apple face. A Smart Stack widget occupies a separate system-managed surface. The user chooses the system face and Return to Clock setting. This build contains neither widget extension nor custom system face. [Apple accessory widgets and complications](https://developer.apple.com/documentation/widgetkit/creating-accessory-widgets-and-watch-complications)
