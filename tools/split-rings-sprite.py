"""Splits the owner's fitness-rings.png into animatable layers, using only its own pixels.

Outputs (2x, 288 px canvas, same centre):
  Apps/PipGoWatch/Assets.xcassets/RingMove|RingExercise|RingStand.imageset  full ring: the owner's stroke
      cross-section (colour, width, edges) taken from the drawn arc and continued round 360 degrees
  RingCap<Name>   the drawn rounded start cap at 12 o'clock, as drawn
  Rocket<Name>    the drawn rocket (incl. its dark window), cut out and turned to point right, pivot at centre
  Apps/PipGoWatch/Resources/rings-sprite.json   centre, band radii, original tip angles, rocket sizes
  Testing/rings/recombined.png + diff report    layers re-assembled at the drawn positions vs the original
Usage: python3 -I tools/split-rings-sprite.py
"""
import json, math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Design/Sprites/fitness-rings.png"
ASSETS = ROOT / "Apps/PipGoWatch/Assets.xcassets"
SCALE = 2
im = Image.open(SRC).convert("RGBA"); W, H = im.size; px = im.load()
CX, CY = 71.25, 72.0                         # least-squares centre of the outer stroke
RINGS = [("Move", (38, 245, 6)), ("Exercise", (90, 204, 64)), ("Stand", (46, 165, 43))]

def polar(x, y):
    dx, dy = x + .5 - CX, y + .5 - CY
    return math.hypot(dx, dy), (math.degrees(math.atan2(dx, -dy)) + 360) % 360   # angle clockwise from 12

def nearest(p):
    return min(range(3), key=lambda k: sum(abs(p[i] - RINGS[k][1][i]) for i in range(3)))

green = {(x, y): nearest(px[x, y]) for y in range(H) for x in range(W) if px[x, y][3] > 20 and max(px[x, y][:3]) >= 90}
dark = [(x, y) for y in range(H) for x in range(W) if px[x, y][3] > 20 and max(px[x, y][:3]) < 90]

# Band edges measured on the sprite's horizontal centreline (x 87-96, 103-111, 118-126 at y 72), outside -> inside.
BANDS = [(46.75, 54.75), (31.75, 39.75), (15.75, 24.75)]
def band_of(r):
    return min(range(3), key=lambda k: abs(r - (BANDS[k][0] + BANDS[k][1]) / 2))
info = []
for k in range(3):
    r_in, r_out = BANDS[k]; radius = (r_in + r_out) / 2
    win = [polar(x, y) for x, y in dark if band_of(polar(x, y)[0]) == k]
    tip = sum(a for _, a in win) / len(win)
    info.append({"name": RINGS[k][0], "radius": radius, "inner": r_in, "outer": r_out, "tip": tip})
# pixels belong to the ring whose band they sit in (colour alone mixes the anti-aliased edges)
green = {xy: band_of(polar(*xy)[0]) for xy in green}

def arc_px(a1, a2, r):  # arc length in px between two clockwise angles
    d = (a2 - a1 + 540) % 360 - 180
    return math.radians(d) * r

# classify every opaque pixel: rocket of ring k, start cap of ring k, or stroke of ring k
ROCKET_HALF = 13.0     # px along the arc either side of the window
layers = {k: {"rocket": [], "cap": [], "stroke": []} for k in range(3)}
for (x, y), k in green.items():
    r, a = polar(x, y); ri = info[k]
    if abs(arc_px(ri["tip"], a, ri["radius"])) <= ROCKET_HALF and abs(r - ri["radius"]) < 9:
        layers[k]["rocket"].append((x, y))
    elif a > 345 or a < 0.5:
        layers[k]["cap"].append((x, y))
    else:
        layers[k]["stroke"].append((x, y))
for x, y in dark:
    r, a = polar(x, y)
    layers[band_of(r)]["rocket"].append((x, y))

def new(): return Image.new("RGBA", (W * SCALE, H * SCALE), (0, 0, 0, 0))

def sample(src_pts_set, x, y):
    """Bilinear sample of the original at (x, y) in source pixels, restricted to the given layer's pixels."""
    x0, y0 = math.floor(x - .5), math.floor(y - .5); fx, fy = x - .5 - x0, y - .5 - y0
    acc = [0, 0, 0, 0]; wsum = 0
    for dx, dy, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        X, Y = x0 + dx, y0 + dy
        p = px[X, Y] if (X, Y) in src_pts_set else (0, 0, 0, 0)
        for i in range(3): acc[i] += p[i] * p[3] * w
        acc[3] += p[3] * w; wsum += w
    if acc[3] <= 0: return (0, 0, 0, 0)
    return tuple(int(acc[i] / acc[3]) for i in range(3)) + (int(acc[3] / wsum),)

TRAIL_GAP = 9.0   # px: the drawn stroke ends this far (along the arc) behind the rocket's window, under its tail
meta = {"source": SRC.name, "scale": SCALE, "size": W * SCALE, "centre": [CX * SCALE, CY * SCALE],
        "trailGap": TRAIL_GAP * SCALE, "rings": []}
