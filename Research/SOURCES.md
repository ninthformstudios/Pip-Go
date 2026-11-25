# PIP-GO official-source register

Verified: **2026-11-22** (America/Los_Angeles)

This register intentionally favors Apple documentation and Apple Support. It is the evidence base for PIP-GO's watchOS scope. A link proves only the claim named in its row; it does not prove that first-party Apple apps and third-party apps receive identical privileges.

## Confidence scale

- **High** — Apple states the behavior directly in current documentation.
- **Medium** — engineering conclusion drawn from multiple documented public APIs or platform behaviors.
- **Unknown until device test** — behavior depends on settings, device state, signing, or an on-device observation that has not been reproduced under a controlled protocol.

## Runtime and lifecycle

| Apple source | Supported claim | Confidence | PIP-GO consequence |
| --- | --- | --- | --- |
| [Taking advantage of frontmost app state](https://developer.apple.com/documentation/watchkit/taking-advantage-of-frontmost-app-state) | A normal app is frontmost/inactive after wrist-down, normally for about two minutes; the user controls Return to Clock; explicit dismissal sends it toward the background. | High | Treat frontmost duration as a user/system setting, never an app guarantee. |
| [Designing your app for the Always On state](https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state) | watchOS 8+ can keep an app frontmost for at most one hour; inactive/background presentation and update behavior are restricted; Always On is unavailable on Apple Watch SE. | High | Apple Watch SE 2 turns its display off when inactive. Pause motion and persist state. |
| [`isFrontmostTimeoutExtended`](https://developer.apple.com/documentation/watchkit/wkextension/isfrontmosttimeoutextended) | Apps can no longer request extended frontmost time on watchOS 7+. | High | Do not add deprecated timeout-extension code. |
| [Handling common state transitions](https://developer.apple.com/documentation/watchkit/handling-common-state-transitions) | Suspended apps can be purged; `scenePhase` is the SwiftUI lifecycle signal on modern watchOS. | High | Save compact UI state on inactive/background transitions and restore on launch. |
| [`ScenePhase`](https://developer.apple.com/documentation/swiftui/scenephase) | A background scene may terminate soon after entry. | High | Stop timers and flush diagnostic state synchronously and cheaply. |
| [`ScenePhase.inactive`](https://developer.apple.com/documentation/swiftui/scenephase/inactive) | Inactive scenes should pause work and release unnecessary resources. | High | The animation policy must become static outside `.active`. |
| [Background execution](https://developer.apple.com/documentation/watchkit/background-execution) | watchOS background execution exists only for limited system-approved cases. | High | PIP-GO cannot use generic background execution merely to remain visible. |
| [Using extended runtime sessions](https://developer.apple.com/documentation/watchkit/using-extended-runtime-sessions) | `WKExtendedRuntimeSession` supports self care, mindfulness, physical therapy, and smart alarm sessions with specific behavior and time limits; the type must match the app's real purpose. | High | PIP-GO must not label its themed UI as one of these activities to obtain runtime. |

## Display, motion, and accessibility

| Apple source | Supported claim | Confidence | PIP-GO consequence |
| --- | --- | --- | --- |
| [Updating watchOS apps with timelines](https://developer.apple.com/documentation/watchos-apps/updating-watchos-apps-with-timelines) | `TimelineView` cadence can fall from live to seconds or minutes, and the UI should reduce detail and motion accordingly. | High | Centralize active/reduced/static animation decisions; never depend on a fixed frame rate. |
| [`accessibilityReduceMotion`](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion) | Large and simulated-3D motion should be avoided when Reduce Motion is enabled. | High | Replace sweeps, pulses, and transitions with static or opacity/color feedback. |
| [Motion — Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/motion) | Motion should be purposeful, brief, optional, and cancellable. | High | No perpetual decorative animation; motion may not carry meaning alone. |
| [Reduced Motion evaluation criteria](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria) | Ongoing, spinning, scaling, and multi-axis motion need alternatives. | High | Unit-test the rules engine and expose deterministic static modes. |
| [`isLuminanceReduced`](https://developer.apple.com/documentation/swiftui/environmentvalues/isluminancereduced) | The environment can request a reduced-luminance presentation on compatible displays. | High | Handle it for portability, but do not claim Always On support on the SE 2. |
| [Supporting multiple watch sizes](https://developer.apple.com/documentation/watchos-apps/supporting-multiple-watch-sizes) | Apple Watch SE uses 40 mm and 44 mm layouts; safe areas, scene padding, resizable content, and Dynamic Type matter. | High | Design and test from the 40 mm layout outward. |
| [Accessibility — Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/accessibility) | watchOS default control size is 44×44 pt, with a documented 28×28 pt minimum. | High | Keep the five-tab control's hit regions large even when its visible symbols are compact. |

## App versus watch face

| Apple source | Supported claim | Confidence | PIP-GO consequence |
| --- | --- | --- | --- |
| [watchOS apps](https://developer.apple.com/documentation/watchos-apps/) | Public watchOS experiences consist of apps and related surfaces such as complications, notifications, and Siri/App Intents. | High | Build PIP-GO as a normal app. |
| [WidgetKit](https://developer.apple.com/documentation/widgetkit/) | Third-party content can appear as complications on Apple-provided watch faces and in the Smart Stack. | High | A future PIP-GO complication can be a launcher/glance, not a full replacement face. |
| [Watch faces — Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/watch-faces) | People choose and configure system watch faces and can share configured faces. | High | The supported alternative is a configured Apple face containing a PIP-GO complication. |

**Inference:** Apple's documented public surface provides apps, complications/widgets, and sharing of configured Apple watch faces, but no public API for a third-party native watch-face replacement. Confidence is **medium-high** because it is an inference from the documented API surface, not a single Apple sentence saying “third parties cannot replace the face.” PIP-GO must not claim to be or install as a native watch face.

## Device and toolchain

| Apple source | Supported claim | Confidence | PIP-GO consequence |
| --- | --- | --- | --- |
| [About the security content of watchOS 26.6.1](https://support.apple.com/en-us/149723) | watchOS 26.6.1 was released November 9, 2026 and explicitly applies to Apple Watch SE (2nd generation). | High | The user's reported hardware/OS combination is real and supported. |
| [Update your Apple Watch](https://support.apple.com/en-us/108926) | watchOS 26 supports Apple Watch SE 2 and later. | High | PIP-GO can target the user's device without unsupported-OS workarounds. |
| [Xcode SDK and system requirements](https://developer.apple.com/xcode/system-requirements/) | Xcode is a macOS toolchain; current Xcode/watchOS SDK and device-support combinations are listed by Apple. | High | This Windows workspace cannot perform an actual watchOS Xcode build, simulator run, signing, or device install. |
| [Xcode 27 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes) | Xcode 27 requires an Apple-silicon Mac running macOS Tahoe 26.6 or later and supports watchOS 10+ device debugging. | High | Use a qualifying Mac for the final build and the SE 2 device experiment. |
| [Get started with Apple Developer](https://developer.apple.com/get-started/) | A free developer account can test apps on the owner's devices with Xcode; paid membership adds distribution. | High | The $0 path is viable for personal testing, not App Store/TestFlight delivery. |
| [Developer account overview](https://developer.apple.com/help/account/basics/about-your-developer-account/) | Personal Team profiles expire after 7 days, with limits of 10 App IDs, 3 devices, and 3 installed apps per device. | High | Plan to rebuild/reinstall PIP-GO weekly on the free path. |

## Research rule

### APIs checked for the handoff build

- Apple documents [MKLocalSearch](https://developer.apple.com/documentation/mapkit/mklocalsearch) on watchOS and [MKMapItem.openInMaps](https://developer.apple.com/documentation/mapkit/mkmapitem/openinmaps(launchoptions:)) for handing the item to Maps. PIP-GO uses walking directions when the wearer selects a search result.
- The DATA sheets use [Calendar access](https://developer.apple.com/documentation/eventkit/ekeventstore/requestfullaccesstoevents(completion:)) and [Reminders access](https://developer.apple.com/documentation/eventkit/ekeventstore/requestfullaccesstoreminders(completion:)), both documented from watchOS 10.
- [CMMotionActivityManager](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager) supplies classifications while the user enables tracking. The watch app checks availability and confidence. [NowPlayingView](https://developer.apple.com/documentation/watchkit/nowplayingview) supplies system-selected media controls.

When implementation behavior and a document disagree, record the exact device, OS build, Xcode version, settings, steps, timestamps, and result. Do not silently convert one device observation into a platform guarantee.
