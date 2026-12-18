#!/usr/bin/env python3
"""Builds "PIP-GO Preview.html": one self-contained page (double-click, works offline on Windows) generated from the
same mappings the watch app uses (Testing/animation-map.json from tools/check-animation-coverage.py, slots.json,
quest categories, app registry, engine priorities) and the imported clip timing.

The character is drawn as an original stick-figure stand-in, labelled with the real clip file name, frame count
and frame time, so selection and mapping can be checked in a browser. The owner's rocket-ring layers and quest-log
clipboard are embedded as supplied. Physical Crown feel is an on-watch check.

Run: python3 tools/check-animation-coverage.py && python3 tools/build-preview.py
"""
import base64, json, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "PIP-GO Preview.html"
amap = json.loads((ROOT / "Testing/animation-map.json").read_text())

# Clip timing exactly as the app plays it: tools/import-slot-art.py keeps the authored total, at most 96 frames and
# at least 40 ms a frame (frames are dropped evenly, never slowed). Read from GIF metadata only.
timing = {}
from PIL import Image
for f in amap["files"]:
    with Image.open(ROOT / "Design/SlotArt" / (f + ".gif")) as im:
        n = getattr(im, "n_frames", 1); total = 0
        for i in range(n):
            im.seek(i); total += im.info.get("duration", 100) or 100
    frames = n if n <= 1 else min(n, 96, max(2, int(total / 40)))
    timing[f] = {"frames": frames, "interval": round(total / 1000 / frames, 4), "source": f"authored {total} ms"}

timing["Rope0-3"] = {"frames": 16, "interval": 0.2, "source": "built-in, 4 frames looped"}

def b64(path): return "data:image/png;base64," + base64.b64encode((ROOT / path).read_bytes()).decode()
layers = {f"{n}-{k}": b64(f"Design/Sprites/rocket-rings/{n}-{k}.png") for n in ("move", "exercise", "stand") for k in ("ring", "rocket")}
questlog = b64("Design/Sprites/quest-log.png")
commit = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()

data = {"slots": amap["slots"], "files": amap["files"], "priorities": amap["priorities"], "triggers": amap["triggers"],
        "questCategories": amap["quest_categories"], "apps": amap["apps"], "timing": timing, "layers": layers,
        "questlog": questlog, "commit": commit}

