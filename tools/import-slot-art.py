"""Imports the owner's reference images into PIP-GO's animation slots.

Put images in Design/SlotArt/ named after a slot, e.g.  allRingsClosed.png  meditating.jpg  running_1.png running_2.png
(several numbered images, or one animated GIF/WEBP, play in order as frames; video files are not read). Valid slot names are the PipGoAnimationID cases in
Sources/PipGoCore/PipGoAnimationEngine.swift plus "jumpRope". Unknown names are reported and skipped.

Each image is processed mechanically, never redrawn: near-white backgrounds become transparent, the image is
cropped to its content, fitted inside 240x372 px (2x for the 40 mm screen), up to 96 frames per file and, unless Design/SlotArt/tint.txt
says "none", mapped to the phosphor-green screen palette. Output: Apps/PipGoWatch/OwnerArt.xcassets (generated).
Usage: python3 -I tools/import-slot-art.py   (needs Pillow; CI installs it)
"""
import json, os, re, shutil, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(os.environ.get("PIPGO_SLOTART", ROOT / "Design/SlotArt"))
OUT = ROOT / "Apps/PipGoWatch/OwnerArt.xcassets"
MANIFEST = ROOT / "Apps/PipGoWatch/Resources/owner-art.json"
EXTRA_SLOTS = ({"boot", "jumpRope", "powerOn", "powerOff", "idleRotation", "quest.neutral", "levelUp"}
               | {"stat." + s for s in ("strength", "perception", "endurance", "charisma", "intelligence", "agility", "luck")}
               | {"quest.category." + c for c in ("fitness", "health", "study", "work", "errands", "travel", "home", "social")})
W, H = 240, 372          # sharp on the 40 mm SE (324x394 px) for STATUS and full-screen power animations
MAX_FRAMES = int(os.environ.get("PIPGO_MAX_FRAMES", "96"))

def slots():
    engine = (ROOT / "Sources/PipGoCore/PipGoAnimationEngine.swift").read_text()
    block = engine.split("public enum PipGoAnimationID", 1)[1].split("}", 1)[0]
    moments = set(re.findall(r"case (\w+)", block))
    achievements = (ROOT / "Sources/PipGoCore/PipGoAchievements.swift").read_text()
    ach_block = achievements.split("public enum PipGoAchievement", 1)[1].split("public var id", 1)[0]
    ach = {"achievement." + n for line in re.findall(r"case ([\w, ]+)", ach_block) for n in re.split(r",\s*", line.strip()) if n}
    apps = {"app." + m["id"] for m in json.loads((ROOT / "Apps/PipGoWatch/Resources/module-registry.json").read_text())}
    return moments | EXTRA_SLOTS | ach | apps

def frames(path, limit=None):
    """(frames, seconds per frame). Animated GIF/WEBP frames are evenly sampled down to `limit`; the interval is
    stretched so the sampled loop keeps the original total duration."""
    from PIL import Image, ImageSequence
    limit = limit or MAX_FRAMES
    img = Image.open(path)
    if getattr(img, "n_frames", 1) <= 1:
        return [img.convert("RGBA")], 0.5
    seq, total = [], 0
    for f in ImageSequence.Iterator(img):
        seq.append(f.convert("RGBA"))
        total += f.info.get("duration", 100) or 100
    # watchOS draws at most ~25 frames a second here (40 ms). A GIF authored faster keeps its authored speed by
    # dropping evenly spaced frames rather than slowing every frame down (e.g. 90 × 30 ms stays 2.7 s, not 3.6 s).
    limit = max(2, min(limit, int(total / 40)))
    if len(seq) > limit:
        seq = [seq[round(i * (len(seq) - 1) / (limit - 1))] for i in range(limit)]
    return seq, total / 1000 / len(seq)

def border_color(img):
    """Most common colour on the frame border: the backdrop of screen-captured GIFs (e.g. #333333)."""
    from collections import Counter
    rgba = img.convert("RGBA"); w, h = rgba.size; px = rgba.load()
    edge = [px[x, y] for x in range(0, w, 3) for y in (0, h - 1)] + [px[x, y] for y in range(0, h, 3) for x in (0, w - 1)]
    colour, count = Counter(p[:3] for p in edge if p[3] > 0).most_common(1)[0] if any(p[3] for p in edge) else ((0, 0, 0), 0)
    return colour if count >= len(edge) * 0.6 else None

def clear_background(img, backdrop=None, tolerance=22):
    """Backdrop colour (from the border) becomes transparent everywhere; near-white becomes transparent only where it
    is connected to the image edge (a white background), so the figure's own white fills stay solid like the walk
    frames. Existing transparency is kept."""
    from PIL import ImageDraw, ImageOps
    img = ImageOps.exif_transpose(img).convert("RGBA")
    w, h = img.size
    rgb = img.convert("RGB")
    alpha = img.getchannel("A")
    px, ap = rgb.load(), alpha.load()
    MARK = (255, 0, 255)
    def near_white(c): return min(c) > 236
    def is_backdrop(c): return bool(backdrop) and all(abs(c[i] - backdrop[i]) <= tolerance for i in range(3))
    edge = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    for xy in edge:
        c = px[xy]
        if c != MARK and ap[xy] and near_white(c):
            ImageDraw.floodfill(rgb, xy, MARK, thresh=tolerance)
    for y in range(h):
        for x in range(w):
            if ap[x, y] and (px[x, y] == MARK or is_backdrop(px[x, y])):
                ap[x, y] = 0
    out = img.copy()
    out.putalpha(alpha)
    return out

