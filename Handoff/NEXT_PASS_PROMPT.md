# Prompt for designing the next PIP-GO pass

Paste the block below into another assistant to get a summary and a next-pass design plan.

````markdown
You're helping me design the next pass of PIP-GO, my personal, non-profit Pip-Boy-style app for my Apple Watch SE (2nd gen, 40 mm, watchOS 26.6.1). Below is the current state, built by another AI coding assistant. First summarize it back to me in plain language. Then propose a prioritized design plan for the next pass, with trade-offs. Don't write code yet. Ask me clarifying questions where my preferences matter.

## Constraints
- $0 budget. I have a Windows laptop and no Mac.
- Builds run on free GitHub Actions macOS runners (Xcode 26.6, watchOS 26.5 simulator, SE 40 mm 2nd-gen device type).
- Install path: an unsigned iPhone "container" .ipa that embeds the watch app, signed and installed from Windows with the Andrey Semjonov fork of iloader (the only free Windows tool that installs Watch apps). Free Apple Account signing expires every 7 days and needs re-signing.
- Apple sign-in is my current blocker. Apple changed sign-in in Oct 2026, so only the new "Mac" anisette servers work (mac-ani.jkcoxson.com, ani.iloader.app, new.ani.sidestore.io, ani3.stikstore.app). My last attempt hit a 503 from Apple after repeated tries, and I'm waiting a day for the throttle to clear.
- No jailbreak exists for the S8 chip on watchOS 26.6.1. A jailbreak "face theme" edition exists only as a theme package plus a browser preview, and it can't be installed.
- The Vault Boy animations are my own GIFs, uploaded to the repo for personal use. Don't redraw or generate new Vault Boy art. Design around the art I have, plus original code-drawn effects.

## What the app does now (SwiftUI, watchOS 10+, version 0.6.x)
- **Clock-first:** the app opens on a large phosphor-green clock. The time also stays visible in the footer of every screen and on top of the power on/off animation.
- **Five tabs:** STAT, INV, DATA, MAP, RADIO, each with sections. Touch navigation, swipe between tabs. Digital Crown has a SCROLL mode and a TAB mode that steps through the 14 main sections with haptics.
- **Saved navigation:** tab, section and selected item survive leaving and relaunching. An "On return" setting chooses last screen, clock after 2 minutes, clock after 1 hour, or always clock.
- **Complication:** 6 variants (Terminal, STAT, INV, DATA, MAP, RADIO). One tap opens PIP-GO via pipgo:// deep links.
- **App catalog:** all 52 Apple Watch apps, each labelled DIRECT, PARTIAL or UNAVAILABLE.
  - Working utilities: calculator, stopwatch, countdown (with alerts), world clock, field journal with quests, workshops and notes, voice memos, contacts, Maps search and walking directions, compass, local audio, system Now Playing, photo picker, phone/SMS handoff, calendar and reminders.
  - SE 2 hardware exclusions: ECG, Blood Oxygen, Depth, Siren.
- **Activity:**
  - Live Move/Exercise/Stand rings (Health version). Each ring celebrates once a day when it closes, with a bigger celebration when all three close.
  - A stand nudge at :50 of an hour you haven't stood, using Apple's per-hour stand record.
  - Start/pause/end workouts in PIP-GO (Walk, Run, Cycle, Strength, Swim, Other). The Health version saves them to Health.
  - Opt-in calendar animations: work, medical, birthday, personal.
- **Meditation:** a 1/3/5/10-minute timer that keeps running with the wrist down and ends with a haptic. Daily ✓, minutes and streak. The Health version reads Apple Mindfulness sessions and saves Mindful Minutes.
- **Fitness achievements:** Apple's Fitness awards aren't readable by third-party apps, so PIP-GO computes 14 of its own from Health data:
  - Ring-based: 200 % Move, new best Move day, Perfect Week, 7/30/100-day Move streaks, 7-day Exercise and Stand streaks.
  - Workout-based: 10/50/100 workouts, longest workout.
  - Meditation: 7/30-day streaks.
  - Each celebrates once, and existing history is recorded silently on first run. They're listed in STAT › PERKS.
- **Animation system:**
  - A priority engine picks the STATUS animation: manual override, low battery, celebrations and achievements, workout, meditation, navigation, media, stand nudge, calendar, app in use, just meditated, sleep (night hours), motion, idle.
  - My GIFs are imported at build time from Design/SlotArt, tinted Pip-Boy green, at up to 96 frames each at 240×372 px with their original timing.
  - Design/SlotArt/slots.json maps GIFs by filename to slots: about 22 moments, power on/off, idle rotation, 15 achievement slots and 52 per-app slots (app.weather, app.wallet, …). Several GIFs on one slot rotate.
  - Opening an app module plays its animation in the module header and on STATUS for a minute.
  - 27 of my GIFs are mapped. The app is about 33–45 MB.
- **Power animations:** power-on at launch and on return to the clock, power-off when closing the terminal. Tap to skip, toggle in settings, skipped with Reduce Motion.

## Verification so far
Everything below is from the simulator; nothing has run on my physical watch.
- 67 unit tests pass.
- 12 simulator UI tests cover: time on launch, touch on all tabs, Crown TAB mode, restore after quit, deep links, ring celebration, meditation by touch, power splash, 22 sections rendering, stopwatch, and an achievement plus the PERKS list.
- The latest build is re-running after a test fix and the new GIF mapping.

## Known limits
- watchOS doesn't tell PIP-GO when I open Apple's own apps, or what other apps are playing. Per-app animations only play when I use that app inside PIP-GO.
- Navigation and radio animations are time windows after I use MAP or RADIO in PIP-GO. Sleep is night hours (23:00–06:00).
- The SE 2 has no Always-On display.
- Free signing lasts 7 days and allows 3 App IDs per install.

## What I want from the next pass (help me shape this)
- Make the animations feel tied to more real watch activity, within watchOS limits.
- Improve the overall Pip-Boy look and feel on the 40 mm screen.
- Decide which features matter most for daily wrist-raise use.
- Plan anything that depends on my first real on-watch test once the install works.
````
