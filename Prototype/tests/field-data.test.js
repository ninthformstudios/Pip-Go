import test from "node:test";
import assert from "node:assert/strict";
import {restoreFieldData,finishQuest,formatElapsed,projectStats} from "../src/field-data.js";

test("weekly quest advances past missed dates exactly once and survives reload",()=>{
  const db=restoreFieldData(null);
  db.quests.push({id:"q",project:"p",title:"Read",repeat:"weekly",due:"2026-11-01",done:false});
  const now=new Date(2026,10,23,12);
  let count=0;
  const uid=()=>String(++count);
  assert.equal(finishQuest(db,"q",now,uid),true);
  assert.equal(finishQuest(db,"q",now,uid),false);
  const restored=restoreFieldData(JSON.stringify(db));
  assert.equal(restored.quests[1].due,"2026-11-29");
  assert.deepEqual(projectStats(restored.quests,"p"),{total:2,done:1,percent:50});
  assert.equal(restored.events.length,1);
});
test("invalid storage opens an empty journal and elapsed time formats minute rollovers",()=>{
  assert.deepEqual(restoreFieldData("{").quests,[]);
  assert.equal(formatElapsed(61003),"1:01");
});
