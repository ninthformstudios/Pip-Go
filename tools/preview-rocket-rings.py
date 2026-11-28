#!/usr/bin/env python3
"""Preview of RocketRingsView, drawn the same way from the owner's layers (Design/Sprites/rocket-rings).
Writes Testing/rings/rocket-rings-states.png and rocket-rings-motion.gif (illustrative values)."""
import math, sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Design/Sprites/rocket-rings"
OUT = ROOT / "Testing/rings"
BANDS = [("move", 50.75, 8.5), ("exercise", 35.5, 8.8), ("stand", 20.4, 9.2)]
SS = 4                                    # supersample of the 144 px design space
BG = (16, 23, 16, 255)                    # #101710

ring = {n: Image.open(SRC / f"{n}-ring.png").convert("RGBA").resize((144 * SS,) * 2, Image.LANCZOS) for n, *_ in BANDS}
rocket = {n: Image.open(SRC / f"{n}-rocket.png").convert("RGBA").resize((32 * SS,) * 2, Image.LANCZOS) for n, *_ in BANDS}

def faded(im, a):
    r, g, b, al = im.split(); return Image.merge("RGBA", (r, g, b, al.point(lambda v: int(v * a))))

def draw(values, px):
    """values: three fractions (None = unavailable). Returns a px × px image."""
    c = Image.new("RGBA", (144 * SS,) * 2, BG)
    for (n, r, w), v in zip(BANDS, values):
        c.alpha_composite(faded(ring[n], 0.22 if v is not None else 0.1))
        p = min(max(v or 0, 0), 1)
        if v is None or p <= 0: continue
        if p >= 1: c.alpha_composite(ring[n]); continue
        mask = Image.new("L", c.size, 0)
        R = (r + w) * SS; o = 72 * SS
        md = ImageDraw.Draw(mask); md.pieslice([o - R, o - R, o + R, o + R], -90, -90 + 360 * p, fill=255)
        cx, cy, h = o, o - r * SS, w * SS / 2                      # rounded starting cap
        md.ellipse([cx - h, cy - h, cx + h, cy + h], fill=255)
        lit = ring[n].copy(); lit.putalpha(Image.composite(ring[n].getchannel("A"), Image.new("L", c.size, 0), mask))
        c.alpha_composite(lit)
    for (n, r, w), v in zip(BANDS, values):
        if v is None: continue
        p = min(max(v, 0), 1); q = 0 if p >= 1 else p
        a = 2 * math.pi * q
        x, y = 72 + r * math.sin(a), 72 - r * math.cos(a)
        rk = rocket[n].rotate(-360 * q, resample=Image.BICUBIC)          # clockwise about (16, 16)
        c.alpha_composite(rk, (round(x * SS - 16 * SS), round(y * SS - 16 * SS)))
    return c.resize((px, px), Image.LANCZOS)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    states = [("0 / 0 / 0", (0, 0, 0)), ("25 / 50 / 150 %", (0.25, 0.5, 1.5)), ("75 / 10 / 100 %", (0.75, 0.1, 1.0)),
              ("unavailable", (None, None, None))]
    size = 220                                                  # fitness view, 110 pt @2x
    sheet = Image.new("RGBA", (size * len(states) + 76 + 10 * (len(states) + 1), size + 40), BG)
    d = ImageDraw.Draw(sheet)
    for i, (label, v) in enumerate(states):
        sheet.alpha_composite(draw(v, size), (10 + i * (size + 10), 10)); d.text((10 + i * (size + 10), size + 16), label, fill=(0, 231, 0, 255))
    sheet.alpha_composite(draw((0.25, 0.5, 1.5), 76), (10 + len(states) * (size + 10), 10)); d.text((10 + len(states) * (size + 10), 92), "38 pt", fill=(0, 231, 0, 255))
    sheet.convert("RGB").save(OUT / "rocket-rings-states.png")
    # Motion: ease 0 → (0.8, 0.55, 0.3) → (1.2, 0.9, 0.65) → back, 0.4 s easeInOut per change, 25 fps.
    keys = [(0, 0, 0), (0.8, 0.55, 0.3), (1.2, 0.9, 0.65), (0.35, 0.2, 0.1)]
    ease = lambda t: t * t * (3 - 2 * t)
    frames = []
    for a, b in zip(keys, keys[1:] + keys[:1]):
        for f in range(10): t = ease(f / 9); frames.append(draw([x + (y - x) * t for x, y in zip(a, b)], size).convert("P", palette=Image.ADAPTIVE))
        frames += [frames[-1]] * 15
    frames[0].save(OUT / "rocket-rings-motion.gif", save_all=True, append_images=frames[1:], duration=40, loop=0, disposal=1)
    print("wrote", OUT / "rocket-rings-states.png", OUT / "rocket-rings-motion.gif")

if __name__ == "__main__":
    main()