HTML = r"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>PIP-GO Preview</title>
<style>
:root{--g:#00E700;--dim:#00A800;--bg:#101710;--panel:#16231a}
*{box-sizing:border-box}
body{margin:0;background:#050805;color:var(--g);font:13px/1.35 ui-monospace,Consolas,monospace;display:flex;gap:22px;padding:18px;flex-wrap:wrap;justify-content:center}
@media(max-width:420px){body{padding:8px}.side{font-size:14px}}
.watch{width:348px;padding:12px;border-radius:64px;background:#1b1b1b;box-shadow:0 0 0 2px #333 inset}
.screen{width:324px;height:394px;border-radius:52px;background:var(--bg);overflow:hidden;position:relative;outline:none}
.screen:focus{box-shadow:0 0 0 2px #2a4}
.rail{display:flex;justify-content:space-around;padding:30px 16px 0;font-weight:700;font-size:15px}
.rail span{padding:2px 4px}.rail .on{background:var(--g);color:var(--bg)}
.sub{display:flex;gap:10px;justify-content:center;font-size:12px;color:var(--dim);margin:4px 0}.sub .on{color:var(--g);text-decoration:underline}
.body{position:absolute;left:10px;right:10px;top:84px;bottom:44px;overflow:hidden}
.row{padding:5px 8px;margin:1px 0;display:flex;justify-content:space-between;min-height:30px;align-items:center;font-size:15px}
.row.sel{background:var(--g);color:var(--bg)}
.foot{position:absolute;bottom:8px;left:0;right:0;text-align:center}
.time{display:inline-block;background:var(--panel);padding:2px 22px;font-weight:800;font-size:24px}
.mode{position:absolute;bottom:14px;right:44px;font-size:11px;color:var(--dim)}
.hero{display:flex;align-items:center;justify-content:space-between;height:236px}
.short{width:88px;height:128px;display:flex;align-items:center;justify-content:center;cursor:pointer}
.short img,.short canvas{width:76px;height:76px}
.name{text-align:center;font-size:16px}
.badge{position:absolute;bottom:46px;left:22px;right:22px;text-align:center;font-size:11px;color:var(--bg);background:var(--g);padding:1px;display:none}
.quest{display:flex;gap:8px;align-items:flex-start}
.quest .t{background:var(--g);color:var(--bg);font-weight:800;font-size:17px;padding:2px 6px;flex:1}
.obj{font-size:15px;margin:4px 0 8px}
.clipname{font-size:10px;color:var(--dim);text-align:center;word-break:break-all}
.side{max-width:560px;flex:1 1 320px;min-width:0}select{max-width:100%}.side p,.side div{overflow-wrap:anywhere}
.side h1{font-size:18px;margin:0 0 6px}.side h2{font-size:14px;margin:16px 0 4px;color:#7f7}
button,select{background:#0d1a0d;color:var(--g);border:1px solid var(--dim);font:inherit;padding:4px 8px;margin:2px;cursor:pointer}
.tick{display:inline-block;width:12px;height:12px;border:1px solid var(--g);vertical-align:middle;margin-left:6px}
.tick.on{background:var(--g)}
table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}td{border-bottom:1px solid #143;padding:2px 6px;vertical-align:top;overflow-wrap:anywhere}td:first-child{width:3.2em}
.note{color:#9c9;font-size:12px}
.boot{position:absolute;inset:0;background:#050805;display:none;z-index:5;cursor:pointer}
.boot canvas{position:absolute;inset:0;width:100%;height:100%}
.sys{position:absolute;top:12px;right:34px;font-size:15px;font-weight:700;color:#00E700;z-index:6}
.strip{position:absolute;left:0;right:0;bottom:4px;height:68px;display:flex}
.strip .half{flex:1;display:flex;align-items:center;cursor:pointer}
.strip .half:hover{background:rgba(0,231,0,.06)}
.strip .l{justify-content:flex-start;padding-left:40px}.strip .r{justify-content:flex-end;padding-right:40px}
.strip .t{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);font-weight:800;font-size:26px;pointer-events:none}
.replay{font-size:15px;padding:8px 14px;border-width:2px}
</style></head><body>
<div class="watch"><div class="screen" id="screen" tabindex="0" aria-label="PIP-GO screen. Mouse wheel or arrow keys turn the Crown.">
  <div class="rail" id="rail"></div><div class="sub" id="sub"></div>
  <div class="badge" id="badge"></div>
  <div class="body" id="body"></div>
  <div class="foot" id="foot"></div><div class="mode" id="mode"></div>
  <div class="boot" id="boot" title="Tap to skip"><canvas id="bootcv" width="324" height="394"></canvas></div>
  <div class="sys" id="sys"></div>
</div>
<p><button class="replay" id="crownUp" aria-label="Crown up">▲ Crown</button> <button class="replay" id="crownDown" aria-label="Crown down">▼ Crown</button> <button class="replay" id="tapSel">Tap</button></p>
<p><button class="replay" id="replay">⏻ Replay power-on</button> <button id="wrist">Wrist raise (no boot)</button> <button id="complication">Complication → DATA › LOGS</button></p>
<p class="note"><label><input type="checkbox" id="rm"> Reduce Motion</label> <label><input type="checkbox" id="pa" checked> Power animations</label> <span id="bootinfo"></span></p>
<p class="note" id="status"></p></div>
<div class="side">
<h1>PIP-GO preview <span class="note" id="build"></span></h1>
<p class="note">Generated from the app's own mappings (<code>slots.json</code>, quest categories, engine priorities, 52-app registry, imported clip timing).
The figure and the logo are original stand-ins labelled with the real clip file and frame, timed exactly as the app plays them; your GIFs play in the watch build.
Mouse wheel (one notch = one Crown detent) or ↑/↓ turn the Crown; Enter taps; T toggles TAB mode; Esc closes.
Physical Crown feel and haptics are an on-watch check.</p>
<p>Crown ticks: <span id="ticks">0</span> <span class="tick" id="tickLamp"></span> <span class="note">(one per step; none at an end, on open or on restore)</span></p>
<h2>Try</h2>
<button data-go="stat:STATUS">STAT › STATUS</button><button data-go="stat:SPECIAL">SPECIAL</button><button data-go="inv:TOOLS">INV › TOOLS</button><button data-go="data:QUESTS">DATA › QUESTS</button><button id="tabmode">TAB mode: off</button>
<h2>Simulated events (labelled on screen)</h2>
<button id="raise">Simulated wrist raise</button><label class="note"><input type="checkbox" id="force"> force (skip 1-in-4 and 60 s)</label><br>
<button data-ev="moveRingClosed">Move ring closes</button><button data-ev="exerciseRingClosed">Exercise ring closes</button><button data-ev="standRingClosed">Stand ring closes</button><button data-ev="allRingsClosed">All rings</button><br>
<button data-ev="strengthTraining">Workout: Strength</button><button data-ev="running">Run</button><button data-ev="meditating">Meditation</button><button data-ev="questCompleted">Quest complete</button><button data-ev="lowBatteryWarning">Low battery</button>
<h2>Clip inspector (preview only)</h2>
<select id="picker"></select> <span class="note" id="pickInfo"></span>
<div id="pickWhere" class="note"></div>
<h2>Moments and priorities</h2>
<table id="prio"></table>
</div>
<script>
const D = __DATA__;
const SHELF = {TOOLS:"INV",AID:"STAT",COMMS:"DATA",NAV:"MAP",MEDIA:"RADIO"};
const TABS = [["stat","STAT",["STATUS","SPECIAL","PERKS"]],["inv","INV",["TOOLS","AID","COMMS","NAV","MEDIA"]],["data","DATA",["QUESTS","WORKSHOPS","STATS","LOGS"]],["map","MAP",["WORLD","LOCAL","COMPASS"]],["radio","RADIO",["NOW PLAYING"]]];
const STOPS = TABS.flatMap(([id,,s]) => s.map(x => [id, x]));
const SPECIAL = ["Strength","Perception","Endurance","Charisma","Intelligence","Agility","Luck"];
const QUESTS = [
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000001","Morning run","Run 2 km before breakfast"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000002","Read the field manual","Finish chapter 3"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000003","Dentist appointment","Tuesday 9:30"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000004","Pay the electric bill","Before the 1st"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000005","Pack for the trip","Charger, boots, map"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000006","Clean the garage","Sort the workbench"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000007","Call mom","Sunday evening"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000008","Team meeting notes","Send the report"],
 ["0B1F3C2A-11AA-4C1E-9D3A-000000000009","Water the plants","Balcony and kitchen"]];
// Same rules as PipGoQuestArt: whole-word keywords in order, FNV-1a over the UUID string for a stable pick.
function questSlot(title, obj){const w=new Set((title+" "+obj).toLowerCase().split(/[^a-z]+/));for(const [c,keys] of Object.entries(D.questCategories)) if(keys.some(k=>w.has(k))) return "quest.category."+c;return "quest.neutral";}
function fnv(s, n){if(n<=1) return 0;let h=0xcbf29ce484222325n;for(const ch of new TextEncoder().encode(s)){h^=BigInt(ch);h=(h*0x100000001b3n)&0xffffffffffffffffn;}return Number(h%BigInt(n));}
function questClip(q){const slot=questSlot(q[1],q[2]);let list=D.slots[slot]||[];if(!list.length) list=D.slots["quest.neutral"];return {slot, file:list[fnv(q[0],list.length)]};}

const S = {tab:"stat", section:{stat:"STATUS",inv:"TOOLS",data:"QUESTS",map:"WORLD",radio:"NOW PLAYING"}, sel:{SPECIAL:0, TOOLS:0, QUESTS:0}, tabMode:false,
  ticks:0, wheelAcc:0, event:null, lastSurprise:-1e9, bag:[], tracked:null};
const $ = id => document.getElementById(id);
const screen = $("screen");

// ---- Crown: one detent = one step, a tick only when the selection really moves.
function menuItems(){const sec=S.section[S.tab];
  if(S.tab==="stat"&&sec==="SPECIAL") return SPECIAL;
  // INV: every watch app on five shelves (one per tab's world); only the apps PIP-GO can open are rows.
  if(S.tab==="inv") return D.apps.filter(a=>a.tab===SHELF[sec]&&a.type!=="UNAVAILABLE").map(a=>a.name).sort((a,b)=>a.localeCompare(b));
  if(S.tab==="data"&&sec==="QUESTS") return QUESTS.map(q=>q[1]);
  return null;}
function tick(){S.ticks++;$("ticks").textContent=S.ticks;const l=$("tickLamp");l.classList.add("on");setTimeout(()=>l.classList.remove("on"),90);}
function crown(dir){
  if(S.tabMode){const i=STOPS.findIndex(([t,s])=>t===S.tab&&s===S.section[S.tab]);const j=Math.min(STOPS.length-1,Math.max(0,i+dir));
    if(j!==i){S.tab=STOPS[j][0];S.section[S.tab]=STOPS[j][1];tick();} return render();}
  const items=menuItems(); if(!items) return; const key=S.section[S.tab];
  const i=S.sel[key]||0, j=Math.min(items.length-1,Math.max(0,i+dir));
  if(j!==i){S.sel[key]=j;tick();render();}   // against an end: no change, no tick
}
screen.addEventListener("wheel",e=>{e.preventDefault();
  S.wheelAcc+=e.deltaY; const step=e.deltaMode===1?3:100;         // a notch is ~100 px (or 3 lines)
  while(Math.abs(S.wheelAcc)>=step*0.5){const d=Math.sign(S.wheelAcc);crown(d);S.wheelAcc-=d*step;if(Math.abs(S.wheelAcc)<step*0.5){S.wheelAcc=0;break;}}
},{passive:false});
screen.addEventListener("keydown",e=>{
  if(e.key==="ArrowDown"){crown(1);e.preventDefault();} else if(e.key==="ArrowUp"){crown(-1);e.preventDefault();}
  else if(e.key==="t"||e.key==="T"){toggleTab();} else if(e.key==="Enter"){activate();} else if(e.key==="Escape"){S.detail=null;render();}});
function toggleTab(){S.tabMode=!S.tabMode;$("tabmode").textContent="TAB mode: "+(S.tabMode?"on":"off");render();}
$("tabmode").onclick=()=>{toggleTab();screen.focus();};
function activate(){const sec=S.section[S.tab];
  if(S.tab==="data"&&sec==="QUESTS"){S.detail="quest:"+S.sel.QUESTS;}
  render();}

// ---- Original stand-in figure, timed by the clip's real frame count and interval.
function seed(s){let h=7;for(const c of s) h=(h*31+c.charCodeAt(0))>>>0;return h;}
function drawFigure(cv, file, t, walk){
  const c=cv.getContext("2d"), w=cv.width, h=cv.height; c.clearRect(0,0,w,h);
  const tm=walk?{frames:8,interval:0.15}:(D.timing[file]||{frames:8,interval:0.1});
  const frame=Math.floor((t+(walk?walkOffset:0))/tm.interval)%tm.frames, ph=frame/tm.frames, sw=Math.sin(ph*2*Math.PI), k=walk?0:seed(file)%5;
  c.strokeStyle="#00E700";c.lineWidth=Math.max(2,h/70);c.lineCap="round";
  const cx=w/2, head=h*0.08, neck=h*0.26, hip=h*0.58, leg=h*0.38, arm=h*0.25;
  c.beginPath();c.arc(cx,head+h*0.02,h*0.075,0,7);c.stroke();
  const L=(x,y,a,len)=>{c.moveTo(x,y);c.lineTo(x+Math.sin(a)*len,y+Math.cos(a)*len);};
  c.beginPath();c.moveTo(cx,neck-h*0.08);c.lineTo(cx,hip);
  const lift=walk?0:[0,1,0.4,0.8,0.2][k]*Math.abs(sw)*h*0.06;
  if(walk||k===0){L(cx,neck,0.55*sw,arm);L(cx,neck,-0.55*sw,arm);L(cx,hip,-0.45*sw,leg);L(cx,hip,0.45*sw,leg);}
  else if(k===1){L(cx,neck,Math.PI-0.5-0.3*sw,arm);L(cx,neck,Math.PI+0.5+0.3*sw,arm);L(cx,hip-lift,0.25,leg);L(cx,hip-lift,-0.25,leg);}
  else if(k===2){L(cx,neck,1.4,arm);L(cx,neck,-0.3+0.4*sw,arm);L(cx,hip,0.2,leg);L(cx,hip,-0.2,leg);}
  else if(k===3){L(cx,neck,Math.PI-0.2,arm);L(cx,neck,0.4,arm);L(cx,hip-lift,0.3*sw,leg);L(cx,hip-lift,-0.3*sw,leg);}
  else {L(cx,neck,1.1+0.3*sw,arm);L(cx,neck,-1.1-0.3*sw,arm);L(cx,hip,0.15,leg);L(cx,hip,-0.15,leg);}
  c.stroke();
  c.fillStyle="#00A800";c.font=Math.max(9,h/24)+"px monospace";c.textAlign="center";
  c.fillText((walk?"WALK ":"")+(frame+1)+"/"+tm.frames,cx,h-4);
}

// ---- Rocket rings from the owner's six layers (same drawing as RocketRingsView).
const IMG={};for(const [k,v] of Object.entries(D.layers)){const i=new Image();i.src=v;IMG[k]=i;}
const BANDS=[["move",50.75,8.5],["exercise",35.5,8.8],["stand",20.4,9.2]];
function drawRings(cv, vals){const c=cv.getContext("2d"),k=cv.width/144;c.setTransform(k,0,0,k,0,0);c.clearRect(0,0,144,144);
  BANDS.forEach(([n,r,w],i)=>{const v=vals[i];c.globalAlpha=v==null?0.1:0.22;c.drawImage(IMG[n+"-ring"],0,0,144,144);c.globalAlpha=1;
    const p=Math.min(Math.max(v||0,0),1); if(v==null||p<=0) return;
    c.save();if(p<1){c.beginPath();c.moveTo(72,72);c.arc(72,72,r+w,-Math.PI/2,-Math.PI/2+2*Math.PI*p);c.closePath();c.moveTo(72+w/2,72-r);c.arc(72,72-r,w/2,0,7);c.clip();}
    c.drawImage(IMG[n+"-ring"],0,0,144,144);c.restore();});
  BANDS.forEach(([n,r],i)=>{const v=vals[i];if(v==null) return;const p=Math.min(Math.max(v,0),1),q=p>=1?0:p,a=2*Math.PI*q;
    c.save();c.translate(72+r*Math.sin(a),72-r*Math.cos(a));c.rotate(a);c.drawImage(IMG[n+"-rocket"],-16,-16,32,32);c.restore();});
  c.setTransform(1,0,0,1,0,0);}
let RINGS=[0.62,0.4,0.75];

// ---- Engine: same priorities as PipGoAnimationEngine (highest wins); the walk is home.
function current(now){if(S.event&&now<S.event.until) return S.event; S.event=null; return null;}
function slotClip(slot){const l=D.slots[slot]||[];return l.length?l[Math.floor(Date.now()/30000)%l.length]:null;}
function fire(slot,label,ms){S.event={slot,label,until:performance.now()+ms,prio:D.priorities[slot]??850,file:slotClip(slot)};render();}
document.querySelectorAll("[data-ev]").forEach(b=>b.onclick=()=>{const s=b.dataset.ev;
  if(/RingClosed$/.test(s)){const i={moveRingClosed:0,exerciseRingClosed:1,standRingClosed:2}[s];if(i!=null) RINGS[i]=1; else RINGS=[1,1,1];}
  if(S.event&&S.event.prio>(D.priorities[s]??850)&&performance.now()<S.event.until) return note("Lost to a higher-priority moment ("+S.event.label+")");
  fire(s,(/RingClosed$/.test(s)?"SIMULATED RING CLOSURE · ":"SIMULATED · ")+D.triggers[s],8000);S.tab="stat";S.section.stat="STATUS";render();screen.focus();});
$("raise").onclick=()=>{S.tab="stat";S.section.stat="STATUS";const now=performance.now(),force=$("force").checked;
  if(S.event&&now<S.event.until) return note("Raise ignored: STATUS is not showing the plain walk");
  if(!force&&now-S.lastSurprise<60000) return note("Raise: within the 60 s cooldown, keep walking");
  if(!force&&Math.random()>=0.25) return note("Raise: no surprise this time (1 in 4)");
  if(!S.bag.length) S.bag=[...D.slots.idleRotation].sort(()=>Math.random()-0.5);
  const file=S.bag.shift();S.lastSurprise=now;const t=D.timing[file]||{frames:8,interval:0.1};
  S.event={slot:"surprise",label:"SIMULATED WRIST RAISE · "+file,until:now+t.frames*t.interval*1000,prio:120,file};note("Surprise plays once, then back to the walk");render();screen.focus();};
function note(t){$("status").textContent=t;}
document.querySelectorAll("[data-go]").forEach(b=>b.onclick=()=>{const [t,s]=b.dataset.go.split(":");S.tab=t;S.section[t]=s;S.detail=null;render();screen.focus();});

// ---- Rendering. Only the visible figure is animated.
let anim=[];
function render(){
  $("rail").innerHTML=TABS.map(([id,t])=>`<span class="${id===S.tab?"on":""}" data-tab="${id}">${t}</span>`).join("");
  $("rail").querySelectorAll("span").forEach(s=>s.onclick=()=>{S.tab=s.dataset.tab;S.detail=null;render();});
  const secs=TABS.find(t=>t[0]===S.tab)[2], sec=S.section[S.tab];
  $("sub").innerHTML=(S.tab==="stat"&&sec==="STATUS")?"":secs.map(s=>`<span class="${s===sec?"on":""}" data-s="${s}">${s}</span>`).join("");
  $("sub").querySelectorAll("span").forEach(x=>x.onclick=()=>{S.section[S.tab]=x.dataset.s;render();});
  $("mode").textContent=(S.tab==="stat"&&S.section.stat==="STATUS")?"":(S.tabMode?"⟲ TAB":"⟲ SCR"); anim=[];
  const ev=current(performance.now()), home=S.tab==="stat"&&S.section.stat==="STATUS"&&!S.detail;
  $("badge").style.display=ev&&home?"block":"none"; if(ev) $("badge").textContent=ev.label;
  const B=$("body"); const now=new Date();
  $("foot").innerHTML=`<span class="time">${now.toLocaleTimeString([], {hour:"numeric",minute:"2-digit"})}</span>`;
  B.style.bottom="44px";
  if(S.tab==="stat"&&sec==="STATUS"){
    B.style.top="60px";
    B.style.bottom="76px";
    B.innerHTML=`<div class="hero" style="justify-content:center"><div style="text-align:center"><canvas id="fig" width="140" height="222"></canvas><div class="clipname" id="figname">built-in walk</div></div></div><div class="name">Go Decker</div>`;
    $("foot").innerHTML=`<div class="strip"><div class="half l" id="qBtn" role="button" aria-label="Current Quest"><img src="${D.questlog}" alt="" style="height:44px;width:auto"></div>
      <div class="half r" id="rBtn" role="button" aria-label="Activity Rings"><canvas id="rings" width="96" height="96" style="width:48px;height:48px"></canvas></div>
      <div class="t">${new Date().toLocaleTimeString([], {hour:"numeric",minute:"2-digit"})}</div></div>`;
    anim.push(t=>{const e=current(performance.now());drawFigure($("fig"),e?e.file:null,t,!e);$("figname").textContent=e?e.file:"built-in walk";if(!e) $("badge").style.display="none";});
    drawRings($("rings"),RINGS);
    $("qBtn").onclick=()=>{S.tab="data";S.section.data="QUESTS";if(S.tracked!=null){S.sel.QUESTS=S.tracked;S.detail="quest:"+S.tracked;}else S.detail="picker";render();};
    $("rBtn").onclick=()=>{S.detail="rings";render();};
    if(S.detail==="rings"){B.style.bottom="44px";$("foot").innerHTML="";B.innerHTML=`<div style="text-align:center">ACTIVITY · TODAY<br><canvas id="rings2" width="220" height="220"></canvas></div>`+
      ["MOVE","EXERCISE","STAND"].map((n,i)=>`<div class="row"><span>${n}</span><span>${Math.round(RINGS[i]*100)}%</span></div>`).join("");drawRings($("rings2"),RINGS);}
  } else {
    B.style.top="84px";
    const items=menuItems();
    if(S.tab==="data"&&sec==="QUESTS"){
      const i=S.sel.QUESTS, q=QUESTS[i], clip=questClip(q);
      if(S.detail==="picker"){B.innerHTML=`<div class="row">TRACK A QUEST</div>`+QUESTS.slice(0,5).map((x,n)=>`<div class="row ${n===0?"sel":""}" data-pick="${n}">${x[1]}</div>`).join("");
        B.querySelectorAll("[data-pick]").forEach(r=>r.onclick=()=>{S.tracked=+r.dataset.pick;S.sel.QUESTS=S.tracked;S.detail="quest:"+S.tracked;render();});return;}
      if(S.detail&&S.detail.startsWith("quest:")){B.innerHTML=`<div class="row sel">${q[1]}</div><div class="obj">${q[2]}</div>
        <div class="row" id="track">${S.tracked===i?"◆ Tracked (tap to untrack)":"Track this quest"}</div><div class="row" id="back">Close</div>`;
        $("track").onclick=()=>{S.tracked=S.tracked===i?null:i;render();};$("back").onclick=()=>{S.detail=null;render();};return;}
      const start=Math.max(0,Math.min(i-1,QUESTS.length-3));
      B.innerHTML=QUESTS.slice(start,start+4).map((x,k)=>{const n=start+k;
        if(n===i) return `<div class="quest" id="qsel"><div style="flex:1"><div class="t">${x[1]}</div>${S.tracked===n?'<div class="clipname">◆ TRACKED</div>':""}</div>
          <div><canvas id="qfig" width="76" height="96"></canvas><div class="clipname">${clip.file}</div></div></div><div class="obj">${x[2]}</div>`;
        return `<div class="row" data-n="${n}"><span>${x[1]}</span><span>${S.tracked===n?"◆":""}</span></div>`;}).join("");
      B.querySelectorAll("[data-n]").forEach(r=>r.onclick=()=>{S.sel.QUESTS=+r.dataset.n;render();});
      $("qsel").onclick=()=>{S.detail="quest:"+i;render();};
      anim.push(t=>drawFigure($("qfig"),clip.file,t,false));
      screen.dataset.quest=q[1]; screen.dataset.questClip=clip.file; screen.dataset.questSlot=clip.slot;
    } else if(items){
      const key=sec, i=S.sel[key]||0, start=Math.max(0,Math.min(i-3,items.length-7));
      B.innerHTML=items.slice(start,start+7).map((x,k)=>`<div class="row ${start+k===i?"sel":""}" data-n="${start+k}">${x}</div>`).join("");
      B.querySelectorAll("[data-n]").forEach(r=>r.onclick=()=>{S.sel[key]=+r.dataset.n;render();});
    } else B.innerHTML=`<p class="note">${sec}: the Crown scrolls this screen normally (no selection).</p>`;
  }
  screen.dataset.selected=JSON.stringify(S.sel); screen.dataset.tab=S.tab+":"+sec;
}
function loop(ts){const t=ts/1000;anim.forEach(f=>{try{f(t);}catch(e){}});if(S.event&&performance.now()>=S.event.until){S.event=null;render();}requestAnimationFrame(loop);}
setInterval(()=>{const t=new Date().toLocaleTimeString([], {hour:"numeric",minute:"2-digit"});$("sys").textContent=t;const st=document.querySelector(".strip .t");if(st) st.textContent=t;},5000);

// ---- Side panels
$("build").textContent="· source "+D.commit;
const users={};for(const [slot,files] of Object.entries(D.slots)) files.forEach(f=>(users[f]=users[f]||[]).push(slot));
$("picker").innerHTML=D.files.map(f=>`<option>${f}</option>`).join("");
$("picker").onchange=()=>{const f=$("picker").value,t=D.timing[f]||{};$("pickInfo").textContent=`${t.frames} frames · ${Math.round(t.interval*1000)} ms (${t.source})`;
  $("pickWhere").textContent="Used by: "+((users[f]||[]).join(", ")||"nothing");S.event={slot:"inspect",label:"CLIP INSPECTOR · "+f,until:performance.now()+Math.max(3000,t.frames*t.interval*1000*2),prio:9999,file:f};
  S.tab="stat";S.section.stat="STATUS";S.detail=null;render();};
$("prio").innerHTML=Object.entries(D.priorities).sort((a,b)=>b[1]-a[1]).map(([k,p])=>`<tr><td>${p}</td><td>${k}</td><td>${D.triggers[k]}</td><td>${(D.slots[k]||["built-in"]).join(", ")}</td></tr>`).join("");
// ---- Boot: glass → phosphor line opens over 0.5 s on the logo's first frame → logo once at authored speed →
// cross-fade straight into STAT › STATUS with the walk mid-stride. Same timing as PipGoPowerSplash.
const REVEAL=0.5, BOOT=D.slots.boot&&D.slots.boot[0], BT=D.timing[BOOT]||{frames:67,interval:0.0403};
let boot=null, walkOffset=0;
$("bootinfo").textContent=`Boot clip ${BOOT}: ${BT.frames} frames × ${Math.round(BT.interval*1000)} ms = ${(BT.frames*BT.interval).toFixed(2)} s after the ${REVEAL} s reveal`;
function drawEmblem(c,w,h,i,n){   // original stand-in for the logo clip: a ring that draws itself, then a bar
  const p=n>1?i/(n-1):1, cx=w/2, cy=h/2, r=Math.min(w,h)*0.28;
  c.strokeStyle="rgba(0,231,0,.28)";c.lineWidth=2;c.beginPath();c.arc(cx,cy,r,0,7);c.stroke();   // visible on frame 1
  c.fillStyle="#00E700";c.beginPath();c.arc(cx,cy-r,5,0,7);c.fill();
  c.strokeStyle="#00E700";c.lineWidth=5;c.beginPath();c.arc(cx,cy,r,-Math.PI/2,-Math.PI/2+2*Math.PI*Math.min(1,p*1.6));c.stroke();
  const b=Math.max(0,Math.min(1,(p-0.5)*2.2));c.fillStyle="#00E700";c.fillRect(cx-r*1.3*b,cy-4,2*r*1.3*b,8);
  c.fillStyle="#00A800";c.font="11px monospace";c.textAlign="center";c.fillText(`${BOOT}  ${i+1}/${n}`,cx,h-30);
}
function bootFrame(){if(!boot) return;const t=(performance.now()-boot.t0)/1000, cv=$("bootcv"), c=cv.getContext("2d"), w=cv.width, h=cv.height;
  c.fillStyle="#050805";c.fillRect(0,0,w,h);
  const open=Math.min(1,t/REVEAL), e=1-Math.pow(1-open,3), band=Math.max(2,h*e);
  const idx=t<=REVEAL?0:Math.min(BT.frames-1,Math.floor((t-REVEAL)/BT.interval));
  c.save();c.beginPath();c.rect(0,h/2-band/2,w,band);c.clip();drawEmblem(c,w,h,idx,BT.frames);c.restore();
  if(open<1){c.fillStyle=`rgba(0,231,0,${0.10*(1-open)})`;c.fillRect(0,h/2-band/2,w,band);
    c.fillStyle=`rgba(0,231,0,${1-0.6*open})`;c.shadowColor="#00E700";c.shadowBlur=6;c.fillRect(0,h/2-band/2-0.75,w,1.5);c.fillRect(0,h/2+band/2-0.75,w,1.5);c.shadowBlur=0;}
  screen.dataset.boot=`${t<=REVEAL?"reveal":"logo"}:${idx}`;
  if(t>=REVEAL+BT.frames*BT.interval) return endBoot();
  requestAnimationFrame(bootFrame);}
function endBoot(){if(!boot) return;boot=null;screen.dataset.boot="done";const L=$("boot");
  L.style.transition="opacity .18s ease-out";L.style.opacity="0";setTimeout(()=>{L.style.display="none";L.style.transition="";},190);
  walkOffset=4.5*0.15-((performance.now()/1000)%(8*0.15));}           // walk enters mid-stride (frame 5 of 8)
function powerOn(){S.tab="stat";S.section.stat="STATUS";S.detail=null;S.event=null;render();   // STATUS ready underneath
  if($("rm").checked||!$("pa").checked){screen.dataset.boot="skipped";$("boot").style.display="none";walkOffset=4.5*0.15-((performance.now()/1000)%1.2);return;}
  const L=$("boot");L.style.display="block";L.style.opacity="1";boot={t0:performance.now()};requestAnimationFrame(bootFrame);}
$("boot").onclick=endBoot;                                              // one tap skips
$("replay").onclick=powerOn;
$("crownUp").onclick=()=>crown(-1); $("crownDown").onclick=()=>crown(1); $("tapSel").onclick=activate;   // phone: no wheel or keys
$("wrist").onclick=()=>{note("Wrist raise: resumes this screen at once (no boot)");if(S.tab==="stat"&&S.section.stat==="STATUS") $("raise").click();};
$("complication").onclick=()=>{if(boot){boot=null;$("boot").style.display="none";}S.tab="data";S.section.data="LOGS";S.detail=null;render();note("Complication link: opens its destination directly, even mid-boot");};
$("sys").textContent=new Date().toLocaleTimeString([], {hour:"numeric",minute:"2-digit"});
render();requestAnimationFrame(loop);screen.focus();powerOn();
</script></body></html>
"""
OUT.write_text(HTML.replace("__DATA__", json.dumps(data)), encoding="utf-8")
print("wrote", OUT, f"({OUT.stat().st_size // 1024} KB, {len(timing)} clips timed, source {commit})")
