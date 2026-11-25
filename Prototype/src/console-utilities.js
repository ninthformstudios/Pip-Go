import {action, escapeHTML} from "./display.js";
import {formatElapsed} from "./field-data.js";

export function calculatePair(left, operator, right) {
  const ops = {"+": (a,b) => a+b, "−": (a,b) => a-b, "×": (a,b) => a*b, "÷": (a,b) => a/b};
  if (!Object.hasOwn(ops, operator)) return null;
  const value = ops[operator](left, right);
  return Number.isFinite(value) ? Number(value.toPrecision(12)) : null;
}

export function browserUtilities({get, set, panel, redraw}) {
  let number = "0", left = null, operator = "", fresh = true;
  const zones = Intl.supportedValuesOf?.("timeZone") || ["America/Los_Angeles","America/New_York","Europe/London","Asia/Tokyo"];
  const choices = ["UTC", ...zones];
  const zone = () => choices.includes(get("worldZone")) ? get("worldZone") : "UTC";
  const deadline = () => Number(get("timer.end")) || 0;
  const remaining = () => Math.max(0, Math.ceil((deadline() - Date.now())/1000));

  function press(key) {
    if (key === "C" || number === "Error") {
      number = "0"; left = null; operator = ""; fresh = true;
      if (key === "C") return;
    }
    if (/^[0-9.]$/.test(key)) {
      if (fresh) number = "0";
      fresh = false;
      if (number.length >= 14 || (key === "." && number.includes("."))) return;
      number = number === "0" && key !== "." ? key : number + key;
    } else if (key === "±") {
      number = String(-Number(number)); fresh = false;
    } else if (key === "←") {
      number = number.length > 1 ? number.slice(0,-1) : "0";
      if (number === "-") number = "0";
    } else {
      if (operator && !fresh) {
        const answer = calculatePair(left, operator, Number(number));
        number = answer === null ? "Error" : String(answer);
      }
      left = Number(number); operator = key === "=" ? "" : key; fresh = true;
    }
  }

  function screen(app) {
    if (app === "Calculator") {
      const keys = ["C","±","←","÷","7","8","9","×","4","5","6","−","1","2","3","+","0",".","="];
      return '<output class="calc-display" id="calc-result">'+escapeHTML(number)+'</output>'+
        '<div class="keypad">'+keys.map(key=>action(key,"calc:"+key,key==="=")).join("")+'</div>';
    }
    if (app === "Timers") {
      if (deadline()) return '<output id="countdown" class="calc-display" aria-label="Countdown"></output>'+action("Clear timer","timer-clear")+'<small>Browser countdown. Reopen this screen to check it.</small>';
      return '<form id="timer-form" class="form"><label>Duration in seconds<input name="seconds" type="number" required step="1" min="1" max="604800" value="60"></label><button class="action solid">Start countdown</button></form>';
    }
    if (app === "World Clock") return '<output class="calc-display" id="world-time"></output><span id="world-date"></span><label>Time zone<select id="world-zone">'+choices.map(z=>'<option '+(z===zone()?'selected':'')+'>'+escapeHTML(z)+'</option>').join("")+'</select></label>';
    return "";
  }

  function bind() {
    const timer = panel.querySelector("#timer-form"), picker = panel.querySelector("#world-zone");
    if (timer) timer.onsubmit = e => {
      e.preventDefault();
      const seconds = Number(timer.elements.seconds.value);
      if (Number.isInteger(seconds) && seconds > 0 && seconds <= 604800) {
        set("timer.end",Date.now()+seconds*1000); redraw();
      }
    };
    if (picker) picker.onchange = () => { set("worldZone",picker.value); tick(); };
  }

  function tick() {
    const counter = panel.querySelector("#countdown"), time = panel.querySelector("#world-time");
    if (counter) counter.textContent = remaining() ? formatElapsed(remaining()*1000) : "Time elapsed";
    if (time) {
      const date = new Date(), timeZone = zone();
      time.textContent = date.toLocaleTimeString([], {timeZone,hour:"2-digit",minute:"2-digit"});
      panel.querySelector("#world-date").textContent = date.toLocaleDateString([], {timeZone,weekday:"short",month:"short",day:"numeric"});
    }
  }
  function handle(cmd, key) {
    if (cmd === "timer-clear") { set("timer.end",0); redraw(); return true; }
    if (cmd !== "calc") return false;
    press(key);
    panel.querySelector("#calc-result").textContent = number;
    return true;
  }
  return {screen, bind, tick, handle};
}
