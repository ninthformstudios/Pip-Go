"""Traces every uploaded clip: Design/SlotArt file -> slots.json -> importer/packaged manifest -> what plays it.
Writes Testing/ART_TRACE.md. Numbers and names only; no images are read beyond metadata.
Usage: python3 -I tools/trace-art.py [path/to/owner-art.json or .ipa]"""
import json, re, sys, zipfile
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parent.parent
SA = ROOT / "Design/SlotArt"
slots = {k: (v if isinstance(v, list) else [v]) for k, v in json.loads((SA / "slots.json").read_text()).items() if not k.startswith("_")}
files = {p.stem: p for p in sorted(SA.iterdir()) if p.suffix.lower() in (".gif", ".png", ".jpg", ".jpeg", ".webp")}
modules = {m["id"]: m for m in json.loads((ROOT / "Apps/PipGoWatch/Resources/module-registry.json").read_text())}

packaged = {}
src = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT / "Testing/ci-evidence/apps/PIP-GO-health-unsigned.ipa"
if src.suffix == ".ipa" and src.exists():
    z = zipfile.ZipFile(src); name = next(n for n in z.namelist() if n.endswith("Watch/PIP-GO.app/owner-art.json"))
    packaged = json.loads(z.read(name))["slots"]
elif src.exists():
    packaged = json.loads(src.read_text())["slots"]

# What can actually play each slot (from the app code), and when.
T = {
 "walking": ("STATUS default idle loop (replaces the built-in walk)", "always"),
 "idleRotation": ("STATUS surprise pool on an occasional wrist raise (1 in 4, >=60 s apart); also 'Rotate idle animations' setting", "always"),
 "powerOn": ("Launch, and return to the clock after the On-return time", "always"),
 "powerOff": ("Closing the terminal with the time strip / footer", "always"),
 "running": ("Run workout, or motion opt-in detects running", "conditional"),
 "cycling": ("Cycle workout, or motion opt-in", "conditional"),
 "swimming": ("Swim workout", "conditional"),
 "strengthTraining": ("Strength workout", "conditional"),
 "activeMotion": ("'Other' workout", "conditional"),
 "jumpRope": ("Jump-rope activity timer", "conditional"),
 "resting": ("Paused workout, or motion opt-in stationary", "conditional"),
 "sleeping": ("23:00-05:59 when not moving", "always"),
 "clipboard": ("Calendar animations (opt-in): work event", "conditional"),
 "medical": ("Calendar animations (opt-in): medical event", "conditional"),
 "celebration": ("Calendar animations (opt-in): birthday", "conditional"),
 "idleScan": ("Calendar animations (opt-in): personal/other event", "conditional"),
 "mapReading": ("90 min after Directions in MAP", "always"),
 "radioTuning": ("30 min after audio / Now Playing in RADIO", "always"),
 "lowBatteryWarning": ("Battery <= 10 %", "always"),
 "moveRingClosed": ("Move ring closes (Health build)", "health"), "exerciseRingClosed": ("Exercise ring closes (Health build)", "health"),
 "standRingClosed": ("Stand ring closes (Health build)", "health"), "allRingsClosed": ("All rings closed (Health build)", "health"),
 "standReminder": (":50 with no stand this hour (Health build)", "health"),
 "meditating": ("PIP-GO meditation timer running", "always"), "meditationComplete": ("Meditation finished", "always"),
 "achievementEarned": ("Achievement without its own clip", "conditional"),
 "appInUse": ("Opened app without its own clip", "always"),
 "questCompleted": ("Quest completed in DATA", "always"), "questAdded": ("New quest saved", "always"),
 "noteRecorded": ("Field note saved", "always"), "workshopCreated": ("Workshop created", "always"),
 "statIncreased": ("SPECIAL stat rises without its own clip", "always"), "perkEarned": ("Perk earned; PERKS detail", "always"),
 "quest.neutral": ("DATA > QUESTS: quests with no category match", "always"),
}
def trigger(slot):
    if slot in T: return T[slot]
    if slot.startswith("app."): return (f"Open {modules.get(slot[4:], {}).get('name', slot[4:])} in PIP-GO (header + STATUS 1 min)", "always")
    if slot.startswith("achievement."): return ("Achievement " + slot.split(".", 1)[1] + (" (meditation)" if "calm" in slot.lower() else " (Health build)"), "always" if "calm" in slot.lower() else "health")
    if slot.startswith("stat."): return (f"SPECIAL {slot[5:].title()} rises; SPECIAL detail", "always")
    if slot.startswith("quest.category."): return (f"DATA > QUESTS: quests in category '{slot.split('.')[-1]}' (beside the title)", "always")
    return ("no code path plays this slot", "unreachable")