for k, ri in enumerate(info):
    name = ri["name"]; stroke = set(layers[k]["stroke"]); cap = set(layers[k]["cap"])
    # clean drawn span (between the cap and the rocket) supplies the cross-section for the rest of the circle
    span_lo, span_hi = 6.0, ri["tip"] - math.degrees(ROCKET_HALF / ri["radius"]) - 4
    ref = (span_lo + span_hi) / 2
    ring = new(); rp = ring.load()
    for Y in range(H * SCALE):
        for X in range(W * SCALE):
            x, y = (X + .5) / SCALE, (Y + .5) / SCALE
            dx, dy = x - CX, y - CY; r = math.hypot(dx, dy)
            if not (ri["inner"] - 1 <= r <= ri["outer"] + 1): continue
            a = (math.degrees(math.atan2(dx, -dy)) + 360) % 360
            use = a if span_lo <= a <= span_hi else ref
            t = math.radians(use)
            rp[X, Y] = sample(stroke, CX + r * math.sin(t), CY - r * math.cos(t))
    capimg = new(); cp = capimg.load()
    for Y in range(H * SCALE):
        for X in range(W * SCALE):
            cp[X, Y] = sample(cap, (X + .5) / SCALE, (Y + .5) / SCALE)
    # rocket: cut out, rotate so its nose (clockwise tangent at the tip) points right, pivot = tip on the centreline
    rk = set(layers[k]["rocket"]); t = math.radians(ri["tip"])
    pivot = (CX + ri["radius"] * math.sin(t), CY - ri["radius"] * math.cos(t))
    box = 18
    cut = Image.new("RGBA", (box * 2 * SCALE, box * 2 * SCALE), (0, 0, 0, 0)); kp = cut.load()
    for Y in range(box * 2 * SCALE):
        for X in range(box * 2 * SCALE):
            kp[X, Y] = sample(rk, pivot[0] - box + (X + .5) / SCALE, pivot[1] - box + (Y + .5) / SCALE)
    rocket = cut.rotate(ri["tip"], resample=Image.BICUBIC, center=(box * SCALE, box * SCALE))   # nose → +x
    for nm, img in ((f"Ring{name}", ring), (f"RingCap{name}", capimg), (f"Rocket{name}", rocket)):
        d = ASSETS / f"{nm}.imageset"; d.mkdir(parents=True, exist_ok=True)
        img.save(d / f"{nm}.png")
        (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{nm}.png", "idiom": "universal", "scale": "2x"}],
                                                     "info": {"author": "xcode", "version": 1}}))
    meta["rings"].append({"name": name, "radius": ri["radius"] * SCALE, "tipDegrees": round(ri["tip"], 2),
                          "rocketSize": box * 2 * SCALE, "pixels": {kk: len(v) for kk, v in layers[k].items()}})
(ROOT / "Apps/PipGoWatch/Resources/rings-sprite.json").write_text(json.dumps(meta, indent=1))

# Re-assemble at the drawn positions and compare with the original (1x).
def recombine(fractions):
    out = Image.new("RGBA", (W * SCALE, H * SCALE), (0, 0, 0, 0))
    for k, ri in enumerate(meta["rings"]):
        name = ri["name"]; end = fractions[k] * 360
        trail_end = max(0.0, end - math.degrees(meta["trailGap"] / ri["radius"]))
        ring = Image.open(ASSETS / f"Ring{name}.imageset/Ring{name}.png"); rp = ring.load()
        masked = Image.new("RGBA", ring.size, (0, 0, 0, 0)); mp = masked.load()
        for Y in range(ring.height):
            for X in range(ring.width):
                a = (math.degrees(math.atan2(X + .5 - meta["centre"][0], -(Y + .5 - meta["centre"][1]))) + 360) % 360
                if a <= trail_end: mp[X, Y] = rp[X, Y]
        out = Image.alpha_composite(out, masked)
        out = Image.alpha_composite(out, Image.open(ASSETS / f"RingCap{name}.imageset/RingCap{name}.png"))
        rocket = Image.open(ASSETS / f"Rocket{name}.imageset/Rocket{name}.png").rotate(-end, resample=Image.BICUBIC)
        t = math.radians(end); tx = meta["centre"][0] + ri["radius"] * math.sin(t); ty = meta["centre"][1] - ri["radius"] * math.cos(t)
        layer = Image.new("RGBA", out.size, (0, 0, 0, 0)); layer.paste(rocket, (round(tx - rocket.width / 2), round(ty - rocket.height / 2)), rocket)
        out = Image.alpha_composite(out, layer)
    return out
drawn = [ri["tip"] / 360 for ri in info]
rec = recombine(drawn).resize((W, H), Image.LANCZOS)
orig = im
diff = [abs(rec.getpixel((x, y))[3] - orig.getpixel((x, y))[3]) for y in range(H) for x in range(W)]
cov = sum(1 for d in diff if d > 64)
side = Image.new("RGBA", (W * 2 + 8, H), (16, 23, 16, 255)); side.paste(orig, (0, 0), orig); side.paste(rec, (W + 8, 0), rec)
(ROOT / "Testing/rings").mkdir(parents=True, exist_ok=True)
side.resize((side.width * 2, side.height * 2), Image.NEAREST).save(ROOT / "Testing/rings/original-vs-recombined.png")
report = (f"rings: " + ", ".join(f"{ri['name']} r={ri['radius']:.1f}px tip={ri['tip']:.1f}deg" for ri in info)
          + f"\npixels: " + "; ".join(f"{info[k]['name']} " + ", ".join(f"{kk} {len(v)}" for kk, v in layers[k].items()) for k in range(3))
          + f"\nrecombined at drawn positions vs original: {cov} of {W*H} pixels differ in coverage by >25% "
          + f"({100*cov/(W*H):.2f}%), mean alpha difference {sum(diff)/len(diff):.2f}/255")
(ROOT / "Testing/rings/split-report.txt").write_text(report + "\n")
print(report)
