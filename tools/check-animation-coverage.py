#!/usr/bin/env python3
"""Every moment the app can animate → the owner art it will play (or its stated fallback).

Reads the Swift sources (animation IDs, achievements, SPECIAL stats, quest categories), the 52-app registry and
Design/SlotArt/slots.json. Fails (exit 1) if a slot names a missing file, or a moment that should have owner art
has none. Writes Testing/ANIMATION_COVERAGE.md. Does not open or render the artwork itself."""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
src = lambda p: (ROOT / p).read_text()
slots = {k: v for k, v in json.loads(src("Design/SlotArt/slots.json")).items() if not k.startswith("_")}
files = {p.stem for p in (ROOT / "Design/SlotArt").glob("*.gif")}
# The app adds the built-in jump-rope loop (Rope0-3) to these randomizers at load (PipGoOwnerArt.withBuiltInRope).
ROPE, ROPE_SLOTS = "Rope0-3", ["activeMotion", "idleRotation"]
for _slot in ROPE_SLOTS:
    if ROPE not in slots.setdefault(_slot, []): slots[_slot] = slots[_slot] + [ROPE]
files_or_builtin = files | {ROPE}

def cases(path, enum):
    body = re.search(r"enum " + enum + r"\b[^{]*\{(.*?)\n\}", src(path), re.S).group(1)
    body = body.split("public var", 1)[0].split("var ", 1)[0]
    return [c for line in re.findall(r"^\s*case ([^\n/]+)", body, re.M) for c in re.findall(r"\w+", line)]

# Moments drawn from built-in frames on purpose (the owner's Walk/Rope frames), or resolved through another slot.
BUILT_IN = {"walking": "built-in Walk0–7", "idleScan": "built-in walk (calendar: personal/uncategorised)",
            "appInUse": "per-app slot app.<id>", "surprise": "idleRotation pool (one-shot)"}
# What can trigger each moment on STATUS, and its priority in PipGoAnimationEngine (highest wins). Every priority
# below is checked against the engine source so this table cannot drift from the code.
TRIGGERS = {
    "lowBatteryWarning": (900, "battery at or below 10 %"),
    "moveRingClosed": (850, "Move ring closes (HealthKit)"), "exerciseRingClosed": (850, "Exercise ring closes"),
    "standRingClosed": (850, "Stand ring closes"), "allRingsClosed": (850, "last of the three rings closes"),
    "achievementEarned": (850, "fallback for an achievement without its own clip (none today)"),
    "meditationComplete": (850, "meditation finished (celebration), then 550 for 10 min"),
    "questCompleted": (850, "quest marked complete"), "questAdded": (850, "quest added"),
    "noteRecorded": (850, "field note saved"), "workshopCreated": (850, "workshop created"),
    "statIncreased": (850, "fallback for a SPECIAL stat without its own clip (none today)"),
    "perkEarned": (850, "journal perk earned"),
    "strengthTraining": (800, "PIP-GO workout: Strength"), "running": (800, "PIP-GO workout: Run"),
    "cycling": (800, "PIP-GO workout: Cycle"), "swimming": (800, "PIP-GO workout: Swim"),
    "walking": (800, "PIP-GO workout: Walk, or the idle walk (0)"),
    "activeMotion": (800, "PIP-GO workout: Other; observed motion 450 (Motion opt-in); rotates with the built-in jump rope"),
    "meditating": (780, "PIP-GO meditation timer running"),
    "mapReading": (700, "directions opened from MAP (90 min)"),
    "radioTuning": (650, "media opened from RADIO (30 min)"),
    "standReminder": (620, "minute 50+ of a daytime hour with no stand credited"),
    "clipboard": (600, "current calendar event: work"), "medical": (600, "current calendar event: medical"),
    "celebration": (600, "current calendar event: birthday (all day)"),
    "idleScan": (600, "current calendar event: personal (draws the walk)"),
    "appInUse": (560, "app opened from INV in the last minute"),
    "sleeping": (500, "23:00–05:59 with no motion"), "resting": (400, "PIP-GO workout paused"),
    "surprise": (120, "wrist raise onto an idle STATUS: 1 in 4, ≥60 s apart, shuffle bag; a tap on Vault Boy plays the next one at once (950)"),
}
TAP_PRIORITY = 950   # a tap on Vault Boy: the surprise clip over every state but a manual override (0.9.7)
engine = src("Sources/PipGoCore/PipGoAnimationEngine.swift").replace("_", "")
rows, problems = [], []
for name, (prio, _) in TRIGGERS.items():
    if prio not in (0,) and f"priority: {prio}" not in engine:
        problems.append(f"trigger table: priority {prio} for {name} not found in the engine")
if f"priority: {TAP_PRIORITY}" not in engine:
    problems.append(f"trigger table: tap priority {TAP_PRIORITY} not found in the engine")