def union_box(images):
    """One crop box covering every frame (widest arm swing, longest stride), so all frames share scale and anchor."""
    boxes = [im.getbbox() for im in images if im.getbbox()]
    if not boxes: return None
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))

def still_index(images):
    """Frame with the widest separation in the bottom band (feet) - the clearest stride for Reduce Motion."""
    best, best_i = -1, 0
    for i, im in enumerate(images):
        a = im.getchannel("A"); bb = a.getbbox()
        if not bb: continue
        band = a.crop((0, max(bb[1], bb[3] - max(4, (bb[3] - bb[1]) // 8)), im.width, bb[3]))
        cols = [x for x in range(band.width) if band.crop((x, 0, x + 1, band.height)).getbbox()]
        span = (cols[-1] - cols[0]) if cols else 0
        if span > best: best, best_i = span, i
    return best_i

def process(img, tint, box):
    from PIL import Image, ImageOps
    if box: img = img.crop(box)
    scale = min(W / img.width, H / img.height)
    img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.LANCZOS)
    if tint:
        # Same look as the built-in walk frames (white-and-black art drawn with colorMultiply(#00E700)): light fills
        # -> full #00E700, dark line art -> near black. The figure reads as a solid green body with dark outlines.
        alpha = img.getchannel("A")
        lum = ImageOps.grayscale(img.convert("RGB"))
        g = lum.point(lambda v: int(round(0xE7 * v / 255)))
        zero = lum.point(lambda v: 0)
        img = Image.merge("RGBA", (zero, g, zero, alpha))
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    canvas.paste(img, ((W - img.width) // 2, H - img.height), img)   # one bottom-centre anchor for every frame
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
        m = re.fullmatch(r"([A-Za-z][A-Za-z.\-]*?)(?:_(\d+))?", stem)
        if m and m.group(1) in valid:
            if m.group(1) in plan and stem not in mapped and not m.group(2):
                plan[m.group(1)].append([f])
            elif m.group(1) not in plan:
                plan[m.group(1)] = [[g for s2, g in sorted(files.items()) if re.fullmatch(re.escape(m.group(1)) + r"(?:_\d+)?", s2)]]
            mapped.add(stem)
    for stem in files:
        if stem not in mapped: print(f"UNUSED {stem}: not in slots.json and not named after a slot")
    manifest = {"slots": {}}
    if plan:
        try:
            import PIL  # noqa: F401
        except ImportError:
            print("import-slot-art: Pillow is required (pip install pillow)"); return 1
    imported = {}   # source stem(s) -> variant entry; each file is imported once and shared by every slot using it
    for slot, variants in sorted(plan.items()):
        out = []
        for group in variants:
            key = "+".join(f.stem for f in group)
            if key not in imported:
                prefix = "art" + re.sub(r"[^A-Za-z0-9]", "", key) + "_"
                images, interval = [], 0.5
                for f in group:
                    seq, interval = frames(f)
                    images += seq
                backdrop = border_color(images[0]) if images else None
                images = [clear_background(im, backdrop) for im in images[:MAX_FRAMES]]
                box = union_box(images)
                still = still_index(images)
                for index, im in enumerate(images):
                    name = f"{prefix}{index}"
                    folder = OUT / f"{name}.imageset"; folder.mkdir()
                    process(im, tint, box).save(folder / f"{name}.png", optimize=True)
                    (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "2x"}],
                                                                      "info": {"author": "xcode", "version": 1}}))
                imported[key] = {"prefix": prefix, "frames": len(images), "interval": round(interval, 4), "still": still,
                                 "source": ", ".join(f.name for f in group)}
                print(f"IMPORTED {', '.join(f.name for f in group)}: {len(images)} frame(s) @ {interval:.3f}s, "
                      f"loop {len(images) * interval:.2f}s, backdrop {('#%02X%02X%02X' % backdrop) if backdrop else 'none'} removed, "
                      f"box {box}, still {still}{' (tinted)' if tint else ''}")
            out.append(imported[key])
        manifest["slots"][slot] = out
        print(f"SLOT {slot}: " + " | ".join(v["source"] for v in out))
    total = sum(1 for _ in OUT.glob("*.imageset"))
    size = sum(p.stat().st_size for p in OUT.rglob("*.png"))
    print(f"frames: {total} images, {size / 1e6:.1f} MB before asset compilation")
    MANIFEST.write_text(json.dumps(manifest, indent=1, sort_keys=True))
    print(f"manifest: {len(manifest['slots'])} slot(s), {sum(len(v) for v in manifest['slots'].values())} variant(s)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
