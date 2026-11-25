"""Package the browser and its two clips for offline viewing."""
import base64
import json
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
paths = sorted((root / "reference/walk").glob("*.png"))
uris = {folder: ["data:image/png;base64," + base64.b64encode(p.read_bytes()).decode()
                for p in sorted((root / "reference" / folder).glob("*.png"))]
        for folder in ("walk", "endurance")}
assert len(uris["walk"]) == 8 and len(uris["endurance"]) == 4
import re
parts = []
for name in ("display", "field-data", "journal-view", "watch-apps", "console-utilities", "terminal"):
    part = (root / "src" / (name + ".js")).read_text(encoding="utf-8")
    part = re.sub(r"^(import |export \{).*?$", "", part, flags=re.M).replace("export function ", "function ")
    parts.append(part)
registry = json.loads((root.parent / "Apps/PipGoWatch/Resources/module-registry.json").read_text(encoding="utf-8-sig"))
assert len(registry) == 52
script = "const registry = " + json.dumps(registry).replace("<", "\\u003c") + ";\nconst frames = " + json.dumps(uris) + ";\n" + "\n".join(parts)
script = script.replace("function journalSummary", "const h = escapeHTML;\nfunction journalSummary")
script = script.replace('"./reference/" + folder + "/" + i + ".png"', 'frames[folder][i]')
css = (root / "terminal.css").read_text(encoding="utf-8")
css = "\n".join(line for line in css.splitlines() if not line.startswith(".condition{"))
html = (root / "index.html").read_text(encoding="utf-8")
html = html.replace('<link rel="stylesheet" href="./terminal.css" />', "<style>" + css + "</style>")
html = html.replace('<script type="module" src="./src/terminal.js"></script>', "<script>" + script + "</script>")
(root.parent / "PIP-GO Preview.html").write_text(html, encoding="utf-8")

images = []
for path in paths:
    sprite = Image.open(path).convert("RGBA")
    black = Image.new("RGBA", sprite.size, "black")
    black.alpha_composite(sprite)
    green = black.getchannel("G")
    zero = Image.new("L", sprite.size)
    images.append(Image.merge("RGB", (zero, green, zero)))
out = root.parent / "Vault Boy Preview.gif"
images[0].save(out, save_all=True, append_images=images[1:], duration=150, loop=0)
assert Image.open(out).n_frames == len(images) == 8
