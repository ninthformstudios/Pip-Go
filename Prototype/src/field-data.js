// All calendar dates stored here are local YYYY-MM-DD values.
export function dayKey(date = new Date()) {
  return [date.getFullYear(), String(date.getMonth() + 1).padStart(2, "0"), String(date.getDate()).padStart(2, "0")].join("-");
}

export function nextDue(due, repeat, now) {
  const interval = repeat === "daily" ? 1 : 7;
  const date = new Date((due || dayKey(now)) + "T12:00:00");
  do { date.setDate(date.getDate() + interval); } while (dayKey(date) <= dayKey(now));
  return dayKey(date);
}

export function restoreFieldData(raw) {
  let source;
  try { source = JSON.parse(raw); } catch { /* A fresh store also has no JSON. */ }
  const result = {};
  for (const key of ["quests", "projects", "events", "pins"]) {
    result[key] = Array.isArray(source?.[key]) ? source[key].filter(entry => entry && typeof entry.id === "string") : [];
  }
  return result;
}

export function finishQuest(data, id, now, newId) {
  const item = data.quests.find(quest => quest.id === id);
  if (!item || item.done) return false;
  item.done = true;
  data.events.unshift({id:newId(), type:"complete", title:item.title, when:now.toISOString(), project:item.project});
  if (item.repeat && item.repeat !== "none") {
    data.quests.push({...item, id:newId(), done:false, due:nextDue(item.due, item.repeat, now)});
  }
  return true;
}

export function projectStats(quests, project) {
  const list = quests.filter(quest => quest.project === project);
  const done = list.filter(quest => quest.done).length;
  return {total:list.length, done, percent:list.length ? Math.round(100 * done / list.length) : 0};
}

export function formatElapsed(milliseconds) {
  const seconds = Math.max(0, Math.floor(milliseconds / 1000));
  return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0");
}
