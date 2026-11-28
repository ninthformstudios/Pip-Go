# Verification record · PIP-GO

## 0.7.0 · boot sequence (local checks only)

- Assets found: `Design/SlotArt/Enclavestartinglogoanimation.gif` (90 × 30 ms = 2.7 s authored) and
  `Design/Sprites/quest-log.png` (`QuestLog`, 144 × 144). Nothing missing.
- Importer timing: every clip's packaged duration equals its authored duration (max error 0 ms); the logo becomes
  67 frames × 40.3 ms.
- `PIP-GO Preview.html` boot suite, Chromium: 20/20. Logo held on frame 1 through the 0.5 s reveal; frame 38 of 67 at
  2.0 s (authored speed); boot ends at 3.2 s; STATUS underneath throughout (no black frame or button); one tap skips;
  wrist raise never boots; Reduce Motion and power animations off go straight to STATUS; a complication link mid-boot
  opens its destination; each strip half is a 162/324 px target; clipboard keeps its proportions; picker or tracked quest
  in one tap; rings in one tap. Crown/quest suite still 18/18.
- Coverage: 118 moments, 0 problems. UI tests 1, 6, 9, 13 and 17 updated for the boot, Power on and the strip (not run).

## 0.7.0 · pre-install polish (local checks only; no Xcode here, no Actions minutes)

Ran here and passed:
- `python3 tools/check-animation-coverage.py`: 117 moments, 112 owner clips, 0 problems; trigger priorities match the engine.
- `python3 tools/import-slot-art.py`: 27 clips, 2,314 frames, 112 slots, 0 missing frames.
- `python3 tools/make-companion-spec.py`: both companion specs generate.
- `python3 tools/check-ipa.py` on the existing IPA: PASS (structure only; it is commit 43771e8 and lacks this pass).
- `npm test` 22/22, `node tools/verify.mjs`, Python and shell syntax.
- `PIP-GO Preview.html` in Chromium (Playwright): 18/18. One wheel notch = one item and one tick; reversal; no tick at
  the ends, on open or on restore; fast spin settles; quest title, art and objective change together; art stable across
  visits; browsing never tracks; TAB mode one section per step; 27 clips in the picker with imported timing; simulated
  wrist raise and ring closure labelled.

Not run (needs Xcode or the watch): Swift compile, unit tests, UI tests 1, 3, 9, 16–18 as updated, the physical Crown feel.

## 0.7.0 · animation pass and cleanup

Last complete CI evidence: commit 43771e8 (run 46028216599) — 78/78 unit tests, 15/16 UI tests, IPA 40 MB (watch app 49 MB), all 27 owner clips packaged, art trace clean.

Changed since then, built but **not yet run on CI** (Actions minutes exhausted; run 31 failed at start):
- DATA › QUESTS: only the selected title is highlighted, so its clip stays visible.
- UI test 16 swipes the quest list rather than the sub-tab strip.
- UI test 17: QUEST/RINGS shortcuts and ring accessibility values.
- RINGS shortcut and Activity view: `RocketRingsView` built from the owner's six layers (`Design/Sprites/rocket-rings`); preview `Testing/rings/rocket-rings-states.png`, `rocket-rings-motion.gif` (tools/preview-rocket-rings.py).
- Removed dead code (unused clock, previews, ring experiments).

- Bug fixes: quest Crown on one container + auto-scroll; ring query restarts after midnight; Move unit per Move mode; complication green #00E700.
- Animation coverage: `tools/check-animation-coverage.py` (CI gate) — 112 of 117 moments play owner art, the other 5 are deliberate built-ins; see `Testing/ANIMATION_COVERAGE.md`. Local import: 27 clips, 2,314 frames, 112 slots, 0 missing frames.
- UI test 18: in-app check that every clip frame, the walk/rope frames and the rocket-ring layers load.

Next run: `workflow_dispatch` → full once minutes reset.

## 0.5.0 · first native build and simulator run

Environment: GitHub-hosted `macos-26` runner (Apple silicon), Xcode 26.6 (17F113), watchOS 26.5 simulator runtime, device type **Apple Watch SE (40mm) (2nd generation)**. Script: `tools/ci-watch.sh`. Workflow: `.github/workflows/watch-build.yml`. Every push commits the evidence to `Testing/ci-evidence/`: summary, screenshots, UI-test attachments and the built app zips.

Labels used below: **[SIM]** simulator or macOS host, **[BROWSER]** Chromium on Linux, **[WATCH]** your physical SE 2. No [WATCH] result exists yet.

