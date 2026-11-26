"""Imports the owner's reference images into PIP-GO's animation slots.

Put images in Design/SlotArt/ named after a slot, e.g.  allRingsClosed.png  meditating.jpg  running_1.png running_2.png
(several numbered images, or one animated GIF/WEBP, play in order as frames; video files are not read). Valid slot names are the PipGoAnimationID cases in
Sources/PipGoCore/PipGoAnimationEngine.swift plus "jumpRope". Unknown names are reported and skipped.

Each image is processed mechanically, never redrawn: near-white backgrounds become transparent, the image is
cropped to its content, fitted inside 160x248 px (the size of the walk frames) and, unless Design/SlotArt/tint.txt
says "none", mapped to the phosphor-green screen palette. Output: Apps/PipGoWatch/OwnerArt.xcassets (generated).
Usage: python3 -I tools/import-slot-art.py   (needs Pillow; CI installs it)
"""
import json, re, shutil, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
import os
SRC = Path(os.environ.get("PIPGO_SLOTART", ROOT / "Design/SlotArt"))
OUT = ROOT / "Apps/PipGoWatch/OwnerArt.xcassets"
MANIFEST = ROOT / "Apps/PipGoWatch/Resources/owner-art.json"
EXTRA_SLOTS = {"jumpRope", "powerOn", "powerOff", "idleRotation"}
W, H = 160, 248

def slots():
    engine = (ROOT / "Sources/PipGoCore/PipGoAnimationEngine.swift").read_text()
    block = engine.split("public enum PipGoAnimationID", 1)[1].split("}", 1)[0]
    return set(re.findall(r"case (\w+)", block)) | EXTRA_SLOTS

def frames(path, limit=24):
    """(frames, seconds per frame). Animated GIF/WEBP frames are evenly sampled down to `limit`; the interval is
    stretched so the sampled loop keeps the original total duration."""
    from PIL import Image, ImageSequence
    img = Image.open(path)
    if getattr(img, "n_frames", 1) <= 1:
        return [img.convert("RGBA")], 0.5
    seq, total = [], 0
    for f in ImageSequence.Iterator(img):
        seq.append(f.convert("RGBA"))
        total += f.info.get("duration", 100) or 100
    if len(seq) > limit:
        seq = [seq[round(i * (len(seq) - 1) / (limit - 1))] for i in range(limit)]
    return seq, max(0.04, total / 1000 / len(seq))

def process(img, tint):
    from PIL import Image, ImageOps
    img = ImageOps.exif_transpose(img).convert("RGBA")
    px = img.load()
    for y in range(img.height):            # near-white background -> transparent (keeps existing alpha)
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a and min(r, g, b) > 236:
                px[x, y] = (r, g, b, 0)
    box = img.getbbox()
    if box: img = img.crop(box)
    scale = min(W / img.width, H / img.height)
    img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.LANCZOS)
    if tint:
        alpha = img.getchannel("A")
        lum = ImageOps.grayscale(img.convert("RGB"))
        # dark lines -> bright phosphor, light fills -> mid phosphor, matching the tinted walk frames
        g = lum.point(lambda v: 255 - int(v * 0.55))
        r = g.point(lambda v: int(v * 0.25)); b = g.point(lambda v: int(v * 0.32))
        img = Image.merge("RGBA", (r, g, b, alpha))
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    canvas.paste(img, ((W - img.width) // 2, H - img.height), img)
    return canvas

def main():
    if OUT.exists(): shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    (OUT / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}))
    MANIFEST.write_text(json.dumps({"slots": {}}))
    if not SRC.exists():
        print("import-slot-art: no Design/SlotArt folder; nothing to import"); return 0
    tint = not ((SRC / "tint.txt").exists() and (SRC / "tint.txt").read_text().strip().lower() == "none")
    valid = slots()
    files = {f.stem: f for f in sorted(SRC.iterdir()) if f.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp", ".gif")}
    # slot -> list of variants; each variant is a list of files played in order
    plan = {}
    mapping_file = SRC / "slots.json"
    mapped = set()
    if mapping_file.exists():
        for slot, names in json.loads(mapping_file.read_text()).items():
            if slot.startswith("_"): continue
            if slot not in valid:
                print(f"SKIP mapping '{slot}': unknown slot"); continue
            for name in ([names] if isinstance(names, str) else names):
                f = files.get(Path(name).stem)
                if not f: print(f"MISSING {slot}: no uploaded file named {name}"); continue
                plan.setdefault(slot, []).append([f]); mapped.add(f.stem)
    for stem, f in files.items():         # files named after a slot (slot.gif, slot_1.png, ...) still work
        m = re.fullmatch(r"([A-Za-z]+)(?:_(\d+))?", stem)
        if m and m.group(1) in valid:
            if m.group(1) in plan and stem not in mapped and not m.group(2):
                plan[m.group(1)].append([f])
            elif m.group(1) not in plan:
                plan[m.group(1)] = [[g for s2, g in sorted(files.items()) if re.fullmatch(m.group(1) + r"(?:_\d+)?", s2)]]
            mapped.add(stem)
    for stem in files:
        if stem not in mapped: print(f"UNUSED {stem}: not in slots.json and not named after a slot")
    manifest = {"slots": {}}
    if plan:
        try:
            import PIL  # noqa: F401
        except ImportError:
            print("import-slot-art: Pillow is required (pip install pillow)"); return 1
    for slot, variants in sorted(plan.items()):
        out = []
        for k, group in enumerate(variants):
            prefix = slot if k == 0 else f"{slot}V{k}_"
            images, interval = [], 0.5
            for f in group:
                seq, interval = frames(f)
                images += seq
            images = images[:24]
            for index, im in enumerate(images):
                name = f"{prefix}{index}"
                folder = OUT / f"{name}.imageset"; folder.mkdir()
                process(im, tint).save(folder / f"{name}.png")
                (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
                                                                  "info": {"author": "xcode", "version": 1}}))
            out.append({"prefix": prefix, "frames": len(images), "interval": round(interval, 4), "source": ", ".join(f.name for f in group)})
            print(f"IMPORTED {slot} v{k}: {len(images)} frame(s) @ {interval:.3f}s from {', '.join(f.name for f in group)}{' (tinted)' if tint else ''}")
        manifest["slots"][slot] = out
    MANIFEST.write_text(json.dumps(manifest, indent=1, sort_keys=True))
    print(f"manifest: {len(manifest['slots'])} slot(s), {sum(len(v) for v in manifest['slots'].values())} variant(s)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
