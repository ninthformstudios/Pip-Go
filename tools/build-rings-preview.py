"""40 mm STATUS preview (browser mock, 324x394 px): the supplied quest-log clipboard (static), an original stand-in
figure where Vault Boy walks on the watch, and the rocket rings drawn with the same geometry as PipGoRingGeometry.
Also a strip of ring states 0..100 %, over goal and unavailable. Writes Prototype/rings-preview.html."""
import base64, json
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
clip = base64.b64encode((ROOT / "Design/Sprites/quest-log.png").read_bytes()).decode()
page = r"""<!DOCTYPE html><html><head><meta charset="utf-8"><title>PIP-GO rocket rings preview</title><style>
body{margin:0;background:#0a0d0a;color:#00E700;font:13px system-ui;padding:16px}
.w{width:324px;height:394px;background:#101710;position:relative;display:inline-block;margin:0 12px 12px 0;vertical-align:top}
.rail{position:absolute;top:84px;left:20px;right:20px;display:flex;justify-content:space-between;font:800 18px system-ui;border-bottom:2px solid #00E700}
.rail b{border:2px solid #00E700;border-bottom:0;padding:0 4px}
.lbl{color:#00A800;font-size:12px}
</style></head><body>
<div class="w" id="watch"><div style="position:absolute;right:20px;top:20px;font:600 34px system-ui;color:#fff">10:09</div>
<div class="rail"><b>STAT</b><span>INV</span><span>DATA</span><span>MAP</span><span>RADIO</span></div>
<img id="clip" src="data:image/png;base64,__CLIP__" style="position:absolute;left:26px;top:190px;width:76px;height:76px;image-rendering:auto">
<canvas id="fig" width="112" height="196" style="position:absolute;left:106px;top:134px"></canvas>
<canvas id="ring" width="76" height="76" style="position:absolute;left:222px;top:190px"></canvas>
<div style="position:absolute;top:334px;width:100%;text-align:center;font-size:13px">Go Decker</div>
<div style="position:absolute;bottom:8px;left:94px;width:136px;height:34px;background:#1B2E1B;font:800 26px system-ui;text-align:center;line-height:34px">10:09</div></div>
<div id="strip"></div>
<p class="lbl">Browser mock at 324 x 394 px (40 mm SE). Rings use the same maths as PipGoRingGeometry. Stand-in stick figure in place of the character art.</p>
<script>
const BANDS=[[50/54,9/54],[35/54,9/54],[19.5/54,9.5/54]], COL=['#26F506','#5ACC40','#2EA52B'];
const tipAngle=f=>-Math.PI/2+2*Math.PI*Math.min(Math.max(f,0),1);
function rocket(x,len,th,col){x.beginPath();const w=len,h=th,X=-len*.45,Y=-th/2;
 x.moveTo(X+w,Y+h*.5);x.quadraticCurveTo(X+w*.86,Y+h*.3,X+w*.62,Y+h*.3);x.lineTo(X+w*.22,Y+h*.34);x.lineTo(X+w*.04,Y+h*.04);x.lineTo(X,Y+h*.4);
 x.lineTo(X+w*.1,Y+h*.5);x.lineTo(X,Y+h*.6);x.lineTo(X+w*.04,Y+h*.96);x.lineTo(X+w*.22,Y+h*.66);x.lineTo(X+w*.62,Y+h*.7);x.quadraticCurveTo(X+w*.86,Y+h*.7,X+w,Y+h*.5);
 x.closePath();x.fillStyle=col;x.fill();x.lineWidth=Math.max(.5,th*.05);x.strokeStyle='rgba(16,23,16,.55)';x.stroke();
 x.beginPath();x.arc(X+w*.62+th*.11,0,th*.11,0,7);x.fillStyle='#101710';x.fill();}
function rings(cv,fr){const x=cv.getContext('2d'),S=cv.width,c=S/2,outer=S/2*.96;x.clearRect(0,0,S,S);
 fr.forEach((f,i)=>{const r=outer*BANDS[i][0],w=outer*BANDS[i][1];
  x.lineWidth=w;x.strokeStyle=f==null?'rgba(89,89,89,.35)':COL[i]+'29';x.beginPath();x.arc(c,c,r,0,7);x.stroke();if(f==null)return;
  const p=Math.min(Math.max(f,0),1);if(p>1e-4){x.strokeStyle=COL[i];x.lineCap='round';x.beginPath();x.arc(c,c,r,-Math.PI/2,tipAngle(p),false);x.stroke();}
  const a=tipAngle(p);x.save();x.translate(c+r*Math.cos(a),c+r*Math.sin(a));x.rotate(a+Math.PI/2);rocket(x,w*2.3,w*1.5,COL[i]);x.restore();});}
function figure(t){const cv=document.getElementById('fig'),x=cv.getContext('2d'),W=cv.width,H=cv.height,s=Math.sin((Math.floor(t/150)%8)/8*2*Math.PI);
 x.clearRect(0,0,W,H);x.strokeStyle='#00E700';x.lineWidth=4;x.lineCap='round';x.beginPath();x.arc(W/2,30,18,0,7);x.stroke();x.beginPath();
 x.moveTo(W/2,48);x.lineTo(W/2,118);const L=(X,Y,a,l)=>{x.moveTo(X,Y);x.lineTo(X+Math.sin(a)*l,Y+Math.cos(a)*l)};
 L(W/2,58,.55*s,52);L(W/2,58,-.55*s,52);L(W/2,118,-.45*s,74);L(W/2,118,.45*s,74);x.stroke();}
let cur=[0,0,0],from=[0,0,0],to=[0.62,0.45,0.9],start=performance.now();
function ease(u){return u<.5?2*u*u:1-Math.pow(-2*u+2,2)/2}
function frame(t){const u=Math.min(1,(t-start)/400);cur=from.map((a,i)=>a+(to[i]-a)*ease(u));rings(document.getElementById('ring'),cur);figure(t);requestAnimationFrame(frame);}
requestAnimationFrame(frame);
window.setRings=v=>{from=cur.slice();to=v;start=performance.now();};
const strip=document.getElementById('strip');
[[0,'0 %'],[0.25,'25 %'],[0.5,'50 %'],[0.75,'75 %'],[1,'100 %'],[1.5,'150 % (closed)'],[null,'unavailable']].forEach(([f,l])=>{
 const d=document.createElement('div');d.style.cssText='display:inline-block;text-align:center;margin:4px 6px';
 const cv=document.createElement('canvas');cv.width=cv.height=120;rings(cv,[f,f,f]);d.appendChild(cv);
 const t=document.createElement('div');t.className='lbl';t.textContent=l;d.appendChild(t);strip.appendChild(d);});
</script></body></html>""".replace("__CLIP__", clip)
(ROOT / "Prototype/rings-preview.html").write_text(page)
print("wrote Prototype/rings-preview.html")
