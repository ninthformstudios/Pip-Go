#!/usr/bin/env python3
"""Browser view of a running watch simulator: live frames from `simctl io screenshot`, input as real mouse events
on the Simulator window (click = tap, drag = swipe, scroll wheel = Digital Crown).

Runs inside the macOS session that owns the Simulator window (GitHub's Screen Sharing shows a different screen).
Usage: PW=<password> sim-web.py UDID BUNDLE_ID PORT
Endpoints (all but / need header X-Pass): GET /frame.jpg, POST /tap {x,y}, /drag {x0,y0,x1,y1}, /scroll {dy},
/relaunch. Coordinates are 0..1 of the watch screen.
"""
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import Quartz
from PIL import Image

UDID, BUNDLE, PORT = sys.argv[1], sys.argv[2], int(sys.argv[3])
PW = os.environ["PW"]
TMP = tempfile.mkdtemp()
_lock = threading.Lock()
_cache = {"t": 0.0, "jpg": b"", "size": (1, 1)}


def frame():
    """JPEG of the watch screen, at most ~6 per second."""
    with _lock:
        if time.time() - _cache["t"] > 0.16:
            path = os.path.join(TMP, "f.png")
            subprocess.run(["xcrun", "simctl", "io", UDID, "screenshot", "--type=png", path],
                           capture_output=True, timeout=10)
            try:
                im = Image.open(path).convert("RGB")
                buf = io.BytesIO()
                im.save(buf, "JPEG", quality=82)
                _cache.update(t=time.time(), jpg=buf.getvalue(), size=im.size)
            except OSError:
                pass
        return _cache["jpg"]


def screen_rect():
    """The watch screen inside the Simulator window, in global screen points (bezels hidden, so the window's
    content below its title bar is the screen)."""
    infos = Quartz.CGWindowListCopyWindowInfo(Quartz.kCGWindowListOptionOnScreenOnly, Quartz.kCGNullWindowID) or []
    best = None
    for w in infos:
        if w.get("kCGWindowOwnerName") == "Simulator" and w.get("kCGWindowLayer", 1) == 0:
            b = w["kCGWindowBounds"]
            if best is None or b["Width"] * b["Height"] > best["Width"] * best["Height"]:
                best = b
    if best is None:
        return None
    if not _cache["jpg"]:
        frame()
    pw, ph = _cache["size"]
    content_h = best["Width"] * ph / pw
    top = best["Y"] + max(0.0, best["Height"] - content_h)
    return best["X"], top, best["Width"], content_h


def to_screen(nx, ny):
    r = screen_rect()
    if r is None:
        raise RuntimeError("Simulator window not found")
    x, y, w, h = r
    return (x + max(0.0, min(1.0, nx)) * w, y + max(0.0, min(1.0, ny)) * h)


def post(kind, point, button=Quartz.kCGMouseButtonLeft):
    ev = Quartz.CGEventCreateMouseEvent(None, kind, point, button)
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, ev)


def activate():
    subprocess.run(["osascript", "-e", 'tell application "Simulator" to activate'], capture_output=True, timeout=5)


def tap(nx, ny):
    p = to_screen(nx, ny)
    post(Quartz.kCGEventMouseMoved, p)
    post(Quartz.kCGEventLeftMouseDown, p)
    time.sleep(0.05)
    post(Quartz.kCGEventLeftMouseUp, p)


def drag(x0, y0, x1, y1):
    a, b = to_screen(x0, y0), to_screen(x1, y1)
    post(Quartz.kCGEventLeftMouseDown, a)
    for i in range(1, 13):
        t = i / 12
        post(Quartz.kCGEventLeftMouseDragged, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        time.sleep(0.015)
    post(Quartz.kCGEventLeftMouseUp, b)


def scroll(dy):
    post(Quartz.kCGEventMouseMoved, to_screen(0.5, 0.5))
    ev = Quartz.CGEventCreateScrollWheelEvent(None, Quartz.kCGScrollEventUnitPixel, 1, int(dy))
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, ev)


def relaunch():
    subprocess.run(["xcrun", "simctl", "terminate", UDID, BUNDLE], capture_output=True, timeout=20)
    subprocess.run(["xcrun", "simctl", "launch", UDID, BUNDLE], capture_output=True, timeout=30)