def check(group, moment, slot, fallback=None):
    clips = slots.get(slot)
    if clips:
        missing = [c for c in clips if c not in files_or_builtin]
        if missing: problems.append(f"{slot}: file(s) not in Design/SlotArt: {', '.join(missing)}")
        rows.append((group, moment, slot, ", ".join(clips), "owner art" if not missing else "MISSING FILE"))
    elif moment in BUILT_IN or slot in BUILT_IN:
        rows.append((group, moment, slot, "—", BUILT_IN.get(moment) or BUILT_IN[slot]))
    elif fallback and slots.get(fallback):
        problems.append(f"{slot}: no clip of its own (falls back to {fallback})")
        rows.append((group, moment, slot, "—", "fallback " + fallback))
    else:
        problems.append(f"{slot}: no clip and no fallback")
        rows.append((group, moment, slot, "—", "NONE"))

for a in cases("Sources/PipGoCore/PipGoAnimationEngine.swift", "PipGoAnimationID"):
    check("Moment", a, a)
for a in cases("Sources/PipGoCore/PipGoAchievements.swift", "PipGoAchievement"):
    check("Achievement", a, "achievement." + a, "achievementEarned")
for s in ["strength", "perception", "endurance", "charisma", "intelligence", "agility", "luck"]:
    check("SPECIAL", s, "stat." + s, "statIncreased")
for cat in re.findall(r'\("(\w+)", \[', src("Sources/PipGoCore/PipGoQuestArt.swift")):
    check("Quest", cat, "quest.category." + cat, "quest.neutral")
check("Quest", "no category", "quest.neutral")
for m in json.loads(src("Apps/PipGoWatch/Resources/module-registry.json")):
    check("App", m["name"], "app." + m["id"], "appInUse")
check("Idle", "wrist-raise surprise pool", "idleRotation")
check("Power", "boot: phosphor reveal + logo (fresh launch, Power on)", "boot")
check("Power", "power on (other clips, unused by the boot)", "powerOn")
check("Power", "power off (to clock)", "powerOff")

used = {c for v in slots.values() for c in v} - {ROPE}
unused = sorted(files - used)
known = {r[2] for r in rows} | {"idleRotation"}
stray = sorted(set(slots) - known)
if stray: problems.append("slots.json keys the app never asks for: " + ", ".join(stray))

def reached(group, moment):
    if group == "Moment": return "{} · {}".format(*TRIGGERS[moment][::-1])
    return {"Achievement": "850 · achievement earned (HealthKit history)", "SPECIAL": "850 · stat rises; also its STAT › SPECIAL detail",
            "Quest": "DATA › QUESTS beside the selected quest", "App": "560 · INV app opened; also its detail sheet",
            "Idle": "120 · wrist-raise surprise; 950 · tap on Vault Boy", "Power": "launch / clock (Settings: power animations, Reduce Motion off)"}[group]

for name in cases("Sources/PipGoCore/PipGoAnimationEngine.swift", "PipGoAnimationID"):
    if name not in TRIGGERS: problems.append(f"trigger table: {name} has no trigger entry")

notes = ["The built-in jump rope (Rope0-3, four loops, 3.2 s) is in the exercise randomizer and the wrist-raise pool; it is no longer a stopwatch mode.","`achievementEarned` and `statIncreased` are fallbacks only: every achievement and SPECIAL stat has its own clip.",
         "`idleScan` (personal calendar event) and `walking` draw the built-in walk, so a personal event looks like home.",
         "A wrist-raise surprise (120) loses to every other state; STATUS only rolls one when the plain walk is showing.",
         "A tap on Vault Boy (950) always plays the next clip of the same shuffle bag at once, over every state but a manual override.",
         "`standRingClosed` and `standReminder` share MorningRiserVaultboy."]
(ROOT / "Testing/animation-map.json").write_text(json.dumps({
    "slots": slots, "files": sorted(files), "priorities": {k: v[0] for k, v in TRIGGERS.items()},
    "triggers": {k: v[1] for k, v in TRIGGERS.items()},
    "quest_categories": {k: re.findall(r"\"(\w+)\"", v) for k, v in re.findall(r'\("(\w+)", \[([^\]]*)\]', src("Sources/PipGoCore/PipGoQuestArt.swift"))},
    "apps": [{"id": m["id"], "name": m["name"], "tab": m["tab"], "type": m["type"]}
             for m in json.loads(src("Apps/PipGoWatch/Resources/module-registry.json"))],
}, indent=1) + "\n")

out = ["# Animation coverage", "", "Generated by `tools/check-animation-coverage.py` from the sources and `Design/SlotArt/slots.json`.", "",
       f"{sum(r[4] == 'owner art' for r in rows)} of {len(rows)} moments play owner art; the rest are deliberate built-ins.", "",
       "| Group | Moment | Reached by (priority) | Slot | Clips (rotate) | Plays |", "|---|---|---|---|---|---|"]
out += [f"| {g} | {m} | {reached(g, m)} | `{s}` | {c} | {p} |" for g, m, s, c, p in rows]
out += ["", "Notes:"] + ["- " + n for n in notes]
out += ["", "Unused GIFs: " + (", ".join(unused) or "none"), "", "Problems: " + ("; ".join(problems) or "none")]
(ROOT / "Testing/ANIMATION_COVERAGE.md").write_text("\n".join(out) + "\n")
print("\n".join(out[4:5] + ["problems: " + str(len(problems))] + ["  - " + p for p in problems]))
sys.exit(1 if problems else 0)
