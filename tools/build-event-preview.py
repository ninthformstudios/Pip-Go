"""Builds Prototype/event-preview.html: a standalone page (open by double-click, works offline) that shows
every STATUS event PIP-GO connects - what triggers it, the celebration it plays and which of your uploaded
files is mapped to it in Design/SlotArt/slots.json. An original stick figure stands in for the artwork.
Run: python3 -I tools/build-event-preview.py
"""
import json, html
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
slots = {k: v for k, v in json.loads((ROOT / "Design/SlotArt/slots.json").read_text()).items() if not k.startswith("_")}
modules = {m["id"]: m["name"] for m in json.loads((ROOT / "Apps/PipGoWatch/Resources/module-registry.json").read_text())}
E = lambda slot, label, trigger, effect: {"slot": slot, "label": label, "trigger": trigger, "effect": effect, "files": slots.get(slot, [])}
groups = {
  "Quests & journal (DATA)": [
    E("questAdded", "New quest", "Save a new quest in DATA › QUESTS", "pulse"),
    E("questCompleted", "Quest complete", "Mark a quest complete", "confetti"),
    E("noteRecorded", "Field note", "Record a note in DATA › LOGS", "pulse"),
    E("workshopCreated", "Workshop", "Create a workshop in DATA › WORKSHOPS", "pulse"),
  ],
  "SPECIAL stats (STAT › SPECIAL)": [
    E("stat.strength", "Strength up", "Each quest completion", "ring"),
    E("stat.endurance", "Endurance up", "First completion on a new day", "ring"),
    E("stat.charisma", "Charisma up", "A new workshop", "ring"),
    E("stat.intelligence", "Intelligence up", "A new field note", "ring"),
    E("stat.agility", "Agility up", "Completions in the last 7 days rise", "ring"),
    E("stat.luck", "Luck up", "A perk is earned", "ring"),
    E("stat.perception", "Perception", "Shown in the SPECIAL detail (counts quests due today)", "ring"),
  ],
  "Perks (STAT › PERKS)": [E("perkEarned", "Perk earned", "First Steps, Field Scribe or Finisher earned", "confetti")],
  "Activity rings": [
    E("moveRingClosed", "Move ring closed", "Move goal reached (once a day)", "ring"),
    E("exerciseRingClosed", "Exercise ring closed", "Exercise goal reached", "ring"),
    E("standRingClosed", "Stand ring closed", "Stand goal reached", "ring"),
    E("allRingsClosed", "All rings closed", "Last ring closes", "confetti"),
    E("standReminder", "Stand nudge", ":50 of an hour with no stand", "pulse"),
  ],
  "Fitness achievements": [E("achievementEarned", "Achievement (fallback)", "Any achievement without its own art", "confetti")] + [
    E(k, k.split(".", 1)[1], "Achievement earned", "confetti") for k in sorted(slots) if k.startswith("achievement.")],
  "Workouts & motion": [E(k, k, "Workout or motion", "none") for k in ("walking", "running", "cycling", "strengthTraining", "activeMotion", "resting", "sleeping")],
  "Meditation": [E("meditating", "Meditating", "PIP-GO meditation timer running", "breathe"), E("meditationComplete", "Meditated", "Session finished", "pulse")],
  "Other moments": [E(k, k, t, "pulse") for k, t in (("clipboard", "Calendar: work event"), ("medical", "Calendar: medical"), ("celebration", "Calendar: birthday"),
                     ("mapReading", "Directions requested in MAP (90 min)"), ("radioTuning", "Audio in RADIO (30 min)"),
                     ("lowBatteryWarning", "Battery at or below 10 %"), ("powerOn", "Launch / return to clock"), ("powerOff", "Close the terminal"))],
  "Watch apps (opened in PIP-GO)": [E(k, modules.get(k[4:], k[4:]), "Open " + modules.get(k[4:], k[4:]) + " in PIP-GO", "pulse")
                                    for k in sorted(slots) if k.startswith("app.")],
}
data = json.dumps(groups)
page = """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>PIP-GO event preview</title><style>
:root{--g:#00E700;--g2:#00A800;--g3:#006E00;--bg:#101710}
body{margin:0;background:#0a0d0a;color:var(--g);font:14px system-ui,sans-serif;display:flex;gap:24px;padding:20px;flex-wrap:wrap}
#watch{width:324px;height:394px;background:var(--bg);border-radius:46px;box-shadow:0 0 0 12px #222,0 0 0 13px #444;position:relative;overflow:hidden;flex:none}
#rail{position:absolute;top:40px;left:10px;right:10px;display:flex;justify-content:space-between;font-weight:800;font-size:18px;border-bottom:2px solid var(--g);padding-bottom:4px}
#rail b{border:2px solid var(--g);border-bottom:0;padding:0 4px}
.side{position:absolute;top:150px;width:80px;height:110px;border:2px solid var(--g3);display:flex;flex-direction:column;align-items:center;justify-content:center;font-size:13px}
#quest{left:10px}#rings{right:10px}
#fig{position:absolute;left:112px;top:100px;width:100px;height:190px}
#name{position:absolute;top:296px;width:100%;text-align:center;font-size:12px}
#strip{position:absolute;bottom:6px;left:72px;width:180px;height:34px;background:#1B2E1B;font:800 28px system-ui;text-align:center;line-height:34px}
#banner{position:absolute;top:76px;width:100%;text-align:center;font-size:12px;color:var(--g2);height:18px}
#list{flex:1;min-width:320px;max-width:760px}
h1{font-size:18px;margin:0 0 8px}h2{font-size:14px;margin:18px 0 6px;color:var(--g2);text-transform:uppercase;letter-spacing:.06em}
.ev{display:grid;grid-template-columns:180px 1fr 1fr;gap:8px;padding:6px 8px;border-bottom:1px solid #1a2a1a;cursor:pointer}
.ev:hover,.ev.on{background:var(--g);color:var(--bg)}.files{font-family:ui-monospace,monospace;font-size:12px}.none{color:var(--g3)}
.note{color:var(--g2);font-size:12px;max-width:700px}
</style></head><body>
<div><div id="watch"><div id="rail"><b>STAT</b><span>INV</span><span>DATA</span><span>MAP</span><span>RADIO</span></div>
<div id="banner"></div><div class="side" id="quest">&#9776;<br>QUEST</div><div class="side" id="rings">&#9711;<br>RINGS</div>
<canvas id="fig" width="200" height="380"></canvas><div id="name">Go Decker</div><div id="strip"></div></div>
<p class="note">Stand-in figure (original stick figure). On the watch, the mapped file plays here.<br>Walk: 8 frames x 150 ms. Celebrations: 8 s, then back to the walk.</p></div>
<div id="list"><h1>PIP-GO event preview</h1>
<p class="note">Click an event to play it. "Mapped files" are your uploads in Design/SlotArt (open them in Windows Photos to see the art). Edit Design/SlotArt/slots.json on GitHub to change a mapping.</p></div>
<script>
const DATA=__DATA__;
const list=document.getElementById('list'),banner=document.getElementById('banner'),cv=document.getElementById('fig'),cx=cv.getContext('2d');
let current=null,until=0;
for(const [group,events] of Object.entries(DATA)){
  const h=document.createElement('h2');h.textContent=group;list.appendChild(h);
  for(const e of events){const d=document.createElement('div');d.className='ev';
    d.innerHTML=`<span>${e.label}</span><span>${e.trigger}</span><span class="files ${e.files.length?'':'none'}">${e.files.length?e.files.join(', '):'not mapped (built-in animation)'}</span>`;
    d.onclick=()=>{document.querySelectorAll('.ev.on').forEach(x=>x.classList.remove('on'));d.classList.add('on');current=e;until=performance.now()+8000;};
    list.appendChild(d);}}
function limb(x,y,a,l){cx.moveTo(x,y);cx.lineTo(x+Math.sin(a)*l,y+Math.cos(a)*l);}
function draw(t){
  const now=performance.now(), cel=current&&now<until; if(!cel&&current){current=null;document.querySelectorAll('.ev.on').forEach(x=>x.classList.remove('on'));}
  const i=Math.floor(t/150)%8, ph=i/8, sw=Math.sin(ph*2*Math.PI), W=200,H=380;
  cx.clearRect(0,0,W,H);
  if(cel){const e=current.effect,k=(t/1000)%1;cx.strokeStyle='#00A800';cx.lineWidth=3;
    if(e==='ring'||e==='pulse'){cx.globalAlpha=1-k;cx.beginPath();cx.arc(W/2,H/2,60+60*k,0,Math.PI*2);cx.stroke();cx.globalAlpha=1;}
    if(e==='breathe'){const b=(t/1000)%10<4?((t/1000)%10)/4:1-(((t/1000)%10)-4)/6;cx.beginPath();cx.arc(W/2,H/2,60+40*b,0,Math.PI*2);cx.stroke();}
    if(e==='confetti'){for(let n=0;n<16;n++){const s=(n*7919%97)/97,f=((t/1000)*(.35+s*.3)+n/16)%1;cx.fillStyle=n%2?'#00E700':'#00A800';cx.fillRect(W*s,H*f,8,8);}}}
  cx.strokeStyle='#00E700';cx.lineWidth=5;cx.lineCap='round';cx.beginPath();cx.arc(W/2,62,30,0,Math.PI*2);cx.stroke();
  cx.beginPath();cx.moveTo(W/2,92);cx.lineTo(W/2,220);
  if(cel){const lift=Math.abs(sw)*18;limb(W/2,108,Math.PI-.6,95);limb(W/2,108,Math.PI+.6,95);limb(W/2,220-lift,.25,150);limb(W/2,220-lift,-.25,150);}
  else{limb(W/2,108,.55*sw,95);limb(W/2,108,-.55*sw,95);limb(W/2,220,-.45*sw,150);limb(W/2,220,.45*sw,150);}
  cx.stroke();
  banner.textContent=cel?current.label+(current.files.length?' \\u00b7 '+current.files[Math.floor(t/30000)%current.files.length]:''):'walking';
  const d=new Date();document.getElementById('strip').textContent=d.toLocaleTimeString([], {hour:'numeric',minute:'2-digit'});
  requestAnimationFrame(draw);}
requestAnimationFrame(draw);
</script></body></html>""".replace("__DATA__", data)
out = ROOT / "Prototype/event-preview.html"
out.write_text(page)
print("wrote", out.relative_to(ROOT), sum(len(v) for v in groups.values()), "events")