| Check | Result |
|---|---|
| [SIM] Swift core tests (`swift test`, macOS host) | 44/44 passed. The 0.4.1 baseline run had 30/30. |
| [SIM] 0.4.1 baseline build, run 1 | **Failed.** First actionable error: `Assets.xcassets: None of the input catalogs contained a matching … app icon set … named "AppIcon"`. Fixed. |
| [SIM] First install, run 2 | **Failed.** `This app defines both WKWatchOnly and WKRunsIndependentlyOfCompanionApp keys`. This was a 0.4.1 Info.plist bug. Fixed by keeping `WKWatchOnly`. |
| [SIM] Build: watchOS Simulator Debug, device arm64 Release (unsigned), Health variant, Weather variant | All passed. `PIP-GOComplication.appex` is embedded, `module-registry.json` is bundled, and the `pipgo` URL scheme is registered. |
| [SIM] Install and cold launch on the SE 40 mm simulator | Passed. The first screen is the PIP-GO clock with the current time (`ci-evidence/screens/01-cold-launch.png`). |
| [SIM] UI tests (XCUITest, SE 40 mm) | Run 7: 6/6 passed (run 4: 5/5). 1 Clock shows the current time on launch · 2 Touch across all five tabs plus DATA › LOGS · 3 Clock shortcut opens MAP · 4 Digital Crown TAB mode changes tab (`XCUIDevice.rotateDigitalCrown`) · 5 RADIO › SIGNALS restored after terminate · 6 Deep link opens DATA › LOGS; `pipgo://clock` remembers the tab |
| [SIM] Leave and return | Run 8: opened DATA › LOGS, left PIP-GO for Settings (`com.apple.NanoSettings`), then relaunched. The warm resume and the cold relaunch after terminate both show the saved screen (`04-warm-resume.png`, `05-cold-restore.png`). The app log records `restored tab=… section=…` and `active policy=lastScreen clockForced=false`. |
| [SIM] `simctl openurl pipgo://…` | The watchOS simulator refused it (exit 115) even though the scheme is registered. The same handler runs through `-pipgo-open` (UI test 6). A complication tap has to be checked on the watch. |
| [SIM] Unrequested permission prompt, run 7 | **Found a bug.** The system "PIP-GO would like to access your Motion & Fitness activity" sheet covered the app after launch even though motion is opt-in. Cause: Core Motion objects were created as soon as any terminal screen appeared. Fix: create `CMPedometer` and `CMMotionActivityManager` only on the steps tap or the motion opt-in. Run 8 (commit cfc5a6e) showed no prompt on any screenshot. |
| [SIM] Layout at 40 mm | Run 4 screenshots showed the footer time wrapping to two lines. Fixed with a one-line time and a fixed 26 pt footer. Run 8 confirmed the fix. The footer background no longer fills the bottom safe area. |
| [SIM] No-Mac package: companion `.ipa` (run 10, commit de10098) | Passed. CI builds the iPhone container (`com.ninthformstudios.pipgo`) with the watch app embedded at `PIP-GO.app/Watch/PIP-GO.app`. The watch bundle is `.watchkitapp`, with `WKCompanionAppBundleIdentifier`, `WKRunsIndependentlyOfCompanionApp` and no `WKWatchOnly`; the complication is `.watchkitapp.complication`. The watch and complication binaries both contain `arm64_32` (S8) and `arm64`. `tools/check-ipa.py` passed 19 checks on CI and again on the committed file. SHA-256 `5aab8baa2594ab357825fcc2994e4086741d390606a0dced636bd4cdcffd565b`. The simulator ran the watch-only build: same source, differing only in those Info.plist keys and bundle IDs. |
| [WATCH] Windows signing and install of the `.ipa` | **Not run.** Needs your PC, iPhone and watch. See `Editions/SwiftUI/INSTALL-WINDOWS.md`. The signing tool (iloader Windows fork) is community software and unverified here. |
| [SIM] 0.6.0 animations, run 13 (commit 86d6ed8) | Passed. UI test 7 shows the all-rings celebration on STATUS. UI test 8 starts a 1-minute meditation by touch, Vault Boy shows "meditating", and the end button works. 8/8 UI tests passed. Unit tests cover once-per-day ring celebrations, catch-up after time away, celebration queue order, stand-reminder rules, the meditation daily check and streak, and the new engine priorities. Two packages were built and checked: `PIP-GO-unsigned.ipa` (SHA-256 `f06536df…22ab`) and `PIP-GO-health-unsigned.ipa` (SHA-256 `d23bb8c3…7525`, HealthKit entitlement embedded). Real ring data, Mindfulness sessions and haptics need the watch. |
| [SIM] STATUS redesign, runs 21–23 (commit 518fa7b) | 68/68 unit tests. 13/14 UI tests; test 10 failed only on a timing race in the test (footer checked before the deep link left STATUS), fixed in bd987ab, pending the next full run. Test 13: figure 116 ± 6 pt, fully on screen; name "Go Decker" centred beneath; section bar and footer hidden on STATUS; QUEST/RINGS hittable. Test 14: QUEST and RINGS open in one tap during a ring celebration. Walk report: 8 frames × 150 ms = 1.2 s, one crop box (x23–137, y0–237), 116 pt tall × 56 pt wide, frame 4 widest stride (43.9 pt), loop 7→0 smooth. Layout screenshots use a masked figure. |
| [WATCH] STATUS redesign | **Pending**: walk at wrist size, arm swing, foot separation, loop, shortcuts, ring celebration and Apple's haptic need your SE. |
| [BROWSER] Jailbreak-edition host preview | `node tools/test-theme-preview.cjs`: 21 checks passed. Wake shows the clock. Touch works on all tabs. Crown TAB stops work. The screen is restored after a short wrist-down. The clock returns after 3 min away. Exit to stock persists. No external requests. |
| [BROWSER] 0.4.1 prototype suite | `node tools/verify.mjs`: 22/22 passed after the registry update. |
| [WATCH] Everything on the physical SE 2 | **Not run.** It needs your Mac, Xcode and the watch. Use `Editions/SwiftUI/INSTALL.md` and the 0.5.0 rows in `Tests/Manual/DEVICE_ACCEPTANCE.md`. |

