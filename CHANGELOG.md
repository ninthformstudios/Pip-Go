# Changelog

All notable PIP-GO changes are recorded here.

## 0.9.9 (22) · a more convincing tape, one inventory, a tighter DATA

- Scan lines (owner request: "the stutter and lines need to look a bit more convincing"):
  - The lines no longer creep at a steady rate. They drift down with the waver of a worn tape: they hurry, hold,
    and now and then slip back a half point.
  - A faint hum bar rolls up the glass every 9 s, as on a set with mains interference. The tracking band still
    passes every 18 s, now with denser, varied tape noise.
  - A ragged strip of head-switching noise sits along the bottom edge and changes every frame.
  - Lines shimmer individually: a few are a touch brighter or dimmer each frame instead of all glowing evenly.
  - A stutter now jolts the picture itself: the whole screen kicks one to three points sideways or up and settles
    back within a fifth to two fifths of a second, with a torn line of noise across it and a brief flash. About a
    third of the time the lines race down instead, and some stutters come in pairs.
  - The lines behind Vault Boy and the rest now run off one clock. In 0.9.8 each had its own, and they were a pixel
    out of step in about one frame in seven, which showed as a faint box flickering around him.
  - Still nothing is drawn over Vault Boy; the jolt moves him with the rest of the picture. Reduce Motion or a
    dimmed screen holds everything still, and the Settings switch still turns scan lines off.
- INV is the one place for watch apps. Its single list is now five shelves on the section rail, TOOLS, AID,
  COMMS, NAV and MEDIA, holding all 52 apps that were split between INV and the APPS lists on STAT, DATA and MAP.
  - Each shelf lists only the apps that open on this watch, alphabetically, and a tap opens the app straight away
    (no detail page first).
  - Apps that can't open fold into one dim LOCKED row at the bottom; it lists each with the reason.
  - My apps (the personal list) sits at the end of TOOLS.
  - STAT, DATA and MAP no longer end in an APPS list. Saved links, complications and Siri shortcuts to an old APPS
    list open the matching shelf (STAT → AID, DATA → COMMS, MAP → NAV, RADIO → MEDIA).
