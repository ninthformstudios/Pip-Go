"""Numeric check of the STATUS walk (no images are produced): timing, loop length, one shared crop box,
foot separation and arm span per frame, figure height at 116 pt, and the last->first loop transition.
Usage: python3 -I tools/walk-report.py"""
from pathlib import Path
from PIL import Image, ImageChops, ImageStat
ROOT = Path(__file__).resolve().parent.parent
frames = [Image.open(ROOT / f"Apps/PipGoWatch/Assets.xcassets/Walk{i}.imageset/{i}.png").convert("RGBA") for i in range(8)]
INTERVAL, BOX, POINTS = 0.150, (23, 0, 138, 238), 116
print(f"walk: {len(frames)} frames @ {INTERVAL*1000:.0f} ms = {len(frames)*INTERVAL:.2f} s per cycle; 2 cycles = {2*len(frames)*INTERVAL:.2f} s")
union = [min(f.getbbox()[k] for f in frames) if k < 2 else max(f.getbbox()[k] for f in frames) for k in range(4)]
print(f"union of frame bounds {tuple(union)} inside crop box {BOX}: {'OK' if union[0]>=BOX[0] and union[1]>=BOX[1] and union[2]<=BOX[2] and union[3]<=BOX[3] else 'CLIPPED'}")
scale = POINTS / (BOX[3] - BOX[1])
print(f"scale {scale:.3f} pt/px -> figure {POINTS} pt tall, {(BOX[2]-BOX[0])*scale:.1f} pt wide; feet bottom margin {(BOX[3]-union[3])*scale:.1f} pt")
for i, f in enumerate(frames):
    a = f.getchannel("A").load(); bb = f.getbbox()
    feet = sorted({x for y in range(bb[3]-30, bb[3]) for x in range(f.width) if a[x, y] > 40})
    gap = max((b - c for c, b in zip(feet, feet[1:])), default=0)
    arm = [x for y in range(int(bb[3]*.4), int(bb[3]*.6)) for x in range(f.width) if a[x, y] > 40]
    print(f"frame {i}: feet {feet[0]}-{feet[-1]} (span {feet[-1]-feet[0]} px = {(feet[-1]-feet[0])*scale:.1f} pt, gap {gap} px)  arms {min(arm)}-{max(arm)} ({(max(arm)-min(arm))*scale:.1f} pt)  ground y {bb[3]}")
diffs = [ImageStat.Stat(ImageChops.difference(frames[i].getchannel("A"), frames[(i+1) % 8].getchannel("A"))).mean[0] for i in range(8)]
print("consecutive alpha change: " + " ".join(f"{d:.1f}" for d in diffs))
print(f"loop transition 7->0 change {diffs[7]:.1f} vs mean of others {sum(diffs[:7])/7:.1f}: {'SMOOTH' if diffs[7] <= 1.5*max(diffs[:7]) else 'JUMP'}")