lines = ["# Clip trace", "", f"Source manifest: `{src.relative_to(ROOT) if src.exists() else 'none'}`", ""]
rows, issues = [], []
for stem, p in files.items():
    im = Image.open(p); n = getattr(im, "n_frames", 1)
    total = 0
    for i in range(n): im.seek(i); total += im.info.get("duration", 100) or 100
    mapped = sorted(k for k, v in slots.items() if stem in v)
    pk = sorted(k for k, vs in packaged.items() if any(v["source"].startswith(p.name) or v["source"] == p.name for v in vs))
    frames = next((v["frames"] for vs in packaged.values() for v in vs if v["source"] == p.name), None)
    reach = [(k,) + trigger(k) for k in mapped]
    ok = [r for r in reach if r[2] != "unreachable"]
    status = "unused (not in slots.json)" if not mapped else ("not packaged" if packaged and not pk else ("unreachable" if not ok else "reachable"))
    if status != "reachable": issues.append(f"- **{p.name}**: {status}")
    rows.append(f"| {p.name} | {n} / {total/1000:.2f} s | {len(mapped)} | {frames if frames is not None else '-'} | {status} | " +
                "; ".join(f"`{k}`" + ("" if w == "always" else f" ({w})") for k, _, w in reach[:6]) + (" …" if len(reach) > 6 else "") + " |")
lines += [f"Files: {len(files)} · mapped: {sum(1 for s in files if any(s in v for v in slots.values()))} · slots in slots.json: {len(slots)} · packaged slots: {len(packaged)}", "",
          "| File | Frames / loop | Slots | Packaged frames | Status | Plays for (first 6) |", "|---|---|---|---|---|---|"] + rows
missing = sorted({f for v in slots.values() for f in v if f not in files})
unreach = sorted(k for k in slots if trigger(k)[1] == "unreachable")
dups = {k: v for k, v in slots.items() if len(v) != len(set(v))}
lines += ["", "## Issues", ""] + (issues or ["- none"])
lines += [f"- slots.json names a file that is not uploaded: {', '.join(missing)}" if missing else "- no missing files"]
lines += [f"- slots with no code path: {', '.join(unreach)}" if unreach else "- every mapped slot has a code path"]
lines += [f"- duplicated entries in a slot: {dups}" if dups else "- no duplicated entries"]
opaque, capped = [], []
for stem, p in files.items():
    im = Image.open(p)
    if im.info.get("transparency") is None and im.mode != "RGBA": opaque.append(p.name)
    if getattr(im, "n_frames", 1) > 96: capped.append(f"{p.name} ({im.n_frames})")
lines += ["", "## Diagnosed", "",
  f"- {len(opaque)} of {len(files)} files have an opaque backdrop (screen captures, mostly #333333). Before this pass the importer only keyed out near-white, so they packaged as tinted rectangles and every Reduce-Motion still fell back to frame 0. Fixed: the importer now keys out each file's border colour.",
  f"- {len(capped)} files exceed the 96-frame cap and are sampled evenly with the loop length preserved: {', '.join(capped)}.",
  "- `idleRotation` clips reached STATUS only through the 'Rotate idle animations' setting (off by default). Fixed: they are now the wrist-raise surprise pool.",
  "- `walking` is not mapped: STATUS uses the built-in 8-frame walk (Walk0-7, 150 ms). Map a clip to `walking` to replace it.",
  "- The 0.4.1 HTML exporter (Prototype/scripts/export_preview.py) embeds only the walk (8 PNG) and endurance (4 PNG) frames; the event preview is now generated from the same packaged manifest as the watch app."]
(ROOT / "Testing/ART_TRACE.md").write_text("\n".join(lines) + "\n")
print("\n".join(lines[:6] + lines[-6:]))