- DATA is four short screens in one type style: QUESTS, WORKSHOPS, STATS and LOGS.
  - QUESTS drops the Calendar and Reminders shortcuts (they're on INV › COMMS) and shows the finished count as a
    dim line.
  - WORKSHOPS lists workshops first, then + New workshop.
  - STATS fits one screen: active, done, workshops and notes, then the last 7 days as a small bar chart.
  - LOGS opens with + New log entry instead of an always-open text field; each entry shows a dim kind and date
    line over its text. A leftover quick note from an older version is kept as a log entry.
- Tests: engine tests for the wavering drift, hum bar, jolts, tear, head switching and shimmer; registry and
  navigation tests for the five shelves and old APPS links; a UI test walks the shelves, opens LOCKED and checks
  DATA's new STATS and LOGS.

## 0.9.8 (21) · scan lines that move like a VHS tape

- The scan lines move now (owner request: "they should stutter occasionally and move like real VHS lines do"). They
  creep down the glass, one line every 0.75 s. Every 18 s a tracking band drifts down the screen in 6 s: its lines
  glow brighter, its dark lines thicken over text and flecks of tape noise run along it. About every 7 s the lines
  lose hold for a quarter of a second: they jump a point or two (or race down), flicker and the band jerks, and now
  and then a second hiccup follows at once.
- Vault Boy stays clean: the lines behind him and the lines on the rest of the screen come from the same clock, so
  they move together up to his outline and nothing is drawn over him.
- With Reduce Motion on, or while the screen is dimmed, the lines hold still as before. The Settings switch for
  scan lines still turns them off.
- Tests: engine tests for the roll, the band, the stutters and the 32-bit loop; a UI test reads the line layer
  for 25 s and sees it roll and stutter.

## 0.9.7 (20) · the Enclave boot when PIP-GO is opened again, tap Vault Boy for a clip

- Closing PIP-GO and opening it again plays the Enclave boot into STAT › STATUS (owner request). Every fresh launch
  boots now; until 0.9.6 a launch within 5 minutes of the app being put away resumed the last screen without it.
  Each tab still keeps its section, and a complication or Siri link still opens its own screen.
- On return now defaults to Boot after 2 min, watchOS's own time for going back to the watch face: opening PIP-GO
  again from the face plays the boot, and a wrist raise within 2 minutes resumes the screen you left. A choice
  already made in Settings is kept; Last screen and Boot every time are still there.
- Tap Vault Boy on STATUS and a clip plays once, then he walks again. Each tap plays the next clip from the same
  shuffle as the wrist-raise surprises, so every STATUS clip comes up before any repeats, and a tap plays over
  whatever he is doing (a manual override aside). Holding him still opens Motion. There is no setting
  for it: a tap always plays one.
- Tests: the relaunch test now expects the boot's STAT › STATUS and MAP keeping COMPASS; a new UI test taps the
  stand-in figure twice; an engine test checks the tap's priority.

## 0.9.6 (19) · scan lines around Vault Boy and over the whole screen

- Scan lines now run right up to Vault Boy's outline. To keep them off the figure (design brief: "keep added
  scanlines, glow, and blur off the character") they were left out of his whole frame, which on the wrist showed as a
  black box around him (owner photo). The same lines are now drawn behind him, on the screen's 3 pt grid, so they show
  through the clear parts of the frame and still never cross the figure.
- Scan lines cover the whole glass: they stopped at the safe area, so the tab bar, the time and date under STATUS
  and the top and bottom of the Enclave logo had none.

## 0.9.5 (18) · complication sprites drawn as shapes, RADIO fits the 40 mm screen

- Complication sprites finally show: on the owner's watch (X-Large face, tinted) the sprite image was drawn as a
  grey square in 0.9.2 and not at all in 0.9.3 and 0.9.4, while the disc behind it, a plain shape, always drew. The
  six sprites are now vector shapes (tools/import-complication-art.py traces the sheet onto a 192 x 192 grid of
  rectangles, Sources/PipGoCore/ComplicationSprites.swift) filled in phosphor green, or the face's tint. No image is
  left in the complication, so nothing can be swapped for a placeholder box. Unit tests check every sprite decodes
  and fits its square; a simulator screenshot (test25) shows them drawn the way the complication draws them.
- The Now Playing button's lower edge sat under the time bar on a 40 mm watch (seen in the 0.9.4 simulator tour);
  the waveform is 44 pt tall (was 58), so the waveform, the signal line and the button fit without scrolling. The
  RADIO UI test now checks the button ends above the time bar.
- CI: the ring-celebration UI test (test15) waits for the celebration and the return to the walk instead of fixed
  sleeps, and the celebration starts 10 s after launch (was 4 s), since the slower Intel runner sometimes took longer
  than 4 s to launch. The job limit is 150 minutes (was 110) for the same runner.

## 0.9.4 (17) · one Vault Boy size, RADIO in one screen, clearer scan lines

- Vault Boy is one size again: 0.9.1 shrank every clip wider than the screen to fit it, on top of the importer's own
  scaling, so clips ranged from 68% to 96% of the walk. Now the walk and every clip draw him at the same height (88%
  of the figure area, leaving room above him for a trophy held up or someone behind him), clips are never shrunk to
  the width, and STATUS gives the figure the full screen width. 14 of 25 clips match the walk exactly and 6 more are
  within 4%; where what is above or beside him needs the room he is a little smaller: meditation 96%, drinking 94%,
  betrayal 92%, the power armour 90% (kept whole) and the woman protecting him 80% (she stands behind him). The
  rocket ride stays a whole scene. Jump rope matches within a few percent.
- RADIO is one screen: the signal waveform, where audio is playing and the Now Playing controls. LIBRARY, SIGNALS
  and the two test clips are gone; RADIO's apps (Music, Podcasts, Audiobooks, Photos, …) are listed in INV › APPS.
  The waveform moves while audio plays on the watch (any app) or on the paired iPhone: the PIP-GO iPhone app now
  answers the watch over WatchConnectivity, so keep it installed. A saved RADIO › SIGNALS opens NOW PLAYING.
- Circular complication: the sprite alone, without the grey disc behind it, a little larger (78% of the slot).
- Scan lines are clearer on the watch: every 3 pt (was 4), dark lines at 45% (was 16%) across bright text and a faint
  phosphor line between them, so they also show on the black background, where dark lines alone are invisible.

## 0.9.3 (16) · STATUS strip fits between its icons

- On the watch "8:15 PM TUE 8" ran into the clipboard on the left and the rings on the right (owner's photo; the
  simulator's tests only checked the text was centred). The time now stands alone on the first line and the date and
  today's steps share the second, "TUE 8 · 🚶 4,231", both kept to the gap between the two icons; the layout test
  fails if any of the three reaches an icon.
- Complication sprites show their shape on tinted faces: on a tinted watch face (owner's photo, blue face, one large
  circular complication) watchOS drew the sprite image as a solid square. The sprite is now drawn as a colour cut out
  by the sprite's outline, so the face only ever recolours a shape, the way it does an SF Symbol; the image's
  see-through areas are also black, so a renderer reading brightness instead of transparency still leaves them empty,
  and the sprite is never swapped for the grey placeholder box. The faint (15%) cream fill behind the lines is gone
  too: only the lines draw.
- Steps show at once when STATUS opens: today's count is read straight away instead of waiting for the next live
  update, which left "STEPS —" while sitting still.

## 0.9.2 (15) · menu higher

- The tab menu sits at 18 pt from the top (0.9.1 had 30, the old layout 40): test23 found tab taps land with the
  menu's top at 14 pt or lower down the screen and never at 8 or 10 pt, so 18 pt keeps 4 pt in hand.

## 0.9.1 (14) · no system clock, date, quest view, blue display, uncut scenes

- The white watchOS clock in the top-right corner is hidden on every PIP-GO screen and sheet, and the tab menu
  moves up (top at 30 pt instead of 40). watchOS keeps the top few points for its own touches even when the clock
  is hidden; a measuring UI test (test23) records where taps start to land.
- Calendar: "Calendar quests" and "Calendar animations" are on unless turned off, and PIP-GO asks for Calendar
  access once after the boot (it used to wait for a switch in DATA › QUESTS). After access is granted the event
  store is reset, so today's events show at once rather than after a relaunch. If access is off, the quest list
  says where to allow it.
- STAT › STATUS shows the date beside the time (e.g. 10:09 TUE 8).
- Opening a saved quest shows it read-only: objective, due/repeat, workshop, "Complete quest" (asks to confirm),
  Track, and a separate "Edit quest" that opens the form. New quests still open straight in the form. Editing has
  Done/Cancel, so an accidental change can be thrown away.
- Sheets (quest form, settings and the other menus) use a condensed font, and text fields grow to two or three
  lines, so option rows are no longer narrower than their text.
- Blue display (Fallout 4 blue Pip-Boy) beside Green and Amber: STAT › STATUS and Settings › DISPLAY now list all
  three colours.
- Complications use the owner's Fallout-style sprites (terminal, Vault Boy thumbs-up, inventory case, quest
  file, map, radio) instead of system symbols, in phosphor green on black (the face's accent on tinted faces). Each
  is scaled to fit its slot: inside the circle on circular faces, the full height on rectangular ones, so nothing is
  cut off. tools/import-complication-art.py cuts Design/ComplicationArt/sheet.webp into the six template images.
- The power-armour and rocket-ride clips are no longer cut off at the sides: their crop boxes take the whole scene,
  and STATUS scales a scene wider than the screen down to fit instead of cropping it.

## 0.9.0 (13) · amber display, auto boot, every clip in the surprise, steps XP

- Amber display (Fallout: New Vegas): a switch under the figure on STAT › STATUS (and Settings › DISPLAY) turns
  the whole terminal amber #FFB642 on #17110A. Imported clips are now stored white-and-black and coloured at draw
  time like the walk frames, so they turn amber too (green looks exactly as before); the rocket rings and the quest
  clipboard take a matching hue shift. The complication stays green.
- Opening never stops at the clock's Power on: where opening would resume on the clock (after a power off, or the
  return setting), the Enclave boot plays by itself into STAT › STATUS. Return settings read "Boot after 2 min" etc.
- Boot and power screens are centred on the watch (they were anchored to the bottom like the STATUS figure).
- The wrist-raise surprise draws from every clip that plays on STATUS (a shuffle bag: all of them once before any
  repeats), plus the jump rope; it used to draw only the idle-rotation slot, so e.g. the power-armour clip never came.
- Jump rope no longer stretched: its 240 × 240 frames have their own canvas and crop box (they were squeezed into
  the walk's 160 × 248).
- Steps earn XP at 8 PM: that day's steps (midnight to 8 PM), 1 XP per 100 steps, with a short "Steps · +XP" clip;
  missed evenings are awarded at the next opening (up to 7 days back, from the day this build first runs). The LEVEL
  sheet lists Daily steps.

## 0.8.0 (12) · animations no longer crash the watch

- Fix: every animated screen closed PIP-GO on the Apple Watch SE (2nd gen). The SE runs apps as 32-bit (arm64_32),
  and the frame for "now" was picked as Int(seconds since 2001 / frame length), about 5.4 billion for the walk,
  past 32-bit Int's 2.1 billion, so Swift trapped. The simulator and Macs are 64-bit, so no test could see it;
  Reduce Motion (still frames) avoided it, which is how the owner found it. PipGoFrameClock reduces the time to
  one loop first; CI now fails on any Int(...) of whole-date seconds (tools/check-32bit.py).
- The crash recorder is off at launch: every build that started it would not open on the watch (cause not yet known).
- The duplicated background modes and pipgo:// registration that 0.8.0 (10) carried are gone (check-ipa fails on them).

## 0.8.0 (10) · steps on STATUS, 4–5 sections per tab, crash record

- STATUS strip: today's steps beneath the time ("4,231 STEPS"), counted by the watch (Core Motion) from
  midnight, live while STATUS is on screen; starts again at midnight. The first STATUS view asks for Motion &
  Fitness access once. Replaces the "Read steps today" button under the figure. The figure keeps its size.
- Each main tab has 4–5 sections: its own sections, then one APPS list with the tab's watch apps (the per-category
  sections are gone; STAT had 12, DATA 14, MAP 11, RADIO 12).
- Crash record for sideloaded installs (no crash reports reach a computer): Swift error messages, exceptions and
  fatal signals with the call stack, the screens visited and memory use, kept on the watch; shown as LAST CLOSE
  REPORT on the next launch after a crash, and under DATA › LOGS › Last session.
- Background modes reach the app (they were set where Xcode ignores them): mindfulness, and workout-processing in
  the Health build, so the meditation timer and Health workouts keep running with the wrist down. check-ipa checks.
- Vault Boy the same size in every clip: each imported clip is scaled by Vault Boy (per-file height and crop in
  `slots.json` `_figure`), 70–100 % of the walk instead of 27–100 %; the canvas uses the width beside him.
- Install: complication bundle ID `<prefix>.watchkitapp.widgets` (Apple refused `.complication` on the owner's
  account); WatchBridge is the Windows route (INSTALL-WINDOWS.md).

## 0.8.0 · calendar quests, level and XP

- Calendar quests (DATA › QUESTS › "Calendar quests", off until turned on; asks for Calendar access once): today's
  calendar events become today's quests, due at their start time and listed with it (a 6 PM workout shows as
  "Workout · 6:00 PM"). Titles and times follow Calendar until a quest is done; deleting an event removes its open
  quest; a repeating event gives a fresh quest each day; yesterday's are tidied away (completions stay in the log).
  Imports arrive quietly (no "new quest" clip); completing one plays the quest-complete clip like any quest. Birthdays,
  cancelled events and subscribed all-day entries (public holidays) are skipped. A calendar quest removed on the watch
  stays removed for the day. Calendar quests stay on the watch with the rest of the journal.
