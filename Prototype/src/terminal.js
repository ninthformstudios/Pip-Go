import registry from "../module-registry.json" with {type:"json"};
import {browserUtilities} from "./console-utilities.js";
import {character,head,action,row,escapeHTML,scope,mapPlot,compass,readout} from "./display.js";
import {journalSummary,journalView} from "./journal-view.js";
import {restoreFieldData,formatElapsed,dayKey} from "./field-data.js";
import {watchAppDirectory} from "./watch-apps.js";
const $=s=>document.querySelector(s), panel=$("#panel");
const get=k=>localStorage.getItem("pipgo."+k), set=(k,v)=>localStorage.setItem("pipgo."+k,v);
const sections={stat:["Status","Special","Perks"],inv:[],data:["Quests","Workshops","Stats","Logs"],map:["World","Local","Compass"],radio:["Now Playing","Library","Signals"]};
for (const [name, tabs] of Object.entries(sections)) {
 if (name !== "inv") tabs.push("Modules");
}
let tab=Object.hasOwn(sections,get("tab"))?get("tab"):"stat", sub, clockMode=get("surface") ? get("surface")==="clock" : !get("tab"), attr=0;
const state={logLimit:25}, db=restoreFieldData(get("journal")), uid=()=>crypto.randomUUID();
const commit=()=>set("journal",JSON.stringify(db));
const record=(type,title)=>{db.events.unshift({id:uid(),when:new Date().toISOString(),type,title});commit()};
const journal=journalView({state,db,panel,get,set,commit,record,redraw:render,uid});
const directory=watchAppDirectory({panel,get,set,uid,redraw:render});
const utilities=browserUtilities({get,set,panel,redraw:render});
let ownerList=get("inv.owner")==="true";
const selectedModule=()=>registry.find(m=>m.tab.toLowerCase()===tab && String(m.id)===get("module."+tab));
const catalogActive=()=>tab==="inv" || sub==="Modules";
function moduleList(){
 const entries=registry.filter(m=>m.tab.toLowerCase()===tab);
 if(tab==="inv")entries.sort((a,b)=>a.appleApp.localeCompare(b.appleApp));
 const selected=get("entry."+tab) || String(entries[0]?.id);
 return head(tab==="inv"?"App catalog":"Modules",String(entries.length))+
   '<ul class="app-directory" aria-label="Selected applications">'+entries.map(m=>'<li>'+row(m.appleApp,"module:"+m.id,String(m.id)===selected,m.category)+'</li>').join("")+'</ul>'+
   (tab==="inv"?action("My app names","owner-list"):'');
}
function listScreen(){
 if(ownerList && tab==="inv")return action("Back to inventory","owner-back")+directory.screen();
 const m=selectedModule();
 if(!m)return moduleList();
 const preview=previewFor(m);
 return '<div class="module-top">'+action("Back to list","module-back")+'</div>'+head(m.appleApp,m.category)+
   preview+'<details class="capabilities"'+(preview?'':' open')+'><summary>Watch integration</summary>'+
   readout("Scope",m.type)+'<p>'+escapeHTML(m.explanation)+'</p>'+
   (m.operations.length?'<ul>'+m.operations.map(op=>'<li>'+escapeHTML(op)+'</li>').join("")+'</ul>':'')+
   (m.permissions.length?readout("Access",m.permissions.join(", ")):'')+
   (m.hardware.length?readout("Hardware",m.hardware.join(", ")):'')+'</details>';
}
function mapSearch(world){
 return (world?mapPlot([],null):"")+'<form action="https://maps.apple.com/" target="_blank" rel="noopener"><label>Destination<input name="q" required placeholder="Place or address"></label><button class="action solid">Find in Apple Maps ↗</button></form>';
}
function previewFor(m) {
 const utility=utilities.screen(m.appleApp);
 if(utility)return utility;
 switch(m.appleApp) {
 case "Stopwatch":return activityControls(true);
 case "Notes":return journal.noteBox();
 case "Music":case "Podcasts":case "Audiobooks":case "Now Playing":return action("Open local audio deck","local-media");
 case "Settings":return action("Toggle screen texture","toggle-texture");
 case "Tips":return '<p>Select a tab, then a module. Use the Back to list button to return. Under INV, My app names keeps your own directory.</p>';
 case "Reminders":return action("Open local quests","local-quests");
 case "Maps":return mapSearch(true);
 case "Compass":return compass(heading)+readout("Browser heading",heading===null?"Unavailable":Math.round(heading)+"°")+action("Read device orientation","orient");
 default:return "";
 }
}
let activityExpanded=false;
const player=new Audio();player.controls=true;
let audioURL="",track="",battery="—",heading=null;
const start=()=>Number(get("start")), elapsed=()=>Number(get("elapsed"))+(start()?Date.now()-start():0);
function activityControls(forceOpen=false) {
 const today=db.events.filter(e=>e.type==="water"&&dayKey(new Date(e.when))===dayKey()).length;
 return '<details id="activity"'+(activityExpanded||forceOpen?' open':'')+'><summary>Activity tools</summary><div class="activity-tools">'+
   '<h2 id="elapsed" aria-label="Elapsed time"></h2><label class="check"><input type="checkbox" id="rope"> Jump-rope timer</label>'+
   action(start()?"Stop stopwatch":"Start stopwatch","run",true)+action("Reset stopwatch","reset")+
   action("Log a water break","water")+readout("Water breaks today",today)+'</div></details>';
}
function screen(){
 if(clockMode)return head("PIP-GO","FIELD CLOCK")+'<h2 id="bigclock" class="time-display"></h2>'+readout("Date",new Date().toLocaleDateString())+readout("Power",battery)+action("Enter terminal","enter",true);
 if(catalogActive())return listScreen();
 if(tab==="data")return journal.screen(sub);
 if(sub==="Status")return head("Condition","STATUS")+'<div class="hero">'+character(start()&&get("rope")==="true")+'</div>'+readout("Power",battery)+'<small>Browser power · activity sensing on watch</small>'+activityControls();
 if(sub==="Special"||sub==="Perks"){
 const {metrics,perks}=journalSummary(db), list=sub==="Special"?metrics:perks;
 const i=Math.min(attr,list.length-1);
 return head(sub,"FIELD RECORD")+list.map((m,j)=>row(m[0],"attr:"+j,j===i,sub==="Perks"?m[1]+"/"+m[2]:m[1])).join("")+'<small>'+escapeHTML(list[i][3])+'</small>';
 }
 if(sub==="Compass")return head("Compass")+compass(heading)+readout("Absolute heading",heading===null?"Unavailable":Math.round(heading)+"°")+action("Read device orientation","orient");
 if(tab==="map")return head(sub,sub==="World"?"SCHEMATIC":"PLACE SEARCH")+(sub==="World"?mapPlot([],null):"")+'<form action="https://maps.apple.com/" target="_blank" rel="noopener"><label>Destination<input name="q" required placeholder="Place or address"></label><button class="action solid">Find in Apple Maps ↗</button></form>';
 return head(sub,"AUDIO")+scope(!player.paused,!!track)+(sub==="Signals"?readout("Source",track||"No local audio selected"): '<label>Select local audio<input type="file" accept="audio/*"></label><div id="deck"></div>')+'<small>Browser file player · system Now Playing on watch</small>';
}
function tick(){
 const time=new Date().toLocaleTimeString([],{hour:"2-digit",minute:"2-digit"});
 $("#clock").textContent=time;if($("#bigclock"))$("#bigclock").textContent=time;
 if($("#elapsed"))$("#elapsed").textContent=formatElapsed(elapsed());
 $("#power").textContent="PWR "+battery;
 utilities.tick();
}
function render(){
 sub=sections[tab].includes(get("sub."+tab))?get("sub."+tab):sections[tab][0];
 document.querySelectorAll("[data-tab]").forEach(b=>b.setAttribute("aria-selected",b.dataset.tab===tab));
 $("#tabs").hidden=clockMode;
 $("#subs").innerHTML=clockMode?"":sections[tab].map(s=>'<button data-sub="'+s+'" aria-current="'+(s===sub)+'">'+s+'</button>').join("");
 $("#subs").hidden=clockMode||sections[tab].length===0;
 panel.innerHTML=screen();panel.scrollTop=0;journal.bind();directory.bind();utilities.bind();
 if($("#activity"))$("#activity").ontoggle=e=>{activityExpanded=e.target.open};
 if($("#rope")){$("#rope").checked=get("rope")==="true";$("#rope").disabled=!!start();$("#rope").onchange=e=>set("rope",e.target.checked)}
 if($("#deck")){$("#deck").append(player);$('input[type=file]').onchange=e=>{const f=e.target.files[0];if(!f)return;if(audioURL)URL.revokeObjectURL(audioURL);track=f.name;player.src=audioURL=URL.createObjectURL(f);player.play().catch(()=>{});render()}}
 tick();
}
function openTab(t){tab=t;set("tab",t);clockMode=false;set("surface","terminal");ownerList=false;set("inv.owner",false);state.editor="";activityExpanded=false;directory.close();render()}
document.addEventListener("click",async e=>{
 const b=e.target.closest("button");if(!b)return;
 if(b.dataset.tab)return openTab(b.dataset.tab);
 if(b.dataset.sub){set("sub."+tab,b.dataset.sub);state.editor="";attr=0;render();return}
 if(b.id==="clock"){set("surface","clock");clockMode=true;render();return}
 if(b.id==="effect"){const clear=$("#watch").classList.toggle("clear");set("clear",clear);b.setAttribute("aria-pressed",!clear);return}
 if(b.id==="standby"||b.id==="wake"){$("#sleep").hidden=b.id==="wake";$("#watch").classList.toggle("paused",!$("#sleep").hidden);return}
 if(!b.dataset.action)return;
 const [cmd,id]=b.dataset.action.split(":");
 if(cmd.startsWith("apps-"))return directory.handle(cmd,id);
 if(utilities.handle(cmd,id))return;
 if(cmd==="module"){set("module."+tab,id);set("entry."+tab,id);render();panel.querySelector(".module-top button")?.focus();return}
 if(cmd==="module-back"){
   const id=get("module."+tab);set("module."+tab,"");render();
   panel.querySelector('[data-action="module:'+CSS.escape(id)+'"]')?.focus();return;
 }
 if(cmd==="owner-list"){ownerList=true;set("inv.owner",true);render();return}
 if(cmd==="owner-back"){ownerList=false;set("inv.owner",false);directory.close();render();return}
 if(cmd==="toggle-texture"){$("#effect").click();return}
 if(cmd==="local-media"){set("sub.radio","Library");openTab("radio");return}
 if(cmd==="local-quests"){set("sub.data","Quests");openTab("data");return}
 if(cmd==="enter"){clockMode=false;set("surface","terminal")}
 else if(cmd==="attr")attr=Number(id);
 else if(cmd==="water")record("water","Water break");
 else if(cmd==="run"){if(start()){set("elapsed",elapsed());set("start",0)}else set("start",Date.now())}
 else if(cmd==="reset"){set("elapsed",0);set("start",0)}
 else if(cmd==="orient"){const read=e=>{heading=Number.isFinite(e.webkitCompassHeading)?e.webkitCompassHeading:e.absolute&&Number.isFinite(e.alpha)?(360-e.alpha)%360:null;if(sub==="Compass" || selectedModule()?.appleApp==="Compass")render()};try{if(window.DeviceOrientationEvent?.requestPermission)await DeviceOrientationEvent.requestPermission();window.addEventListener("deviceorientationabsolute",read,{once:true});window.addEventListener("deviceorientation",read,{once:true})}catch{}}
 else return journal.handle(cmd,id);
 render();
});
$("#tabs").onkeydown=e=>{const keys=Object.keys(sections),dir=e.key==="ArrowLeft"?-1:e.key==="ArrowRight"?1:0;if(dir){openTab(keys[(keys.indexOf(tab)+dir+5)%5]);document.querySelector('[data-tab="'+tab+'"]').focus()}};
navigator.getBattery?.().then(b=>{battery=Math.round(b.level*100)+"%";if(clockMode||sub==="Status")render();else tick()}).catch(()=>{});
$("#watch").classList.toggle("clear",get("clear")==="true");
$("#effect").setAttribute("aria-pressed",get("clear")!=="true");
render();setInterval(()=>{if(!document.hidden&&$("#sleep").hidden)tick()},1000);
