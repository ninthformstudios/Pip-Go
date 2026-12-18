"""Builds the host-agnostic PIP-GO theme package for a jailbroken-watch theme host.

Output: Editions/Jailbreak/PIP-GO.theme/
  theme.json            tokens, layout, wake/return behaviour and interaction map (same design as the SwiftUI edition)
  layers/*.png          324x394 px (40 mm SE 2nd gen native resolution) layers a compositor host can stack
  icons/AppIcon.png     shared icon
Run: python3 -I tools/build-theme.py   (Pillow required)
Artwork here is original: phosphor clock, tab rail, terminal glyph. No character artwork is redistributed.
"""
import json, os, shutil, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Editions/Jailbreak/PIP-GO.theme"
W, H = 324, 394  # Apple Watch SE (2nd gen) 40 mm display, pixels
TOKENS = {  # mirrors Apps/PipGoWatch/Design/PipGoDesignSystem.swift
    "phosphor": "#18EE35", "selection": "#70FA7C", "phosphorBright": "#A3FFAC", "phosphorDim": "#79BA80",
    "rule": "#137C29", "warning": "#FFC238", "screen": "#061008", "panel": "#08120A", "panelRaised": "#123719",
}
TABS = [
    {"id": "STAT", "sections": ["STATUS", "SPECIAL", "PERKS"]},
    {"id": "INV", "sections": ["TOOLS", "AID", "COMMS", "NAV", "MEDIA"]},
    {"id": "DATA", "sections": ["QUESTS", "WORKSHOPS", "STATS", "LOGS"]},
    {"id": "MAP", "sections": ["WORLD", "LOCAL", "COMPASS"]},
    {"id": "RADIO", "sections": ["NOW PLAYING"]},
]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
FONT_COND = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def font(size, cond=False):
    return ImageFont.truetype(FONT_COND if cond else FONT, size)

def scanlines(img):
    d = ImageDraw.Draw(img, "RGBA")
    for y in range(0, H, 3): d.line([(0, y), (W, y)], fill=(0, 0, 0, 16))

def wallpaper():
    img = Image.new("RGB", (W, H), rgb(TOKENS["screen"]))
    d = ImageDraw.Draw(img)
    for r in range(260, 0, -4):  # soft vignette well
        t = r / 260
        c = tuple(int(a * (1 - t) + b * t) for a, b in zip(rgb("#0A1D0D"), rgb(TOKENS["screen"])))
        d.ellipse([W / 2 - r, H * .45 - r, W / 2 + r, H * .45 + r], fill=c)
    scanlines(img)
    return img