PAGE = r"""<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>PIP-GO · live simulator</title>
<style>
body{margin:0;background:#050805;color:#00E700;font:15px/1.4 system-ui,sans-serif;display:flex;flex-direction:column;align-items:center;gap:12px;padding:16px}
#watch{border-radius:44px;overflow:hidden;box-shadow:0 0 0 10px #1b1b1b,0 0 0 12px #333;touch-action:none;user-select:none;cursor:pointer;background:#000}
#f{display:block;width:min(81vw,324px);height:auto;-webkit-user-drag:none}
button{background:#0d1a0d;color:#00E700;border:1px solid #00A800;font:inherit;padding:10px 16px;border-radius:8px;min-width:44px;min-height:44px}
.row{display:flex;gap:8px;flex-wrap:wrap;justify-content:center}.note{color:#8c8;font-size:13px;max-width:420px;text-align:center}
#login{display:flex;gap:8px}input{font:inherit;padding:10px;border-radius:8px;border:1px solid #00A800;background:#0d1a0d;color:#00E700}
</style></head><body>
<h3 style="margin:0">PIP-GO · live Apple Watch SE 40 mm simulator</h3>
<form id="login"><input id="pw" type="password" placeholder="Password" autocomplete="current-password"><button>Open</button></form>
<div id="watch" hidden><img id="f" alt="Live watch screen"></div>
<div class="row" id="ctl" hidden>
<button id="up">▲ Crown</button><button id="down">▼ Crown</button><button id="restart">Restart app (boot)</button></div>
<p class="note">Click = tap · drag = swipe · mouse wheel over the watch = Digital Crown (or the ▲/▼ buttons). The picture updates a few times a second.</p>
<p class="note" id="msg"></p>
<script>
let pass="", busy=false;
const $=id=>document.getElementById(id), img=$("f");
async function call(path, body){
  const r=await fetch(path,{method:"POST",headers:{"X-Pass":pass,"Content-Type":"application/json"},body:JSON.stringify(body||{})});
  if(!r.ok) $("msg").textContent="Input not accepted ("+r.status+")";
}
async function loop(){
  for(;;){
    try{
      const r=await fetch("/frame.jpg?"+Date.now(),{headers:{"X-Pass":pass}});
      if(r.status===401){$("msg").textContent="Wrong password";$("login").hidden=false;$("watch").hidden=true;$("ctl").hidden=true;return;}
      const b=await r.blob(); const u=URL.createObjectURL(b); const old=img.src; img.src=u; if(old) URL.revokeObjectURL(old);
    }catch(e){ $("msg").textContent="Reconnecting…"; await new Promise(r=>setTimeout(r,1500)); }
    await new Promise(r=>setTimeout(r,120));
  }
}
$("login").onsubmit=e=>{e.preventDefault();pass=$("pw").value;$("login").hidden=true;$("watch").hidden=false;$("ctl").hidden=false;$("msg").textContent="";loop();};
const pos=e=>{const b=img.getBoundingClientRect();const p=e.touches?e.touches[0]||e.changedTouches[0]:e;return [(p.clientX-b.left)/b.width,(p.clientY-b.top)/b.height];};
let start=null;
img.addEventListener("pointerdown",e=>{start=pos(e);img.setPointerCapture(e.pointerId);});
img.addEventListener("pointerup",e=>{if(!start)return;const end=pos(e);const d=Math.hypot(end[0]-start[0],end[1]-start[1]);
  if(d<0.04) call("/tap",{x:start[0],y:start[1]}); else call("/drag",{x0:start[0],y0:start[1],x1:end[0],y1:end[1]}); start=null;});
let acc=0, timer=null;
$("watch").addEventListener("wheel",e=>{e.preventDefault();acc+=e.deltaY;clearTimeout(timer);timer=setTimeout(()=>{call("/scroll",{dy:-acc});acc=0;},60);},{passive:false});
$("up").onclick=()=>call("/scroll",{dy:40}); $("down").onclick=()=>call("/scroll",{dy:-40});
$("restart").onclick=()=>call("/relaunch");
</script></body></html>"""


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _ok(self):
        if self.headers.get("X-Pass") != PW:
            self.send_response(401)
            self.end_headers()
            return False
        return True

    def _send(self, body, kind):
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/" or self.path.startswith("/?"):
            return self._send(PAGE.encode(), "text/html; charset=utf-8")
        if self.path.startswith("/frame.jpg"):
            if self._ok():
                self._send(frame(), "image/jpeg")
            return
        self.send_response(404)
        self.end_headers()

    def do_POST(self):
        if not self._ok():
            return
        n = int(self.headers.get("Content-Length") or 0)
        data = json.loads(self.rfile.read(n) or b"{}")
        try:
            activate()
            if self.path == "/tap":
                tap(data["x"], data["y"])
            elif self.path == "/drag":
                drag(data["x0"], data["y0"], data["x1"], data["y1"])
            elif self.path == "/scroll":
                scroll(data["dy"])
            elif self.path == "/relaunch":
                relaunch()
            else:
                self.send_response(404)
                self.end_headers()
                return
            self._send(b"ok", "text/plain")
        except Exception as e:  # report, never crash the server
            self._send(("error: %s" % e).encode(), "text/plain")


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
