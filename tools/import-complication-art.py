"""Cuts the owner's complication sprite sheet into the six complication images.

Design/ComplicationArt/sheet.webp (or .png): a 3 x 2 sheet of green line art on cream, transparent between sprites.
Top row: Terminal, Status, Inventory. Bottom row: Data, Maps, Radio.

Each sprite is processed mechanically, never redrawn: the sheet is split at the transparent gaps, each sprite is
cropped to its ink, the cream fill becomes transparent and the green ink opaque (a template image: WidgetKit colours
it phosphor green, or the face's accent colour on tinted faces), the lines are thickened a little so they survive
24-44 pt complications, and the result is centred on a square canvas with a margin so nothing touches the edge.
Output: Apps/PipGoComplication/ComplicationArt.xcassets (committed; small).
Usage: python3 -I tools/import-complication-art.py   (needs Pillow and numpy)
"""
import json, shutil, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Design/ComplicationArt"
OUT = ROOT / "Apps/PipGoComplication/ComplicationArt.xcassets"
NAMES = [["terminal", "stat", "inv"], ["data", "map", "radio"]]
SIZE = 128            # px; complications draw it at most ~44 pt (88 px) tall on 2x screens
MARGIN = 0.06         # empty border on each side of the square canvas
FILL = 0.0            # the cream fill is left out: even 15% drew a grey box behind each sprite on the watch face
INK_LUM, PAPER_LUM = 0.30, 0.93


def runs(flags):
    out, start = [], None
    for i, f in enumerate(list(flags) + [False]):
        if f and start is None: start = i
        if not f and start is not None: out.append((start, i - 1)); start = None
    return out


def main():
    from PIL import Image, ImageFilter
    import numpy as np
    sheet = next((p for p in (SRC / "sheet.webp", SRC / "sheet.png") if p.exists()), None)
    if sheet is None:
        print("import-complication-art: no Design/ComplicationArt/sheet.webp; nothing to import"); return 0
    im = Image.open(sheet).convert("RGBA")
    opaque = np.asarray(im)[..., 3] > 16
    white = Image.new("RGBA", im.size, (255, 255, 255, 255)); white.alpha_composite(im)
    rgb = np.asarray(white.convert("RGB")).astype(float) / 255
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    ink = np.clip((PAPER_LUM - lum) / (PAPER_LUM - INK_LUM), 0, 1)
    alpha = np.where(opaque, np.maximum(ink, FILL), 0.0)

    row_spans = [r for r in runs(opaque.any(1)) if r[1] - r[0] > 40]
    if len(row_spans) != 2:
        print(f"import-complication-art: expected 2 rows of sprites, found {row_spans}"); return 1
    if OUT.exists(): shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    (OUT / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2))
    for names, (y0, y1) in zip(NAMES, row_spans):
        cols = [r for r in runs(opaque[y0:y1 + 1].any(0)) if r[1] - r[0] > 40]
        if len(cols) != len(names):
            print(f"import-complication-art: expected {len(names)} sprites in rows {y0}-{y1}, found {cols}"); return 1
        for name, (x0, x1) in zip(names, cols):
            a = alpha[y0:y1 + 1, x0:x1 + 1]
            ys, xs = np.nonzero(a > 0.05)
            a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            h, w = a.shape
            side = int(max(w, h) / (1 - 2 * MARGIN))
            canvas = np.zeros((side, side))
            oy, ox = (side - h) // 2, (side - w) // 2
            canvas[oy:oy + h, ox:ox + w] = a
            mask = Image.fromarray((canvas * 255).astype("uint8"), "L")
            # Thicken the lines by one source pixel each side so the thinnest ones survive the downscale.
            mask = mask.filter(ImageFilter.MaxFilter(3))
            mask = mask.resize((SIZE, SIZE), Image.LANCZOS)
            # White lines on black, with the same alpha: the art is in the alpha channel and in the brightness, so
            # it draws the same whether a renderer uses alpha (as it should) or brightness (transparent pixels used
            # to be white, which a tinted watch face drew as a solid square).
            sprite = Image.merge("RGBA", (mask, mask, mask, mask))
            folder = OUT / f"complication.{name}.imageset"
            folder.mkdir()
            sprite.save(folder / f"{name}.png", optimize=True)
            (folder / "Contents.json").write_text(json.dumps({
                "images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "2x"}],
                "info": {"author": "xcode", "version": 1},
                "properties": {"template-rendering-intent": "template", "preserves-vector-representation": False},
            }, indent=2))
            print(f"IMPORTED complication.{name}: sheet x {x0}-{x1}, y {y0}-{y1}, ink {w}x{h} px -> {SIZE}x{SIZE} template")
    return 0


if __name__ == "__main__":
    sys.exit(main())
