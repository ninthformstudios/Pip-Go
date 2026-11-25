# Signing, data protection and supported recovery

PIP-GO development uses Apple's signed app path. The default project requests only the capabilities declared by its target. The separate Health build adds a HealthKit entitlement and requires compatible provisioning plus wearer consent for the requested data. Record signing failures separately from simulator or app failures. [Apple code signing](https://support.apple.com/guide/security/app-code-signing-process-sec7c917bf14/web), [developer account options](https://developer.apple.com/support/compare-memberships/)

Store PIP-GO's settings and records in its own container. Access to health, contacts, reminders or microphone input belongs to the relevant public framework and permission flow. Keep health data, contact details and recordings out of diagnostic logs and handoff fixtures. Signing validates app identity and capability declarations; the wearer's individual data choices can still prevent a reading.

## Recovery by symptom

| Symptom | Supported action |
|---|---|
| PIP-GO hangs or fails to launch | Return to the system UI and reopen the app. Capture the app build, selected module and observed error. Inspect Xcode logs on a paired Mac. Preserve local records before considering app removal. |
| A signing profile expires | Rebuild and sign the same bundle identifier on the development Mac. A watch restore is unnecessary for this symptom. [Developer program comparison](https://developer.apple.com/support/compare-memberships/) |
| Apple Watch shows the recovery animation or a red exclamation mark | Follow Apple's illustrated instructions for the displayed symbol, keeping the watch charged and a compatible iPhone nearby. If the red exclamation persists, contact Apple for service. This is a system-recovery procedure, distinct from app troubleshooting. [Apple Watch recovery](https://support.apple.com/en-us/108381) |
| Data needs restoration | A paired watch normally backs up to its iPhone. Apple documents Health and Fitness coverage for iCloud or encrypted computer backups; payment cards and the watch passcode are excluded. Coverage of every PIP-GO recording and journal entry has not been verified. [Apple Watch backup coverage](https://support.apple.com/en-us/108358) |

No erase, unpair, firmware installation, restore, or change to security settings was performed. A successful supported restore does not establish the ability to reinstall a specific older watchOS build. The owner's only watch remains pending a normal signed app test. [Device acceptance record](../Tests/Manual/DEVICE_ACCEPTANCE.md)