- Level and XP on STATUS: "LVL n" left of the name and an XP bar right of it, on the name's own line (the figure keeps
  its size). XP: quest completed 100, field note 20, perk 200, fitness achievement 250. Each level needs 150 XP more
  than the last (200 for LVL 2, 550 for LVL 3, 1,050 for LVL 4). XP only grows: removing a quest never takes it away.
- A new level celebrates once (achievement clips; owner slot `levelUp` if mapped), after the clip of the action that
  earned it; LVL blinks and the bar fills while it plays. Existing records set the starting level without a burst.
- Tapping LVL opens the LEVEL sheet: progress, XP to the next level and where the XP came from.
- Tests: calendar sync (dedupe, updates, deletion, next day, removed stays removed, old journals decode), the level
  curve and XP sources (unit); level bar, LEVEL sheet and level up, and calendar quests end to end (UI, with a test
  calendar). The review tour adds the level bar, the LEVEL sheet and calendar quests.

## 0.7.0 · jump rope in the randomizers, 40 mm fit

- Jump rope is no longer a stopwatch mode: the "Jump-rope session" toggle and STATUS's "Activity timer" row are gone
  (Stopwatch stays in INV). The built-in rope loop (Rope0–3, four loops, 3.2 s) joins the exercise randomizer
  (`activeMotion`: Other workouts, observed motion) and the wrist-raise surprise pool, drawn through the walk's crop box.
