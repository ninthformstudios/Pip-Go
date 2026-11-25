import {action, escapeHTML, head, row} from "./display.js";

// A directory entered by the owner of this browser preview.
export function watchAppDirectory({panel, get, set, uid, redraw}) {
  const key = "watchApps.v1";
  const order = new Intl.Collator(undefined, {numeric: true, sensitivity: "base"});
  let editing = null;
  let selection = null;

  function load() {
    try {
      const apps = JSON.parse(get(key));
      if (Array.isArray(apps)) {
        return apps.filter(app => app && typeof app.id === "string" && typeof app.name === "string" && app.name.trim())
          .sort((a, b) => order.compare(a.name, b.name));
      }
    } catch { /* Missing or unreadable directory. */ }
    return [];
  }

  function screen() {
    const apps = load();
    const current = apps.find(app => app.id === editing);
    if (editing === "new" || current) {
      const field = current
        ? '<label>App name<input name="names" required value="' + escapeHTML(current.name) + '"></label>'
        : '<label>App names<textarea name="names" rows="4" required aria-describedby="app-hint"></textarea></label><small id="app-hint">One app per line.</small>';
      return head(current ? "Edit app" : "Add apps") + '<form class="form" id="app-form">' + field +
        '<button class="action solid" type="submit">Save</button>' +
        action("Cancel", "apps-close") + (current ? action("Remove from list", "apps-remove") : "") + '</form>';
    }
    const activeID = apps.some(app => app.id === selection) ? selection : apps[0]?.id;
    const items = apps.map(app => '<li>' + row(app.name, "apps-edit:" + app.id, app.id === activeID) + '</li>').join("");
    const list = apps.length
      ? '<ul class="app-directory" aria-label="Saved watch apps">' + items + '</ul>'
      : '<p>No apps added yet.</p>';
    return head("Watch apps", String(apps.length)) + list + action("+ Add apps", "apps-add") +
      '<small class="bottom">Saved on this browser. For installed apps on your watch, press the Digital Crown from the watch face.</small>';
  }

  function handle(cmd, id) {
    if (cmd === "apps-add") editing = "new";
    if (cmd === "apps-edit") editing = selection = id;
    if (cmd === "apps-close") editing = null;
    if (cmd === "apps-remove") {
      set(key, JSON.stringify(load().filter(app => app.id !== editing)));
      editing = selection = null;
    }
    redraw();
    panel.querySelector("[name=names]")?.focus();
  }

  function bind() {
    const form = panel.querySelector("#app-form");
    if (!form) return;
    const field = form.elements.names;
    field.oninput = () => field.setCustomValidity("");
    form.onsubmit = event => {
      event.preventDefault();
      const apps = load();
      const names = field.value.split(/\r?\n/).map(line => line.trim()).filter(Boolean);
      if (!names.length) { field.setCustomValidity("Enter an app name."); field.reportValidity(); return; }
      if (editing === "new") {
        for (const name of names) {
          if (apps.some(app => order.compare(app.name, name) === 0)) continue;
          selection = uid();
          apps.push({id: selection, name});
        }
      } else {
        if (apps.some(app => app.id !== editing && order.compare(app.name, names[0]) === 0)) {
          field.setCustomValidity("This app is already in the list."); field.reportValidity(); return;
        }
        const entry = apps.find(app => app.id === editing);
        if (entry) entry.name = names[0];
      }
      set(key, JSON.stringify(apps));
      editing = null;
      redraw();
    };
  }
  return {screen, handle, bind, close() { editing = null; }};
}
