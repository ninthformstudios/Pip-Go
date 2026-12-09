"""Imports the owner's reference images into PIP-GO's animation slots.

Put images in Design/SlotArt/ named after a slot, e.g.  allRingsClosed.png  meditating.jpg  running_1.png running_2.png
(several numbered images, or one animated GIF/WEBP, play in order as frames; video files are not read). Valid slot names are the PipGoAnimationID cases in
Sources/PipGoCore/PipGoAnimationEngine.swift plus "jumpRope". Unknown names are reported and skipped.

Each image is processed mechanically, never redrawn: near-white backgrounds become transparent, up to 96 frames per
file and, unless Design/SlotArt/tint.txt says "none", mapped to the phosphor-green screen palette.

Size: a file listed in slots.json "_figure" is scaled by Vault Boy himself, so he is the same size as in the walk
whatever else is in the scene: "height" is his height in the file's pixels if he stood up straight (hair to feet),
"box" [x0, y0, x1, y1] the part of the scene to show (his feet at its bottom; props outside it are cropped) and
"centerX" where he stands (small previews centre on him). He is drawn at FIGURE_SCALE (88%) of the figure area's
height, like the walk, leaving room above him; only if the box is taller or wider than that leaves room for (a crowd
behind him, the power armour) is he scaled down, just enough to keep it; the log prints his size as a percentage of
the walk's. "scene": true fits the whole box instead. Other files, and every file on the full-screen boot/power slots, are cropped to their content and fitted
inside 240x372 px as a whole scene. Output: Apps/PipGoWatch/OwnerArt.xcassets (generated).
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
# Figure-scaled clips only play in the STATUS figure area (~91-116 pt tall) and smaller previews, never full screen,
# so their canvas is FH px tall (2x for up to 124 pt). Vault Boy in the walk frames fills the walk's crop box (hair to
# feet, 234 of its 238 px), and STATUS draws that box and every clip's canvas at the same height, so a figure-scaled
# clip makes him FIGURE px tall on its canvas.
FH = 248
FIGURE = FH * 234 / 238
# Vault Boy's one size: 88% of the figure area's height, in the walk, the clips and the stand-in alike (matches
# PipGoOwnerArt.figureScale in Sources/PipGoCore/PipGoOwnerArt.swift; a unit test keeps the two equal). The 12% above
# his head is room for what he holds up or who stands behind him, so most clips show him at exactly this size.
FIGURE_SCALE = 0.88
# Widest canvas: STATUS draws every clip at the figure area's full height, never narrowed to the width (that made each
# clip a different size). 1.45 x 116 pt = 168 pt on the 162 pt wide 40 mm screen: at most 3 pt of edge each side.
MAX_W = round(FH * 1.45)
SCENE_SLOTS = {"boot", "powerOn", "powerOff"}   # full-screen clips keep the whole scene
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

def tinted(img):
    """Same scheme as the built-in walk frames: white-and-black art the app colours at draw time with
    colorMultiply(the theme's phosphor), so light fills become full green (or New Vegas amber) and dark line art
    stays near black. Frames are stored as grey (luminance) with alpha; the manifest marks them "mono"."""
    from PIL import Image, ImageOps
    alpha = img.getchannel("A")
    lum = ImageOps.grayscale(img.convert("RGB"))
    return Image.merge("RGBA", (lum, lum, lum, alpha))

def process(img, tint, box, centred=False):
    """Whole scene: cropped to the content of every frame and fitted inside W x H. Bottom-anchored for STATUS
    (feet on the ground line); centred for the full-screen boot and power screens."""
    from PIL import Image
    if box: img = img.crop(box)
    scale = min(W / img.width, H / img.height)
    img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.LANCZOS)
    if tint: img = tinted(img)
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    top = (H - img.height) // 2 if centred else H - img.height   # one anchor for every frame
    canvas.paste(img, ((W - img.width) // 2, top), img)
    return canvas

def figure_layout(spec):
    """(scale, canvas width, Vault Boy's height as a fraction of the walk's) for a "_figure" entry. "scene": true
    fills the figure area with the whole box instead (the rocket ride: Vault Boy is small in his own scene)."""
    x0, y0, x1, y1 = spec["box"]
    fit = min(FH / (y1 - y0), MAX_W / (x1 - x0))
    k = fit if spec.get("scene") else min(FIGURE_SCALE * FIGURE / spec["height"], fit)
    return k, max(1, round((x1 - x0) * k)), k * spec["height"] / (FIGURE_SCALE * FIGURE)

def process_figure(img, tint, spec, k, width):
    """Vault Boy at the walk's size: the box (feet at its bottom) scaled by k onto a width x FH canvas, bottom-aligned."""
    from PIL import Image
    x0, y0, x1, y1 = spec["box"]
    img = img.crop((x0, y0, x1, y1))           # parts of the box outside the file come back transparent
    img = img.resize((width, max(1, round((y1 - y0) * k))), Image.LANCZOS)
    if tint: img = tinted(img)
    canvas = Image.new("RGBA", (width, FH), (0, 0, 0, 0))
    canvas.paste(img, (0, FH - img.height), img)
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
    figures = {}
    if mapping_file.exists():
        mapping = json.loads(mapping_file.read_text())
        figures = {k: v for k, v in mapping.get("_figure", {}).items() if not k.startswith("_")}
        for stem in figures:
            if stem not in files: print(f"MISSING _figure: no uploaded file named {stem}")
        for slot, names in mapping.items():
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
    imported = {}   # (source stem(s), size mode) -> variant entry; each is imported once and shared by every slot using it
    sizes = {}
    for slot, variants in sorted(plan.items()):
        out = []
        for group in variants:
            stems = "+".join(f.stem for f in group)
            screen = slot in SCENE_SLOTS                     # full screen: whole scene, centred
            spec = figures.get(stems) if not screen else None
            key = stems + ("#screen" if screen else "")
            if key not in imported:
                prefix = "art" + re.sub(r"[^A-Za-z0-9]", "", stems) + ("Full_" if screen else "_")
                images, interval = [], 0.5
                for f in group:
                    seq, interval = frames(f)
                    images += seq
                backdrop = border_color(images[0]) if images else None
                images = [clear_background(im, backdrop) for im in images[:MAX_FRAMES]]
                box = union_box(images)
                still = still_index(images)
                if spec:
                    k, width, size = figure_layout(spec)
                    height = FH
                    x0, _, x1, _ = spec["box"]
                    centre = min(1, max(0, (spec.get("centerX", (x0 + x1) / 2) - x0) / (x1 - x0)))
                else:
                    width, height, size, centre = W, H, None, 0.5
                for index, im in enumerate(images):
                    name = f"{prefix}{index}"
                    folder = OUT / f"{name}.imageset"; folder.mkdir()
                    frame = process_figure(im, tint, spec, k, width) if spec else process(im, tint, box, centred=screen)
                    frame.save(folder / f"{name}.png", optimize=True)
                    (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "2x"}],
                                                                      "info": {"author": "xcode", "version": 1}}))
                imported[key] = {"prefix": prefix, "frames": len(images), "interval": round(interval, 4), "still": still,
                                 "source": ", ".join(f.name for f in group), "aspect": round(width / height, 4),
                                 "figureX": round(centre, 3), "mono": bool(tint)}
                if size is not None:
                    imported[key]["figure"] = round(size, 2)
                    sizes[stems] = size
                print(f"IMPORTED {', '.join(f.name for f in group)}: {len(images)} frame(s) @ {interval:.3f}s, "
                      f"loop {len(images) * interval:.2f}s, backdrop {('#%02X%02X%02X' % backdrop) if backdrop else 'none'} removed, "
                      + (f"Vault Boy {size:.0%} of the walk's height, canvas {width}x{height}" if spec else f"whole scene {box} fitted in {W}x{H}")
                      + f", still {still}{' (tinted)' if tint else ''}")
            out.append(imported[key])
        manifest["slots"][slot] = out
        print(f"SLOT {slot}: " + " | ".join(v["source"] for v in out))
    if sizes:
        print("FIGURE SIZE (Vault Boy's height vs the walk, figure-scaled clips): "
              + ", ".join(f"{s} {v:.0%}" for s, v in sorted(sizes.items(), key=lambda kv: kv[1])))
    total = sum(1 for _ in OUT.glob("*.imageset"))
    size = sum(p.stat().st_size for p in OUT.rglob("*.png"))
    print(f"frames: {total} images, {size / 1e6:.1f} MB before asset compilation")
    MANIFEST.write_text(json.dumps(manifest, indent=1, sort_keys=True))
    print(f"manifest: {len(manifest['slots'])} slot(s), {sum(len(v) for v in manifest['slots'].values())} variant(s)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