- 40 mm fit: STATUS strip 28 pt (figure ~87 pt instead of ~81); time in the strip never wraps; the test-only raise label
  no longer pushes the name off; Activity rows drop the percent before clipping; status rows shrink long names instead
  of wrapping; PWR / Steps stays on one line.

## 0.7.0 · boot sequence

- Boot (fresh launch, or Power on from the clock): near-black glass; a Pip-Boy green line opens vertically over 0.5 s on
  the Enclave logo's first frame; the logo plays once at its authored speed; cross-fade straight into STAT › STATUS with
  the walk entering mid-stride. Tap skips; Reduce Motion and the power-animation setting go straight to STATUS. The
  system clock stays in its corner. A wrist raise, a quick relaunch after watchOS reclaims the app (< 5 min) and
  complication links never boot; a link arriving mid-boot opens its destination at once.
- STATUS bottom strip: the Enclave clipboard sprite (original proportions, 22 pt) fills the left half as "Current Quest";
  the rocket rings fill the right half as "Activity Rings"; the time sits between them. The figure is centred alone.
- Importer keeps authored speed: GIFs faster than 40 ms a frame now drop frames instead of slowing down. 16 of 27 clips
  had played 2–33 % slow (the Enclave logo 3.6 s instead of its 2.7 s).