The simulator can't show these things: real wrist-raise and display-sleep behaviour (the SE 2 has no Always-On display), the watchOS Return to Clock timing, complication placement on a face, HealthKit/EventKit permission prompts with real data, battery, haptics and Crown feel.


## 0.4.1 personal build

All 22 Node tests passed. Reference hashes match the archived Vault Boy frames, and each native image matches the corresponding browser image. In both the offline HTML file and served preview, Edge displayed all eight walk frames and all four rope frames, verified the displayed image bytes, exercised Reduce Motion and opened all 52 catalog entries. The exported GIF has eight frames. Native build and physical-watch acceptance require Xcode and the owner’s SE 2.

## 0.4.0 baseline

Run on Windows, 24 November 2026. Target device supplied by the owner: Apple Watch SE 2, 40 mm, reported watchOS 26.6.1. No paired watch or Apple SDK was exercised.

| Check | Actual result |
|---|---|
| Baseline before implementation | 18 JavaScript unit tests passed. |
| Current model and registry tests | `node tools/verify.mjs` passed 22 tests. Includes the 52 expected app names in the right tabs, metadata shape, unsupported hardware, arithmetic, navigation, lifecycle and recurring tasks. |
| Art resources | The same verifier checked 8 distinct walk frames and 4 distinct rope frames byte-for-byte against the native image sets. The offline exporter checked the 8-frame scout GIF. |
| Standalone Edge interaction | `node tools/test-offline-preview.cjs` passed at 324 × 394. A fresh session opened the clock and matched browser time, entered the terminal and opened every one of the 52 mapped app details. Verified calculator result, persisted countdown deadline and time zone, owner directory edits, animation frame changes, Reduce Motion, recurrence, note persistence, local audio and Apple Maps search URL. No external HTTP requests during the offline pass. Captured 22 PNGs. |
| Served Edge interaction | `node tools/test-offline-preview.cjs --served` passed the same interaction suite using the local server and shared registry URL. |
| Swift syntax only | Tree-sitter Swift parsed 54 source and test files under Apps, Sources and Tests without grammar errors. This checks syntax only. No type check, framework link or native test execution is implied. |
| Native configuration checks | Both optional entitlement files parsed as property lists. The default spec includes microphone, motion, contacts, EventKit and location purpose strings. The registry contains exactly 52 matrix entries. |
| Swift tests, watchOS build and install | Pending. No Swift compiler, Xcode, watchOS SDK, simulator or connected SE 2 was available in this environment. Native tests have been added for the real registry, build capability gates, SE 2 exclusions, recipient URL validation, arithmetic, stopwatch restoration, countdown and time zones. |
| Physical permission and system flows | Pending for Health, Weather, EventKit, photo selection, contacts, microphone, Maps directions, call/SMS confirmation, audio routing, notification delivery and wrist-raise behavior. Browser results do not qualify these handoffs. |

## Next verification gate

Run the simulator script in [the handoff](../Handoff/CLAUDE_HANDOFF.md), retain the first build/test failure if any, and verify the default and optional configurations individually. Then record exact model, software and build in [device acceptance](../Tests/Manual/DEVICE_ACCEPTANCE.md). Include permission granted, denied, unavailable hardware, no samples, interruption and relaunch outcomes. Use the separate [frontmost experiment](../Research/Experiment_001_Return_To_Clock.md) for first-visible-screen observations.
