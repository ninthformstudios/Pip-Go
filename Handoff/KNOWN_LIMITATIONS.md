# Known limitations

The independent app uses public watchOS frameworks. Native watchOS installation and launch remain unverified on this Windows computer. Signing and physical testing require a compatible Mac. The default character walks decoratively even when no activity permission is granted.

The browser cannot access watch pedometer, EventKit or paired-device Now Playing. Its MAP form opens an Apple Maps web link. The watch target uses native MapKit instead. The jump-rope timer is user-started and does not create a HealthKit workout. Core Motion cannot establish sleep, swimming, an external workout session or whether the owner is listening to music. Some recognized movements currently share artwork. Map handoff, sensor accuracy, protected data access, and Return to Clock await on-watch evidence.

Stock watch functions stay in watchOS. System UI, audio source selection and notification presentation remain under Apple's control. Personal artwork provenance and release requirements are in [CLAUDE_HANDOFF.md](CLAUDE_HANDOFF.md).