- New `boot` slot (Enclavestartinglogoanimation) so the boot never rotates to another clip.
- Fixes: power off from STATUS restored (long-press the bottom strip, or the VoiceOver action; the lift after a long
  press is not taken as a tap); the "Open Terminal" Siri/Shortcuts intent cancels a boot like a complication link;
  the launch's one-time return-policy skip can no longer leak into the next real wrist raise; Crown menus take the
  dial back when their screen reappears.
- More fixes: tracking follows a repeating quest to its next occurrence (a finished one-off stops being tracked, so
  QUEST no longer falls back to the picker); a workout never ended is dropped after 12 h, and a jump-rope stopwatch
  left running stops driving STATUS after 12 h, so neither pins the workout animation; a meditation that finished while
  PIP-GO was closed is recorded without a late alert or celebration.

## 0.7.0 · pre-install polish

- Digital Crown as a Pip-Boy dial: in DATA › QUESTS, INV › APPS, STAT › SPECIAL and the QUEST picker one detent moves the
  highlight exactly one item with the system Crown haptic (follows Crown Haptics; no sound); reversal steps straight back;
  ends stop without a tick; restoring a selection or redrawing never ticks; the highlighted item stays in view.
  TAB mode no longer adds a manual click on top of the Crown tick. Manual haptics (taps, achievements) are off by default.
- First launch opens STAT › STATUS (walk, time strip, "Go Decker"); QUEST opens the tracked quest or a picker;
  RINGS explains unavailable Health data; DATA › QUESTS restores the browsed quest; browsing never tracks.
- Wrist-raise surprises roll only when STATUS shows the plain walk (no wasted 1-in-4 or cooldown).
- Animation trace with trigger and priority per clip (`Testing/ANIMATION_COVERAGE.md`); `PIP-GO Preview.html` generated
  from the same map (`tools/build-preview.py`), browser-tested.

## 0.7.0 · animation pass and cleanup

