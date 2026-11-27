"""Builds Prototype/event-preview.html: a standalone page (open by double-click, works offline) that shows
every STATUS event PIP-GO connects - what triggers it, the celebration it plays and which of your uploaded
files is mapped to it in Design/SlotArt/slots.json. An original stick figure stands in for the artwork.
Run: python3 -I tools/build-event-preview.py
"""
import json, html, os, subprocess, sys, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "Testing/ci-evidence/apps/PIP-GO-health-unsigned.ipa"
OUT = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "Prototype/event-preview.html"
packaged = {}
if SRC.exists() and SRC.suffix == ".ipa":
    z = zipfile.ZipFile(SRC)
    packaged = json.loads(z.read(next(n for n in z.namelist() if n.endswith("Watch/PIP-GO.app/owner-art.json"))))["slots"]
commit = os.environ.get("GITHUB_SHA") or subprocess.run(["git", "-C", str(ROOT), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
run = (f"{os.environ['GITHUB_SERVER_URL']}/{os.environ['GITHUB_REPOSITORY']}/actions/runs/{os.environ['GITHUB_RUN_ID']}"
       if os.environ.get("GITHUB_RUN_ID") else "local build")
BRANCH = os.environ.get("GITHUB_REF_NAME", "claude/gallant-cannon-o6rox5")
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
clips = {}
for slot, variants in packaged.items():
    for v in variants:
        c = clips.setdefault(v["source"], {"file": v["source"], "frames": v["frames"], "interval": v["interval"], "slots": []})
        c["slots"].append(slot)
for c in clips.values():
    c["loop"] = round(c["frames"] * c["interval"], 2)
    c["url"] = f"https://github.com/ninthformstudios/Pip-Go/blob/{BRANCH}/Design/SlotArt/{c['file']}"
meta = {"commit": commit[:7], "run": run, "odds": "1 in 4", "gap": 60, "clips": sorted(clips.values(), key=lambda c: c["file"].lower()),
        "idle": [v["source"] for v in packaged.get("idleRotation", [])],
        "quests": [{"title": "Morning run", "objective": "Run 2 km before breakfast", "slot": "quest.category.fitness"},
                   {"title": "Read the field manual", "objective": "Finish chapter 3", "slot": "quest.category.study"}],
        "questSlots": {k: [v["source"] for v in vs] for k, vs in packaged.items() if k.startswith("quest.")}}
data = json.dumps(groups)
page = """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>PIP-GO event preview</title><!-- generated from the packaged watch manifest --><style>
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
button{background:var(--bg);color:var(--g);border:1px solid var(--g3);padding:4px 8px;cursor:pointer}
.ctl{display:flex;gap:8px;flex-wrap:wrap;align-items:center;font-size:12px}
.q{border:1px solid var(--g3);padding:6px;margin:4px 0;cursor:pointer;max-width:324px}.q.sel{background:var(--g);color:var(--bg)}
.q .row{display:flex;justify-content:space-between;gap:6px}.q canvas{flex:none}
.pk{display:grid;grid-template-columns:1fr 120px 1fr;gap:8px;padding:5px 8px;border-bottom:1px solid #1a2a1a;cursor:pointer;font-size:12px}
.pk:hover,.pk.on{background:var(--g);color:var(--bg)}.pk a{color:inherit}
</style></head><body>
<div><div id="watch"><div id="rail"><b>STAT</b><span>INV</span><span>DATA</span><span>MAP</span><span>RADIO</span></div>
<div id="banner"></div><div class="side" id="quest">&#9776;<br>QUEST</div><div class="side" id="rings">&#9711;<br>RINGS</div>
<canvas id="fig" width="200" height="380"></canvas><div id="name">Go Decker</div><div id="strip"></div></div>
<p class="note">Stand-in figure (original stick figure). On the watch, the mapped file plays here.<br>Walk: 8 frames x 150 ms. Celebrations: 8 s, then back to the walk.</p>
<p class="note" id="build"></p>
<div class="ctl"><button id="raise">Simulated wrist raise</button> <label><input type="checkbox" id="force"> preview only: always surprise</label>
<button id="ring">Simulated ring closure</button></div>
<p class="note" id="odds"></p>
<h2>DATA &rsaquo; QUESTS (mock)</h2><div id="quests"></div></div>
<div id="list"><h1>PIP-GO event preview</h1>
<h2>Clip picker &mdash; every bundled clip</h2><div id="picker"></div>
<p class="note">Click an event to play it. "Mapped files" are your uploads in Design/SlotArt (open them in Windows Photos to see the art). Edit Design/SlotArt/slots.json on GitHub to change a mapping.</p></div>
<script>
const DATA=__DATA__; const META=__META__;
const list=document.getElementById('list'),banner=document.getElementById('banner'),cv=document.getElementById('fig'),cx=cv.getContext('2d');
let current=null,until=0;
document.getElementById('build').innerHTML=`Commit <b>${META.commit}</b> &middot; ${META.run.startsWith('http')?`<a style="color:inherit" href="${META.run}">build run</a>`:META.run} &middot; manifest from the packaged watch app`;
document.getElementById('odds').textContent=`Production: a wrist raise on STATUS has a ${META.odds} chance of a surprise, at least ${META.gap} s apart, shuffled without repeats from ${META.idle.length} idle clips (${META.idle.join(', ')}). Simulated raises below are labelled; the checkbox is preview-only.`;
const picker=document.getElementById('picker');
for(const c of META.clips){const d=document.createElement('div');d.className='pk';
  d.innerHTML=`<span><a href="${c.url}" target="_blank" title="Open your file on GitHub">${c.file}</a></span><span>${c.frames} fr &middot; ${c.loop}s</span><span>${c.slots.slice(0,5).join(', ')}${c.slots.length>5?' +'+(c.slots.length-5):''}</span>`;
  d.onclick=e=>{if(e.target.tagName==='A')return;document.querySelectorAll('.pk.on').forEach(x=>x.classList.remove('on'));d.classList.add('on');
    current={label:c.file.replace('.gif',''),effect:'none',files:[c.file],oneshot:true};until=performance.now()+c.loop*1000;};
  picker.appendChild(d);}
let bag=[],last=-1e9;
document.getElementById('raise').onclick=()=>{const now=performance.now(),force=document.getElementById('force').checked;
  if(!force&&(now-last<META.gap*1000||Math.random()>=0.25)){banner.textContent='SIMULATED WRIST RAISE · no surprise this time';return;}
  if(!bag.length)bag=[...META.idle].sort(()=>Math.random()-.5); const f=bag.shift(); last=now;
  const c=META.clips.find(x=>x.file===f)||{loop:3};current={label:'SIMULATED WRIST RAISE · '+f.replace('.gif',''),effect:'none',files:[f]};until=now+c.loop*1000;};
document.getElementById('ring').onclick=()=>{current={label:'SIMULATED RING CLOSURE · Move ring closed',effect:'ring',files:(DATA['Activity rings']||[])[0]?.files||[]};until=performance.now()+8000;};
const qbox=document.getElementById('quests');let qsel=0;
function drawMini(c,t,label){const x=c.getContext('2d'),W=c.width,H=c.height,s=Math.sin((Math.floor(t/150)%8)/8*2*Math.PI);
  x.clearRect(0,0,W,H);x.strokeStyle='#101710';x.lineWidth=2;x.beginPath();x.arc(W/2,10,7,0,7);x.stroke();x.beginPath();x.moveTo(W/2,17);x.lineTo(W/2,42);
  x.moveTo(W/2,22);x.lineTo(W/2-12,14-6*s);x.moveTo(W/2,22);x.lineTo(W/2+12,14+6*s);x.moveTo(W/2,42);x.lineTo(W/2-8,58);x.moveTo(W/2,42);x.lineTo(W/2+8,58);x.stroke();
  x.fillStyle='#101710';x.font='7px system-ui';x.textAlign='center';x.fillText(label.slice(0,14),W/2,66);}
function renderQuests(){qbox.innerHTML='';META.quests.forEach((q,i)=>{const d=document.createElement('div');d.className='q'+(i===qsel?' sel':'');
  const clip=(META.questSlots[q.slot]||META.questSlots['quest.neutral']||['(built-in)'])[0];
  d.innerHTML=i===qsel?`<div class="row"><b>${q.title}</b><canvas width="48" height="70" data-clip="${clip}"></canvas></div><div>${q.objective}</div><div style="font-size:11px">clip: ${clip}</div>`:`<div>${q.title}</div>`;
  d.onclick=()=>{qsel=i;renderQuests();};qbox.appendChild(d);});}
renderQuests();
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
  banner.textContent=cel?current.label+(current.files.length&&!current.label.includes(current.files[0].replace('.gif',''))?' \\u00b7 '+current.files[Math.floor(t/30000)%current.files.length]:''):'walking';
  document.querySelectorAll('#quests canvas').forEach(c=>drawMini(c,t,c.dataset.clip.replace('.gif','')));
  const d=new Date();document.getElementById('strip').textContent=d.toLocaleTimeString([], {hour:'numeric',minute:'2-digit'});
  requestAnimationFrame(draw);}
requestAnimationFrame(draw);
</script></body></html>""".replace("__DATA__", data).replace("__META__", json.dumps(meta))
OUT.write_text(page)
print("wrote", OUT, sum(len(v) for v in groups.values()), "events,", len(meta["clips"]), "clips, commit", meta["commit"])
