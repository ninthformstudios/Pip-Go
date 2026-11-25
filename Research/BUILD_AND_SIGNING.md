# PIP-GO build and signing reality

Verified: **2026-11-22**

## Current blocker

This repository is being prepared on Windows. Apple supplies the watchOS SDK, simulator, signing workflow, and device deployment through Xcode on macOS. As a result, this machine cannot honestly perform:

- an Xcode watchOS compile or link;
- a watchOS simulator launch;
- code signing or provisioning;
- installation on the Apple Watch SE 2; or
- an on-device frontmost/lifecycle experiment.

Source inspection, cross-platform model tests, browser-prototype tests, archive validation, and deterministic generated-project checks can still run here. Their success must not be reported as a successful watchOS build.

Confidence: **high**. See Apple's [Xcode system requirements](https://developer.apple.com/xcode/system-requirements/) and [Xcode 27 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes).

## Required Mac lane

For the current Apple toolchain, use an Apple-silicon Mac that meets the Xcode system requirements. Xcode 27 requires macOS Tahoe 26.6 or later and supports debugging watchOS 10 or later devices, which includes the user's Apple Watch SE 2 on watchOS 26.6.1.

Recommended verification sequence on the Mac:

1. Open the PIP-GO Xcode project.
2. Let Xcode resolve the project without changing bundle identity unless signing requires it.
3. Select a current watchOS simulator and run a clean Debug build.
4. Run all unit and UI test targets.
5. Preview or simulate the 40 mm Apple Watch SE layout with default, large, and accessibility Dynamic Type.
6. Sign with the user's Apple Account/Personal Team.
7. Pair the iPhone and Apple Watch in Xcode's device management UI.
8. Install the watch app on the physical SE 2.
9. Execute `DEVICE_EXPERIMENTS.md` and save the lifecycle log.

Record the exact Mac model, macOS version, Xcode build number, SDK, destination, scheme, and full build/test result in the handoff. Do not reduce a failure to “Xcode issue”; preserve the first actionable error.

## $0 personal-device path

Apple says a free developer account can test apps on the owner's devices with Xcode. No paid Apple Developer Program membership is required for this personal test path.

With a free Personal Team, Apple currently documents these constraints:

- App IDs expire after 7 days;
- registered devices expire after 7 days;
- provisioning profiles expire after 7 days;
- up to 10 App IDs can be registered;
- up to 3 devices can be registered; and
- up to 3 apps can be installed per device.

PIP-GO will therefore need periodic rebuild/reinstallation. The free path does not provide TestFlight or App Store distribution. If the project later needs distribution to other people, that changes the budget and signing plan.

Sources:

- [Get started with Apple Developer](https://developer.apple.com/get-started/)
- [Developer account overview](https://developer.apple.com/help/account/basics/about-your-developer-account/)
- [Programs overview](https://developer.apple.com/help/account/membership/programs-overview/)

Confidence: **high**.

## Recommended project settings

These are engineering recommendations, not claims that they were already validated by Xcode in this Windows workspace:

- Product name and user-visible display name: **PIP-GO**.
- SwiftUI app lifecycle.
- Independent watchOS app unless a real iPhone companion requirement emerges.
- Minimum deployment target: choose the lowest version actually exercised by CI/device testing; for the single known device, avoiding APIs newer than watchOS 26 keeps compatibility simple.
- Automatic signing on the Mac with a user-specific bundle identifier.
- No Background Modes capability solely for frontmost persistence.
- No private entitlements, firmware changes, sideloading hacks, or native-face claims.

## Definition of a verified watch build

Only report “watchOS build verified” after `xcodebuild` or Xcode completes against a named watchOS scheme and destination with a recorded success result. Only report “SE 2 verified” after a signed build launches and the documented experiment runs on the physical 40 mm SE 2.

Until then, use these narrower statements:

- “source structure validated”;
- “cross-platform tests passed”;
- “browser prototype passed”; or
- “awaiting Mac/Xcode/device verification.”
