# PIP-GO · jailbroken-watch edition

**Status: blocked by a missing host. The theme package and a working host preview are complete. Nothing in this folder can be installed on your watch today.**

Target: Apple Watch SE (2nd generation), 40 mm, Apple S8, reported watchOS 26.6.1.

## The missing dependency

A watch theme needs three layers. All three are missing for your exact hardware and build:

| Layer | What it must do | Status for S8 on watchOS 26.6.1 |
|---|---|---|
| 1. Jailbreak | A public kernel exploit plus the PAC/PPL bypasses that S8-class chips need, packaged as a tool that runs on watchOS 26.6.1 | **None published.** The Apple Wiki jailbreak table lists watchOS 26.6.1 as "No jailbreak tool" for the group that includes the SE (2nd generation) and Series 8 (search snapshot, 25 Nov 2026). Bootrom (checkm8-class) tools only cover the S3 and earlier. The S8 is not affected. |
| 2. Tweak injection | Load code into the face/launcher processes (Carousel / NanoTimeKit) | **None documented for watchOS 26.** Without layer 1 there is nothing to inject with. |
| 3. Theme host | Read a theme bundle and draw it as a face or home theme, with an exit to stock | **None documented for any watchOS release.** iOS theme engines (SnowBoard, Anemone) theme iOS SpringBoard icons. They do not run on watchOS and do not replace watch faces. |

The exact first missing dependency is **layer 1: a public jailbreak for Apple S8 on watchOS 26.6.1.** Layers 2 and 3 can't exist without it.

Read the model and build on the watch itself in **Settings › General › About**. If a tool ever appears, compare its supported-device and build list with what that page shows.

Additional fact: watchOS 27 dropped the SE (2nd generation), so 26.x is this watch's final major release. A future watchOS 26 point update could patch a vulnerability any future tool depends on.

Do not try an unverified "watch jailbreak" app, profile or video. The SE 2 has no supported recovery path that you can run yourself. A bad install can mean an Apple service visit. No legitimate jailbreak is sold as a paid service. Paying for one would also break the $0 budget.

## What is complete

```
Editions/Jailbreak/
  PIP-GO.theme/            host-agnostic theme bundle
    theme.json             tokens, tabs, wake/return behaviour, Crown modes, exit-to-stock, deep links
    layers/*.png           324 × 394 px layers (SE 40 mm native resolution): wallpaper, clock face, 5 rail states, complication glyph
    icons/AppIcon.png      shared icon
  host-preview/index.html  working preview host that loads theme.json the way a real host would
  evidence/*.png           screenshots from the automated preview run
```

The theme reuses the SwiftUI edition's design system: the same palette tokens (`PipGoDesignSystem.swift`), the five-tab rail, the clock-first wake, the Crown SCROLL/TAB modes and the same `pipgo://` deep links. The art is original phosphor geometry. It doesn't redistribute any character sprites.

Rebuild the assets with `python3 -I tools/build-theme.py`.

## Host preview: enable, wake and exit to stock

Run `node tools/test-theme-preview.cjs`. It serves the folder locally, drives the preview in Chromium and writes `evidence/`. To use the preview by hand, serve `Editions/Jailbreak` with any static server and open `host-preview/index.html`.

| Action | Preview control | Observed result (automated run) |
|---|---|---|
| Enable | **Enable PIP-GO theme** | The PIP-GO clock replaces the stock face |
| Wake | **Raise wrist** | The clock shows the current time (`01-wake-clock.png`). After a short wrist-down, the last screen returns with the time in the footer (`04-wake-restored.png`). |
| Wake after leaving | **Leave 3 min** | Clock (`05-wake-after-away.png`), using the default "clock after 2 min" policy |
| Touch | Tap rail and sections | All five tabs, plus DATA › LOGS |
| Crown | Mouse wheel / ↑↓ | SCROLL mode scrolls the panel. TAB mode steps through all 14 tab/section stops (`03-crown-tab-mode.png`). |
| Restart | Page reload | Tab and section persist |
| Back to stock | **Return to stock face** | Stock face shown and kept after restart (`06-stock-face.png`). Re-enable restores PIP-GO. |

On a real host, the manifest's `behaviour.exitToStock` lists three ways back to stock:
1. Long-press the face and swipe to a stock face.
2. Use the host's disable switch.
3. Reboot without tweaks.

The side button and Crown press stay Apple-owned.

## What to use on your watch instead

The **SwiftUI edition** (`Apps/PipGoWatch`) is the installable PIP-GO for this watch. It delivers the closest supported equivalent of a face theme. Add the **PIP-GO complication** to a stock face, such as Modular Compact, Infograph Modular or Utility:
- The face shows the time on wrist raise.
- One tap on the complication opens the PIP-GO terminal.
- With **Return to Clock › PIP-GO › Return to App** on, wrist raise keeps PIP-GO frontmost.
