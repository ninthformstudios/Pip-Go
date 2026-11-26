"""Imports the owner's reference images into PIP-GO's animation slots.

Put images in Design/SlotArt/ named after a slot, e.g.  allRingsClosed.png  meditating.jpg  running_1.png running_2.png
(several numbered images for one slot play in order as frames). Valid slot names are the PipGoAnimationID cases in
Sources/PipGoCore/PipGoAnimationEngine.swift plus "jumpRope". Unknown names are reported and skipped.

Each image is processed mechanically, never redrawn: near-white backgrounds become transparent, the image is
cropped to its content, fitted inside 160x248 px (the size of the walk frames) and, unless Design/SlotArt/tint.txt
says "none", mapped to the phosphor-green screen palette. Output: Apps/PipGoWatch/OwnerArt.xcassets (generated).
Usage: python3 -I tools/import-slot-art.py   (needs Pillow; CI installs it)
"""
import json, re, shutil, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Design/SlotArt"
OUT = ROOT / "Apps/PipGoWatch/OwnerArt.xcassets"
W, H = 160, 248

def slots():
    engine = (ROOT / "Sources/PipGoCore/PipGoAnimationEngine.swift").read_text()
    block = engine.split("public enum PipGoAnimationID", 1)[1].split("}", 1)[0]
    return set(re.findall(r"case (\w+)", block)) | {"jumpRope"}

def process(path, tint):
    from PIL import Image, ImageOps
    img = Image.open(path)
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
    if not SRC.exists():
        print("import-slot-art: no Design/SlotArt folder; nothing to import"); return 0
    tint = not ((SRC / "tint.txt").exists() and (SRC / "tint.txt").read_text().strip().lower() == "none")
    valid = slots()
    groups = {}
    for f in sorted(SRC.iterdir()):
        if f.suffix.lower() not in (".png", ".jpg", ".jpeg", ".webp", ".gif"): continue
        m = re.fullmatch(r"([A-Za-z]+)(?:_(\d+))?", f.stem)
        if not m or m.group(1) not in valid:
            print(f"SKIP {f.name}: unknown slot. Valid: {', '.join(sorted(valid))}"); continue
        groups.setdefault(m.group(1), []).append((int(m.group(2) or 0), f))
    if not groups:
        print("import-slot-art: no slot images found"); return 0
    try:
        import PIL  # noqa: F401
    except ImportError:
        print("import-slot-art: Pillow is required (pip install pillow)"); return 1
    for slot, files in sorted(groups.items()):
        for index, (_, f) in enumerate(sorted(files)[:24]):
            name = f"{slot}{index}"
            folder = OUT / f"{name}.imageset"; folder.mkdir()
            process(f, tint).save(folder / f"{name}.png")
            (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
                                                              "info": {"author": "xcode", "version": 1}}))
        print(f"IMPORTED {slot}: {len(files[:24])} frame(s){' (tinted)' if tint else ''}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
