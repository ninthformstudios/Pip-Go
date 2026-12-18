# SE 2 acceptance record
Target: 40 mm SE 2 on watchOS 26.6.1 as reported by its owner. All device rows pending. Record the date, app revision, Xcode build, OS build, permissions, observed result and any failure for each row.

| Test | Action | Pass condition |
| --- | --- | --- |
| Build and launch | Execute tools/verify-watch.sh on a Mac, sign a separate device build and open PIP-GO on the watch | Swift tests pass, the app launches, and all five labels fit |
| Scan lines | Watch any screen for 30 s, then turn on Reduce Motion | The lines creep down unevenly, a faint hum bar rises every few seconds, a tracking band drifts past with tape noise and a ragged strip of head-switching noise sits at the bottom. Every few seconds the picture jolts a point or two with a torn noisy line and settles back. Nothing is drawn over Vault Boy. With Reduce Motion they hold still. |
| STAT | Fresh install, no permissions. Request steps, then hold the figure and enable motion; tap the figure and a clip plays once. Walk, run, stand still, test with permission disabled | Default walk displays immediately. Steps are real or unavailable. Classification changes only on an authorized signal. Reduce Motion freezes the sprite. |
| INV | Swipe through the five shelves (TOOLS, AID, COMMS, NAV, MEDIA), tap an app on two of them, return, open LOCKED on one shelf, then open My apps on TOOLS, add two names, rename one and remove the other | Each shelf is a short sorted list of apps that open with one tap; LOCKED lists the rest with a reason each. My apps entries persist, and removing a name affects only the PIP-GO directory. |
| STAT activity timer | Use ordinary stopwatch, leave and relaunch. Reset, enable jump rope, start and return to STAT. Stop and revisit STAT | Elapsed time survives ordinary relaunch. Only the declared rope session selects rope. Stopping restores observed motion or default walk. |
| Capability gates | Select ECG, Blood Oxygen, Depth and Siren; compare default and Health / Weather builds | Hardware-only entries explain their restriction; optional services require the matching build and authorization |\n| Utilities | Compute 12 ÷ 4, reject a zero divisor, start a countdown, suspend, return, compare local and distant zones | Correct result, remaining time and time-zone conversion. Check an authorized notification during wrist-down |\n| Other services | Try Contacts with access off and with permission; record a brief test voice memo, replay, delete; use Photos picker and cancel; try user-approved recipient in the call/SMS confirmation and cancel | Honest empty/denied states and system-owned confirmation. No call or message is needed to test cancellation |\n| DATA | Walk QUESTS, WORKSHOPS, STATS and LOGS; add a log entry and relaunch; open Calendar and Reminders from INV › COMMS | Four short screens in one type style, no app lists; STATS shows counts and a 7-day bar; the entry persists; no changes to system items |
| MAP | Open Apple Maps, return. Search a real destination, check its address and tap the result. Try no connection | Watch opens Apple's Maps app and presents walking directions to the selected item or a clear failure. Confirm last PIP-GO tab after returning. |
| RADIO | Play audio on watch/paired phone, use system playback controls and try with no audio source | Controls reflect the source selected by watchOS. No invented track, external login or paid dependency |
| Native coexistence | While PIP-GO is open use Crown, invoke and dismiss Wallet without paying, check a routine notification and open native apps | Stock system behavior remains available. Record which screen actually returns. Never place an emergency call for testing. |
| Accessibility and energy | Test VoiceOver, larger text, Reduce Motion, low battery and inactive wrist | Controls reachable and meaningful; animation settles; no false activity or keepalive |
| Frontmost | Follow FRONTMOST_PERSISTENCE.md including delays, notifications and Wallet | Observed screens recorded separately from launch/scene log |

A simulator pass covers UI and packaging only. Actual services, movement, battery and frontmost persistence require this physical run.

## 0.5.0 additions (record on the physical SE 2)

| Test | Action | Pass condition | Result |
| --- | --- | --- | --- |
| Complication | Add PIP-GO Terminal and PIP-GO DATA to a face, tap each | One tap opens PIP-GO; Terminal resumes the saved screen, DATA opens DATA › QUESTS | pending |
| Wrist raise, frontmost | With Return to Clock › PIP-GO › Return to App on, lower wrist 10 s and 3 min, raise | Screen shown on each raise; time readable immediately (clock or footer) | pending |
| Return policy | Set each On return option, leave >2 min / >1 h, reopen | Clock appears only when the policy says so; tab/section kept | pending |
| Restore after quit | Navigate to MAP › COMPASS, swipe the app closed in the Dock, reopen | MAP › COMPASS restored | pending |
| Crown | SCR mode scroll lists; TAB mode rotate through all 14 stops | Detent haptic per stop; no stuck focus; long-press rail toggles mode | pending |
| Workout | Start Run, check Vault Boy; pause, resume, end; relaunch during a workout | Running animation; paused shows stationary; elapsed time survives relaunch; Health build saves workout | pending |
| Calendar animations | Enable, grant Calendar, create "Dentist" event starting in 10 min | STATUS shows medical animation and the event title; deny access shows "Calendar access off" | pending |
| Calendar quests | DATA › QUESTS › turn on Calendar quests, grant Calendar; have a "Workout" event at 6 PM today | "Workout" listed with 6:00 PM, no celebration on import; change its time in Calendar and the quest follows; complete it: quest clip plays and LVL/XP rise | pending |
| Level up | Complete quests until the XP bar fills | Quest clip, then the level-up clip once; LVL blinks and shows the new level; tapping LVL shows the XP breakdown | pending |
