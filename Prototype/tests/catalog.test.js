import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {calculatePair} from "../src/console-utilities.js";

const registry = JSON.parse(readFileSync(new URL("../../Apps/PipGoWatch/Resources/module-registry.json",import.meta.url),"utf8"));
const selectedApps = {
  STAT: "Activity|Workout|Heart Rate|Sleep|Mindfulness|Noise|Cycle Tracking|Medications|Vitals|Blood Oxygen|ECG",
  INV: "Calculator|Stopwatch|Timers|Alarms|World Clock|Shortcuts|Camera Remote|Home|Wallet|Settings|App Store|Tips",
  DATA: "Calendar|Reminders|Notes|Phone|Messages|Mail|Contacts|Walkie-Talkie|Voice Memos|Stocks|News",
  MAP: "Maps|Compass|Weather|Find Devices|Find Items|Find People|Tides|Depth|Siren",
  RADIO: "Music|Now Playing|Podcasts|Audiobooks|Music Recognition|Photos|Remote|Memoji|Translate"
};
test("registry covers all 52 selected apps once in their specified tabs",()=>{
  assert.equal(registry.length,52);
  assert.equal(new Set(registry.map(m=>m.id)).size,52);
  for(const [tab,names] of Object.entries(selectedApps)){
    assert.deepEqual(registry.filter(m=>m.tab===tab).map(m=>m.appleApp).sort(),names.split("|").sort());
  }
});
test("registry scope, permissions, hardware and operations are explicit",()=>{
  for(const m of registry) {
    assert.match(m.id,/^[a-z0-9-]+$/);
    assert.ok(m.name && m.category && m.explanation);
    assert.ok(["DIRECT","PARTIAL","HANDOFF","UNAVAILABLE"].includes(m.type));
    for(const field of ["permissions","hardware","operations"])assert.ok(Array.isArray(m[field]));
    if(m.type==="DIRECT")assert.ok(m.route && m.operations.length);
    if(m.type==="HANDOFF")assert.ok(m.handoff);
  }
});
test("SE 2 lacks four specified hardware capabilities",()=>{
  for(const name of ["ECG","Blood Oxygen","Depth","Siren"]) {
    const entry=registry.find(m=>m.appleApp===name);
    assert.equal(entry.type,"UNAVAILABLE");assert.equal(entry.route,null);
  }
});
test("arithmetic handles decimals, signed numbers, zero divisors and overflow",()=>{
  assert.equal(calculatePair(0.1,"+",0.2),0.3);
  assert.equal(calculatePair(2,"−",5),-3);
  assert.equal(calculatePair(-3,"×",4),-12);
  assert.equal(calculatePair(1,"÷",4),0.25);
  assert.equal(calculatePair(4,"÷",0),null);
  assert.equal(calculatePair(Number.MAX_VALUE,"×",2),null);
});