def rail(active):
    img = Image.new("RGBA", (W, 52), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    line, y, cw = rgb(TOKENS["phosphor"]), 46, W / 5
    d.line([(0, y), (W, y)], fill=line, width=2)
    for i, tab in enumerate(TABS):
        x0, x1 = i * cw, (i + 1) * cw
        on = tab["id"] == active
        if on:
            d.rectangle([x0 + 2, 6, x1 - 2, y], fill=rgb(TOKENS["screen"]))
            d.line([(x0 + 2, y), (x0 + 2, 6), (x1 - 2, 6), (x1 - 2, y)], fill=line, width=2)
        f = font(19, cond=True)
        tw = d.textlength(tab["id"], font=f)
        d.text((x0 + (cw - tw) / 2, 14), tab["id"], font=f, fill=rgb(TOKENS["phosphorBright" if on else "phosphor"]))
    return img

def clock_face(time_text="10:09", date_text="WED NOV 25"):
    img = wallpaper().convert("RGBA")
    d = ImageDraw.Draw(img)
    p, b, r = rgb(TOKENS["phosphor"]), rgb(TOKENS["phosphorBright"]), rgb(TOKENS["rule"])
    d.text((14, 16), "PIP-GO", font=font(22, True), fill=p)
    d.line([(14, 48), (W - 14, 48)], fill=r, width=2)
    f = font(92, True); tw = d.textlength(time_text, font=f)
    d.text(((W - tw) / 2, 56), time_text, font=f, fill=b)
    f = font(22, True); tw = d.textlength(date_text, font=f)
    d.text(((W - tw) / 2, 186), date_text, font=f, fill=p)
    d.rectangle([14, 228, W - 14, 266], fill=rgb(TOKENS["selection"]))
    d.text((24, 235), "ENTER TERMINAL", font=font(20, True), fill=rgb(TOKENS["screen"]))
    cw = (W - 28) / 5
    for i, tab in enumerate(TABS):
        x0 = 14 + i * cw
        d.rectangle([x0, 280, x0 + cw - 3, 330], outline=r, width=2)
        f = font(16, True); tw = d.textlength(tab["id"], font=f)
        d.text((x0 + (cw - 3 - tw) / 2, 296), tab["id"], font=f, fill=p)
    d.text((14, 350), "PWR 82%", font=font(18), fill=p)
    d.rectangle([150, 356, W - 14, 368], outline=r, width=2)
    d.rectangle([152, 358, 152 + int((W - 168) * .82), 366], fill=p)
    scanlines(img)
    return img

def glyph(size=180):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    p, b = rgb(TOKENS["phosphor"]), rgb(TOKENS["phosphorBright"]); s = size / 180
    d.rectangle([20 * s, 50 * s, 160 * s, 140 * s], outline=p, width=max(2, int(6 * s)))
    d.line([(20 * s, 34 * s), (160 * s, 34 * s)], fill=p, width=max(2, int(4 * s)))
    d.line([(30 * s, 110 * s), (58 * s, 110 * s), (72 * s, 74 * s), (88 * s, 126 * s), (104 * s, 92 * s), (116 * s, 110 * s), (150 * s, 110 * s)], fill=b, width=max(2, int(6 * s)))
    return img

def main():
    if OUT.exists(): shutil.rmtree(OUT)
    (OUT / "layers").mkdir(parents=True); (OUT / "icons").mkdir()
    wallpaper().save(OUT / "layers/wallpaper.png")
    clock_face().save(OUT / "layers/face-clock.png")
    for tab in TABS: rail(tab["id"]).save(OUT / f"layers/rail-{tab['id']}.png")
    glyph().save(OUT / "layers/complication-glyph.png")
    shutil.copy(ROOT / "Apps/PipGoWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", OUT / "icons/AppIcon.png")
    manifest = {
        "schema": "pipgo-theme/1",
        "name": "PIP-GO", "version": "0.5.0",
        "target": {"model": "Apple Watch SE (2nd generation) 40 mm", "display": {"width": W, "height": H, "scale": 2},
                   "watchOS": "26.6.1", "alwaysOn": False},
        "host": {"status": "none-available", "requires": [
            "public jailbreak for Apple S8 on watchOS 26.6.1",
            "tweak injection into the face/launcher process on watchOS",
            "a theme host that loads this manifest (or a port of an iOS theme engine)"]},
        "tokens": TOKENS,
        "tabs": TABS,
        "layers": {"wallpaper": "layers/wallpaper.png", "clockPreview": "layers/face-clock.png",
                   "rail": {t["id"]: f"layers/rail-{t['id']}.png" for t in TABS},
                   "complicationGlyph": "layers/complication-glyph.png", "icon": "icons/AppIcon.png"},
        "behaviour": {
            "onWake": "clock",
            "clock": {"format": "HH:mm", "font": "condensed heavy", "refresh": "on wake and every minute"},
            "returnPolicyOptions": ["lastScreen", "clockAfterTwoMinutes", "clockAfterOneHour", "alwaysClock"],
            "defaultReturnPolicy": "clockAfterTwoMinutes",
            "crown": {"modes": ["scroll", "tab"], "tabStops": sum(len(t["sections"]) for t in TABS)},
            "exitToStock": ["long-press the PIP-GO face, then swipe to a stock face",
                            "host kill switch: disable the theme in the host settings",
                            "safe mode / reboot without tweaks"],
        },
        "deepLinks": {"terminal": "pipgo://open", "tab": "pipgo://open?tab={tab}&section={section}", "clock": "pipgo://clock"},
    }
    (OUT / "theme.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print("wrote", OUT.relative_to(ROOT), sorted(str(p.relative_to(OUT)) for p in OUT.rglob("*") if p.is_file()))

if __name__ == "__main__":
    sys.exit(main())