- STATUS: 116→~92 pt walk fitted to 40 mm with name, centred time strip, QUEST (owner clipboard) and RINGS (owner rings sprite, static) shortcuts.
- Owner GIF pipeline: backdrop keying (24 of 27 files had opaque #333333/#AAAAAA backgrounds), shared crop box per clip, Reduce-Motion stills, 96-frame cap with loop length preserved, `slots.json` mapping for moments, achievements, quests, SPECIAL stats, perks and all 52 apps; trace report.
- Wrist-raise surprises (1 in 4, ≥60 s, shuffle bag), quest clips beside the selected quest, journal/stat/perk celebrations, fitness achievements.
- Fixes: deep links to catalog sections, footer/name clipping on 40 mm, quest list order and highlight, Motion prompt, Crown TAB stops.
- Cleanup: removed unused clock/preview code and the drawn/split ring experiments (split layers parked in `Design/Sprites/layers`).

## 0.5.0 · daily-use build and native verification

- First native build. Xcode 26.6 on a GitHub-hosted macOS runner builds the watchOS simulator app, the unsigned arm64 device app and the Health and Weather variants. 44 Swift core tests run on the same runner. `tools/ci-watch.sh` reproduces this on any Mac.
- Fixed the 0.4.1 blockers: a missing AppIcon (new original terminal icon) and the conflict between `WKWatchOnly` and `WKRunsIndependentlyOfCompanionApp` that prevented installation.
- Saved navigation (`PipGoNavigator`): tab, section and clock flag are stored as one record on every change, migrated from the 0.4.1 keys. Settings › On return chooses last screen, clock after 2 min, clock after 1 hr or always clock.
- The time is always visible: the clock screen leads with it, and every terminal screen carries it in the footer.
- Digital Crown TAB mode steps through all 14 tab/section stops with detents and haptics. SCROLL mode keeps list scrolling. Toggle it in the footer or by long-pressing the rail.
- `pipgo://` deep links. A WidgetKit complication bundle (Terminal, STAT, INV, DATA, MAP, RADIO) in circular, corner, rectangular and inline families opens PIP-GO in one tap.
- Workout animations: start Walk, Run, Cycle, Strength, Swim or Other in STAT › STATUS. The session persists, and the Health build records an `HKWorkoutSession`. Calendar animations are opt-in, use EventKit and are classified on-device.
- `PipGoArtwork` maps every engine animation to frames, cadence and an SF Symbol prop.
- watchOS UI tests: time on launch, touch across all tabs, Crown TAB mode, restore after terminate.
- Jailbroken-watch edition: host-agnostic `PIP-GO.theme`, a working host preview with automated checks, and a missing-dependency report. No compatible host exists for S8 on watchOS 26.6.1.

## 0.4.1 · Vault Boy restored

Restored Vault Boy as the default STATUS animation from the 0.3.1 personal handoff. Walking uses eight frames. Starting the jump-rope timer selects the four-frame rope sequence.

## 0.4.0 · selected application catalog

Shared 52-entry registry, clock-first browser, build-aware capability details, real utilities, native service modules, original scout artwork and new verification/handoff documentation. The native build awaits Mac and SE 2 acceptance.

## 0.3.1 · Watch app inventory

INV now presents one alphabetical directory of wearer-added apps. The activity timer moved to STAT and the quick field note moved to DATA → LOGS.

## 0.2.0 · personal reference handoff

- The default STAT character uses the eight-frame walking sequence from the Pygame reference. Optional watch movement classifications and the explicitly started rope timer drive the status pose.
- MAP opens Apple's watch Maps app directly. Destination search uses MapKit and hands the selected place to Maps for walking directions.
- DATA reads authorized calendar events and outstanding reminders alongside the owner's local note. RADIO presents the system Now Playing view.
- Added a standalone preview smoke test, Mac simulator verification script, frame consistency checks and updated physical-device acceptance record.

## 0.1.0 — 2026-11-22

### Added

- New canonical PIP-GO repository reconstructed from the prior conversation specification.
- Modular SwiftUI watchOS shell with STAT, INV, DATA, MAP, and RADIO.
- Touch and Digital Crown navigation with last-tab persistence.
- Frontmost/lifecycle diagnostic harness and physical-watch experiment procedure.
- Typed animation selection engine and Swift tests.
- Original green-phosphor design tokens, CRT overlay, gauges, and signal-scout illustration.
- Dependency-free 40 mm browser prototype and Node tests.
- Official Apple feasibility/source research, build/signing guide, design specs, and Claude handoff.

### Known constraints

- The earlier `pipwatch-v0.4-handoff.zip` was unavailable locally and no longer attached to the referenced chat.
- Native Swift/Xcode builds and tests were not runnable on the Windows host.
- All health, calendar, location, and media content remains labeled mock data pending supported integrations and device validation.
