#!/usr/bin/env python3
"""Turns the UI-test tour screenshots into a page you can open on GitHub.

Usage: tour-index.py ATTACHMENTS_DIR OUT_DIR COMMIT RUN_URL
Reads ATTACHMENTS_DIR/manifest.json (from `xcresulttool export attachments`), copies every attachment whose name
starts with "tour-" to OUT_DIR/<name>.png and writes OUT_DIR/README.md showing them in order with captions.
"""
import json
import re
import shutil
import sys
from pathlib import Path

src, out, commit, run = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]
CAPTIONS = {
    "tour-01-status": "STAT › STATUS on first launch: figure centred, LVL · Go Decker · XP bar, bottom strip with Current Quest (clipboard) left, time over today's steps (test value 4,231), Activity Rings right",
    "tour-02-quest-picker": "Current Quest with nothing tracked opens the quest picker",
    "tour-03-quest-open": "Tapping a quest in the picker tracks it and opens it",
    "tour-04-status-tracked": "Back on STATUS: Current Quest now carries the tracked quest",
    "tour-05-activity-rings": "Activity Rings: your rocket rings with Move, Exercise and Stand values",
    "tour-06-data-quests": "DATA › QUESTS: selected quest title left, its clip right, objective below",
    "tour-07-data-quests-crown": "After one Digital Crown step: next quest selected (title, clip, objective together)",
    "tour-08-inv-apps": "INV › TOOLS: the first of five app shelves",
    "tour-09-inv-apps-crown": "After Crown steps: highlight moved down the list",
    "tour-10-special": "STAT › SPECIAL",
    "tour-11-perks": "STAT › PERKS",
    "tour-12-map": "MAP",
    "tour-13-radio": "RADIO: one screen, the signal waveform and Now Playing (no audio in the simulator: NO SIGNAL)",
    "tour-14-clock": "Clock screen with Power on",
    "tour-15-status-level": "STATUS with LVL (left of the name) and the XP bar (right), test XP 375 on top of the journal's",
    "tour-16-level-sheet": "Tapping LVL: the LEVEL sheet with progress and where the XP came from",
    "tour-17-calendar-quests": "DATA › QUESTS with today's calendar (test events: Team standup 9:30, Workout 6 PM) as quests",
    "tour-18-calendar-quest-open": "A calendar quest open: FROM CALENDAR with its time; title and time follow Calendar",
    "tour-19-calendar-workout": "Crown down to the 6 PM workout: a calendar quest with the fitness clip",
    "tour-20-status-amber": "STATUS in the New Vegas amber display (stand-in figure; your clips take the same amber)",
    "tour-21-display-colour": "DISPLAY COLOUR under the figure on STATUS: Green, Amber (New Vegas), Blue (also in Settings › DISPLAY)",
    "tour-22-status-blue": "STATUS in the Fallout 4 blue display",
    "tour-23-radio-playing": "RADIO while the paired iPhone plays audio (test switch): the waveform moves, PLAYING ON IPHONE",
}

manifest = json.loads((src / "manifest.json").read_text())
found = {}
for test in manifest:
    for a in test.get("attachments", []):
        name = re.sub(r"_\d+_[0-9A-F-]{36}\.png$", "", a.get("suggestedHumanReadableName", ""))
        if name.startswith("tour-") and (src / a["exportedFileName"]).exists():
            found[name] = src / a["exportedFileName"]
if not found:
    print("no tour screenshots in", src)
    sys.exit(0)
out.mkdir(parents=True, exist_ok=True)
lines = [f"# PIP-GO review tour · commit {commit[:7]}", "",
         f"Real screenshots of the app built from commit `{commit}`, taken on the Apple Watch SE (40 mm) simulator "
         f"by UI test `test19_ReviewTour` in [this run]({run}).",
         "The character is the original stand-in figure (the app's test mode); everything else is the app as built.", ""]
if (out / "tour-recording.mp4").exists() or True:
    lines += ["Recording of the same walk-through: [tour-recording.mp4](tour-recording.mp4)", ""]
for name in sorted(found):
    shutil.copyfile(found[name], out / f"{name}.png")
    lines += [f"### {CAPTIONS.get(name, name)}", "", f'<img src="{name}.png" width="216" alt="{name}">', ""]
(out / "README.md").write_text("\n".join(lines) + "\n")
print(f"tour: {len(found)} screenshots -> {out}")
