import { escapeHTML as h, head, readout, action, row, bar } from "./display.js";
import { projectStats, finishQuest, dayKey } from "./field-data.js";
function journalSummary(db, now = new Date()) {
  const done = db.events.filter(e => e.type === "complete");
  const notes = db.events.filter(e => e.type === "note").length;
  const perks = [
    ["First Steps", done.length, 1, "Complete your first local quest."],
    ["Field Scribe", notes, 3, "Record three field notes in LOGS."],
    ["Finisher", done.length, 10, "Complete ten local quest occurrences."]
  ];
  const today = dayKey(now), start = new Date(now);
  start.setHours(0,0,0,0);
  start.setDate(start.getDate() - 6);
  const metrics = [
    ["Strength", done.length, "done", "Every local quest completion in your log."],
    ["Perception", db.quests.filter(q => !q.done && q.due === today).length, "due", "Open local quests due today."],
    ["Endurance", new Set(done.map(e=>dayKey(new Date(e.when)))).size, "days", "Distinct days you completed a quest."],
    ["Charisma", db.projects.length, "projects", "Workshops in your project list."],
    ["Intelligence", notes, "notes", "Field notes saved in your journal."],
    ["Agility", done.filter(e=>new Date(e.when)>=start && new Date(e.when)<=now).length, "done / 7d", "Completions today and the previous six days."],
    ["Luck", perks.filter(p=>p[1]>=p[2]).length, "perks", "Milestones earned from your own records."]
  ];
  return {done, notes, perks, metrics};
}
function journalView(ctx) {
  const {db, state, panel, get, set, commit, record, redraw, uid} = ctx;
  const selected = type => db[type].find(e => e.id === state[type]) || db[type][0];
  function list(type, prefix, suffix) {
    const current = selected(type);
    return `<div class="stack">${db[type].map(i=>row(i.title,`${prefix}:${i.id}`,i===current,suffix(i))).join("")}</div>`;
  }
  function questForm(item = {}) {
    const options = db.projects.map(p => `<option value="${h(p.id)}" ${item.project===p.id?"selected":""}>${h(p.title)}</option>`).join("");
    return head(item.id?"Edit quest":"New quest") + `<form class="form" id="quest-form"><label>Quest title<input required maxlength="120" name="title" value="${h(item.title)}" autofocus></label><label>Objective<textarea maxlength="500" name="objective">${h(item.objective)}</textarea></label><label>Workshop<select name="project"><option value="">Unassigned</option>${options}</select></label><label>Due date<input type="date" name="due" value="${h(item.due)}"></label><label>Repeat<select name="repeat">${["none","daily","weekly"].map(r=>`<option ${item.repeat===r?"selected":""}>${r}</option>`).join("")}</select></label><button class="action solid">Save quest</button>${action("Cancel","cancel")}</form>`;
  }
  function noteBox() {
    return `<form id="note-form" class="form"><label>Personal log<textarea name="note" id="note" maxlength="500" placeholder="Write a field note">${h(get("note") || "")}</textarea></label><button class="action">Record note</button></form>`;
  }
  function screen(sub) {
    if (sub==="Quests") {
      const item=selected("quests");
      if(state.editor==="quest-new")return questForm();
      if(state.editor==="quest-edit" && item)return questForm(item);
      return head("Quest log",`${db.quests.filter(q=>!q.done).length} ACTIVE`) + action("+ New quest","quest-new") + list("quests","quest",q=>q.done?"✓":"□") + (item ? `<article class="list-detail"><h2>${h(item.title)}</h2><p>${h(item.objective || "No objective description.")}</p><small>${h([db.projects.find(p=>p.id===item.project)?.title,item.due,item.repeat!=="none"?item.repeat:""].filter(Boolean).join(" · ")||"Unassigned")}</small></article><div class="actions">${item.done ? "" : action("Complete","complete")}${action("Edit","quest-edit")}${action("Delete","quest-delete")}</div>` : `<p class="caption">Add your first objective. Quests are saved on this browser.</p>`);
    }
    if (sub==="Workshops") {
      const item=selected("projects");
      if(state.editor==="project-new"||state.editor==="project-edit")return head("Workshop") + `<form id="project-form" class="form"><label>Workshop name<input name="title" required maxlength="120" value="${h(state.editor==="project-edit"?item?.title:"")}"></label><button class="action solid">Save workshop</button>${action("Cancel","cancel")}</form>`;
      const s=item&&projectStats(db.quests,item.id);
      return head("Workshops",String(db.projects.length)) + action("+ New workshop","project-new") + list("projects","project",p=>projectStats(db.quests,p.id).percent+"%") + (item ? `<article class="list-detail"><h2>${h(item.title)}</h2>${readout("Milestones",s.done+" / "+s.total)}${bar(s.done,s.total)}</article><div class="actions">${action("Rename","project-edit")}${action("Delete","project-delete")}</div>` : `<p class="caption">Create a project, then assign its milestones in QUESTS.</p>`);
    }
    if(sub==="Stats"){
      const {done,notes,metrics}=journalSummary(db);
      return head("Field statistics","LOCAL") + readout("Open quests",db.quests.filter(q=>!q.done).length) + readout("Completed",done.length) + readout("Last seven days",metrics[5][1]) + readout("Active days",metrics[2][1]) + readout("Workshops",db.projects.length) + readout("Field notes",notes);
    }
    return head("Field log",String(db.events.length)) + noteBox() + `<ul class="log">${db.events.slice(0,state.logLimit).map(e=>`<li><time datetime="${h(e.when)}">${h(new Date(e.when).toLocaleString())} · ${h(e.type.toUpperCase())}</time>${h(e.title)}</li>`).join("")}</ul>${db.events.length>state.logLimit?action("Earlier entries","more-logs"):""}`;
  }
  function handle(cmd,id) {
    if(cmd==="quest"||cmd==="project"){state[cmd==="quest"?"quests":"projects"]=id;redraw();return;}
    if(["quest-new","quest-edit","project-new","project-edit","cancel"].includes(cmd)){state.editor=cmd==="cancel"?"":cmd;redraw();return;}
    if(cmd==="more-logs"){state.logLimit+=25;redraw();return;}
    const quest=selected("quests"), project=selected("projects");
    if(cmd==="complete" && quest) {finishQuest(db,quest.id,new Date(),uid);commit();}
    if(cmd==="quest-delete" && quest && confirm("Delete this quest?")){db.quests=db.quests.filter(q=>q.id!==quest.id);record("quest","Removed · "+quest.title);}
    if(cmd==="project-delete" && project && confirm("Delete this workshop? Its quests will stay in the log.")){db.projects=db.projects.filter(p=>p.id!==project.id);db.quests.forEach(q=>{if(q.project===project.id)q.project="";});record("workshop","Removed · "+project.title);}
    redraw();
  }
  function bind() {
    const questFormEl=panel.querySelector("#quest-form"), projectForm=panel.querySelector("#project-form"), noteForm=panel.querySelector("#note-form");
    if(questFormEl)questFormEl.onsubmit=e=>{
      e.preventDefault();const data=Object.fromEntries(new FormData(questFormEl));data.title=data.title.trim();if(!data.title)return;
      let q=state.editor==="quest-edit"?selected("quests"):null;
      const label=q?"Edited · ":"Added · ";
      if(q)Object.assign(q,data);else{q={...data,id:uid(),done:false};db.quests.push(q);}
      state.quests=q.id;state.editor="";record("quest",label+q.title);redraw();
    };
    if(projectForm)projectForm.onsubmit=e=>{
      e.preventDefault();const title=projectForm.elements.title.value.trim();if(!title)return;
      let project=state.editor==="project-edit"?selected("projects"):null;
      if(project)project.title=title;else{project={id:uid(),title};db.projects.push(project);}
      state.projects=project.id;state.editor="";record("workshop",title);redraw();
    };
    if(noteForm) {
      noteForm.elements.note.oninput=e=>set("note",e.target.value);
      noteForm.onsubmit=e=>{e.preventDefault();const note=noteForm.elements.note.value.trim();if(!note)return;record("note",note);set("note","");redraw();};
    }
  }
  return {screen,handle,bind,noteBox};
}
export {journalView, journalSummary};
