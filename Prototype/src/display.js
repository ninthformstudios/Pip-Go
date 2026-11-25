const escapeHTML = value => String(value ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;", "<":"&lt;", ">":"&gt;", '"':"&quot;", "'":"&#39;"}[c]));
const head = (title, meta = "") => `<div class="head"><h1>${escapeHTML(title)}</h1><small>${escapeHTML(meta)}</small></div>`;
const readout = (label, value) => `<div class="reading"><span>${escapeHTML(label)}</span><b>${escapeHTML(value)}</b></div>`;
const action = (label, command, solid = false) => `<button type="button" class="action ${solid ? "solid" : ""}" data-action="${escapeHTML(command)}">${escapeHTML(label)}</button>`;
const row = (label, command, selected = false, suffix = "") => `<button type="button" class="row ${selected ? "active" : ""}" data-action="${escapeHTML(command)}"><span>${escapeHTML(label)}</span><span class="suffix">${escapeHTML(suffix)}</span></button>`;
const bar = (value, total) => `<span class="tickbar" role="meter" aria-label="Progress" aria-valuemin="0" aria-valuemax="${total || 1}" aria-valuenow="${Math.min(value, total)}"><i style="width:${total ? Math.min(100, 100 * value / total) : 0}%"></i></span>`;
const frameURL = (folder, i) => "./reference/" + folder + "/" + i + ".png";
function character(rope) {
  const count = rope ? 4 : 8, step = rope ? 200 : 150;
  const images = Array.from({length:count}, (_, i) => `<img alt="" src="${frameURL(rope ? "endurance" : "walk", i)}" style="--delay:${(i - count) * step}ms">`).join("");
  return `<div class="rope-loop ${rope ? "" : "walking"}" role="img" aria-label="Vault Boy ${rope ? "jumping rope" : "walking"}">${images}</div>`;
}
// Original simplified coastline drawing in longitude/latitude coordinates, for the offline locator.
const land = [
  "-168,66 -150,72 -130,69 -117,73 -97,73 -82,66 -58,53 -62,46 -74,42 -81,32 -80,25 -89,29 -97,26 -98,19 -87,21 -88,16 -78,8 -84,9 -93,16 -105,20 -116,30 -125,48 -137,57 -154,58",
  "-81,12 -72,12 -60,7 -51,3 -35,-6 -41,-21 -51,-29 -57,-38 -68,-55 -73,-46 -72,-29 -80,-4",
  "-54,60 -47,61 -22,72 -20,81 -41,83 -62,78", "-17,15 -16,28 -5,35 9,37 17,32 32,32 35,24 43,12 51,12 48,3 42,-5 39,-18 32,-30 22,-35 16,-29 12,-17 9,-1 0,5 -11,6",
  "-10,36 -6,44 -2,47 2,50 8,55 5,61 20,70 31,70 28,61 39,66 65,72 100,77 137,71 174,68 179,61 156,53 143,47 139,37 131,42 124,39 121,30 112,22 105,17 108,12 105,9 100,14 103,2 97,9 93,20 88,22 79,7 73,20 67,25 56,26 52,17 45,13 39,19 33,29 30,37 23,40 18,40 13,45 7,43 2,41",
  "112,-22 116,-19 123,-16 132,-12 138,-16 142,-11 148,-20 153,-28 149,-38 138,-35 130,-32 116,-35",
  "130,32 135,33 140,39 144,44 142,37 137,34","-10,50 -5,50 -2,55 -5,59 -8,56","46,-13 50,-16 47,-25 44,-23"
];
function mapPlot(points, selected) {
  const pins = points.map(p => `<g transform="translate(${p.lon},${-p.lat})"><path d="M0 -5 L4 0 L0 5 L-4 0Z" fill="var(--phosphor)"/>${p.id === selected ? '<circle r="9" fill="none" stroke="var(--bright)" stroke-width="1.8"/>' : ""}</g>`).join("");
  return `<svg class="map-plot" role="img" aria-label="Schematic world locator" viewBox="-180 -84 360 148"><g stroke="var(--faint)" stroke-width=".7">${[-120,-60,0,60,120].map(x=>`<path d="M${x} -85v150"/>`).join("")}${[-60,-30,0,30,60].map(y=>`<path d="M-180 ${y}h360"/>`).join("")}</g><g transform="scale(1 -1)" fill="var(--band)" stroke="var(--line)" stroke-width=".75">${land.map(p=>`<polygon points="${p}"/>`).join("")}</g>${pins}</svg>`;
}
function scope(playing, hasTrack) {
  const wave = "0,55 5,53 9,57 13,55 16,42 20,75 24,25 28,81 32,37 36,61 40,54 44,55 48,49 52,58 56,54";
  const points = Array.from({length:5},(_,i)=>wave.split(" ").map(p=>{const [x,y]=p.split(",");return `${Number(x)+i*60},${y}`;}).join(" ")).join(" ");
  return `<svg class="scope ${playing ? "playing" : ""}" viewBox="0 0 180 106" preserveAspectRatio="none" role="img" aria-label="${playing ? "Animated playback trace" : hasTrack ? "Paused trace" : "Idle trace"}"><path d="M0 25H180M0 55H180M0 80H180M30 0V106M60 0V106M90 0V106M120 0V106M150 0V106" fill="none" stroke="var(--faint)"/><polyline class="trace" points="${hasTrack ? points : "0,55 180,55"}"/></svg>`;
}
function compass(heading) {
  const rotation = heading === null ? 0 : -heading;
  return `<svg class="compass" viewBox="0 0 148 120" role="img" aria-label="${heading === null ? "Compass dial without a reading" : "Compass heading"}"><g transform="translate(74 60)"><circle r="47" fill="none" stroke="var(--line)"/><g transform="rotate(${rotation})">${Array.from({length:32},(_,i)=>`<path d="M0 -47v${i%4?4:8}" transform="rotate(${i*11.25})" stroke="var(--line)"/>`).join("")}<path d="M0 -38l-9 36 9 -7 9 7Z" fill="${heading === null ? "var(--faint)" : "var(--phosphor)"}"/><text y="-50" text-anchor="middle" fill="var(--bright)" font-size="11">N</text></g></g></svg>`;
}
export {escapeHTML, head, readout, action, row, bar, frameURL, character, mapPlot, scope, compass};
