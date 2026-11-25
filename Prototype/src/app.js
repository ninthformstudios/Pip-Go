import { resolveAnimationMode } from "./animation-rules.js";
import { initialLifecycleState, transitionLifecycle } from "./lifecycle.js";
import { TAB_IDS, moveSelection, moveTab, tabFromKey } from "./navigation.js";

const watch = document.querySelector("#watch");
const panel = document.querySelector("#panel");
const tabButtons = [...document.querySelectorAll("[data-tab]")];
const lifecycleButton = document.querySelector("#frontmost-toggle");
const lifecycleLabel = document.querySelector("#lifecycle-label");
const clock = document.querySelector("#clock");
const mediaReduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");

const mockInventory = [
  { icon: "⌁", name: "TRAIL BEACON", detail: "Signal repeater", value: "82%" },
  { icon: "◇", name: "FIELD LENS", detail: "Optical survey tool", value: "READY" },
  { icon: "✦", name: "SOLAR PATCH", detail: "Flexible charger", value: "+18W" },
  { icon: "▣", name: "MED POUCH", detail: "Compact first aid", value: "3/4" },
];

const mockChannels = [
  { name: "TRAIL WEATHER", detail: "Automated ridge forecast", frequency: "88.4" },
  { name: "RANGER RELAY", detail: "Low-power field net", frequency: "91.7" },
  { name: "NIGHT SIGNAL", detail: "Instrumental test loop", frequency: "104.2" },
];

const state = {
  activeTab: "stat",
  selectedByTab: Object.fromEntries(TAB_IDS.map((tab) => [tab, 0])),
  lifecycle: initialLifecycleState(),
  manualOverride: "auto",
  simulatedReduceMotion: false,
  lowPowerMode: false,
  batteryLevel: 78,
  thermalState: "nominal",
  isInteracting: false,
  equippedItem: 0,
  radioChannel: 1,
  waypoint: 0,
};

let interactionTimer;
let wheelAccumulator = 0;

function currentDecision() {
  return resolveAnimationMode({
    isFrontmost: state.lifecycle.isFrontmost,
    reduceMotion: mediaReduceMotion.matches || state.simulatedReduceMotion,
    lowPowerMode: state.lowPowerMode,
    batteryLevel: state.batteryLevel,
    thermalState: state.thermalState,
    manualOverride: state.manualOverride,
    isInteracting: state.isInteracting,
  });
}

function screenHeading(kicker, title, note = "MOCK") {
  return `
    <header class="screen-header">
      <div>
        <p class="eyebrow">${kicker}</p>
        <h1>${title}</h1>
      </div>
      <span class="mock-tag">${note}</span>
    </header>`;
}

function scoutSvg() {
  return `
    <svg class="scout-svg" viewBox="0 0 120 100" role="img" aria-label="Original PIP-GO signal scout robot">
      <path class="scout-signal" d="M48 13c7-7 17-7 24 0M53 18c4-4 10-4 14 0" />
      <path d="M60 20v9M57 20h6" />
      <path d="M41 33c8-7 30-7 38 0l5 30c1 8-7 15-15 15H51c-8 0-16-7-15-15z" />
      <path d="M45 45c9-8 21-8 30 0M47 61c8 5 18 5 26 0" />
      <circle class="scout-eye" cx="60" cy="48" r="4" />
      <path d="M37 46 25 56l-8-2M83 46l12 10 8-2M48 77l-7 14m31-14 7 14M34 92h13m26 0h13" />
      <path d="m91 28 6 3-6 3M29 28l-6 3 6 3" opacity=".55" />
    </svg>`;
}

function renderStat() {
  const metrics = [
    ["ENERGY", "86", 86],
    ["SIGNAL", "72", 72],
    ["FOCUS", "94", 94],
  ];
  return `
    <article class="screen stat-screen">
      ${screenHeading("FIELD CONDITION", "SYSTEM VITALS")}
      <div class="stat-grid">
        <div class="mascot-card">${scoutSvg()}</div>
        <div class="metric-stack">
          ${metrics.map(([label, value, percent], index) => `
            <button class="metric" type="button" data-selectable data-index="${index}" aria-label="${label} mock reading ${value} percent">
              <span class="metric-head"><span>${label}</span><span>${value}%</span></span>
              <span class="meter" aria-hidden="true"><span style="--value:${percent}%"></span></span>
            </button>`).join("")}
        </div>
      </div>
      <div class="readout-strip" aria-label="Mock status details">
        <div class="readout"><strong>3.8</strong><span>DIST KM</span></div>
        <div class="readout"><strong>18°</strong><span>BEARING</span></div>
        <div class="readout"><strong>312</strong><span>ELEV M</span></div>
      </div>
    </article>`;
}

function renderInventory() {
  return `
    <article class="screen">
      ${screenHeading("FIELD KIT", "INVENTORY", `${mockInventory.length} MOCK`)}
      <div class="list" role="list" aria-label="Simulated inventory">
        ${mockInventory.map((item, index) => `
          <button class="select-row" type="button" role="listitem" data-selectable data-index="${index}" data-action="equip" aria-pressed="${state.equippedItem === index}">
            <span class="item-icon" aria-hidden="true">${item.icon}</span>
            <span class="row-copy"><strong>${item.name}</strong><small>${item.detail}${state.equippedItem === index ? " · EQUIPPED" : ""}</small></span>
            <span class="row-value">${item.value}</span>
          </button>`).join("")}
      </div>
    </article>`;
}

function renderData() {
  const decision = currentDecision();
  const reduceMotion = mediaReduceMotion.matches || state.simulatedReduceMotion;
  const overrides = ["auto", "off", "calm", "full"];
  return `
    <article class="screen">
      ${screenHeading("TEST HARNESS", "RUNTIME DATA", "SIMULATED")}
      <div class="rule-card">
        <div class="rule-summary">
          <span class="mode-value">${decision.mode.toUpperCase()}</span>
          <span class="reason-value">P${decision.priority} / ${decision.reason}</span>
        </div>
        <p class="micro-label">ANIMATION OVERRIDE</p>
        <div class="control-row" role="group" aria-label="Animation override">
          ${overrides.map((override, index) => `
            <button class="control-chip" type="button" data-selectable data-index="${index}" data-action="override" data-value="${override}" aria-pressed="${state.manualOverride === override}">${override.toUpperCase()}</button>`).join("")}
        </div>
      </div>

      <div class="section-rule">LIFECYCLE + LIMITS</div>
      <div class="sim-grid">
        <button class="control-chip" type="button" data-selectable data-index="4" data-action="lifecycle" aria-pressed="${state.lifecycle.isFrontmost}">
          <span>PHASE</span><strong>${state.lifecycle.phase.toUpperCase()}</strong>
        </button>
        <button class="control-chip" type="button" data-selectable data-index="5" data-action="low-power" aria-pressed="${state.lowPowerMode}">
          <span>LOW POWER</span><strong>${state.lowPowerMode ? "ON" : "OFF"}</strong>
        </button>
        <button class="control-chip" type="button" data-selectable data-index="6" data-action="reduce-motion" aria-pressed="${reduceMotion}">
          <span>REDUCE</span><strong>${reduceMotion ? "ON" : "OFF"}</strong>
        </button>
        <button class="control-chip" type="button" data-selectable data-index="7" data-action="battery">
          <span>BATTERY</span><strong>${state.batteryLevel}%</strong>
        </button>
        <button class="control-chip" type="button" data-selectable data-index="8" data-action="thermal">
          <span>THERMAL</span><strong>${state.thermalState.toUpperCase()}</strong>
        </button>
        <button class="control-chip" type="button" data-selectable data-index="9" data-action="reset">
          <span>HARNESS</span><strong>RESET</strong>
        </button>
      </div>
    </article>`;
}

function renderMap() {
  const waypoints = ["RIDGE", "CAMP", "RELAY"];
  return `
    <article class="screen">
      ${screenHeading("LOCAL GRID 07", "TRAIL MAP", "MOCK MAP")}
      <div class="map-frame" role="img" aria-label="Simulated trail map with three waypoints">
        <svg class="map-svg" viewBox="0 0 300 170" aria-hidden="true">
          <path d="M-15 44c44-26 57 22 98 1s61-20 91 4 54 10 141-13M-9 130c34-14 48-47 80-29s65 48 101 17 59-36 140-8" opacity=".55" />
          <path d="M28 154c23-33 35-28 51-58s48-14 70-43 40 4 64-11 42-6 67-27" class="map-route" />
          <circle cx="79" cy="96" r="5" class="map-point" />
          <circle cx="149" cy="53" r="5" class="map-point" />
          <circle cx="213" cy="42" r="5" class="map-point" />
          <circle cx="${[79, 149, 213][state.waypoint]}" cy="${[96, 53, 42][state.waypoint]}" r="9" class="map-beacon" />
          <path d="M23 20h17M31.5 11v18" stroke="#ffc85b" />
          <text x="16" y="38" fill="#ffc85b" stroke="none" font-size="7">N</text>
        </svg>
        <span class="map-legend">ROUTE / 3.8 KM</span>
      </div>
      <div class="control-row" role="group" aria-label="Mock waypoint">
        ${waypoints.map((waypoint, index) => `
          <button class="control-chip" type="button" data-selectable data-index="${index}" data-action="waypoint" data-value="${index}" aria-pressed="${state.waypoint === index}">${waypoint}</button>`).join("")}
      </div>
    </article>`;
}

function renderRadio() {
  const active = mockChannels[state.radioChannel];
  return `
    <article class="screen">
      ${screenHeading("RECEIVER", "RADIO SCAN", "MOCK AUDIO")}
      <p class="micro-label">TUNED ${active.frequency} MHz / ${active.name}</p>
      <div class="tuner" style="--tuner:${[22, 53, 81][state.radioChannel]}%" aria-hidden="true"></div>
      <div class="list" role="list" aria-label="Simulated radio channels">
        ${mockChannels.map((channel, index) => `
          <button class="channel" type="button" role="listitem" data-selectable data-index="${index}" data-action="channel" aria-pressed="${state.radioChannel === index}">
            <span><strong>${channel.name}</strong><small>${channel.detail}</small></span>
            <span class="frequency">${channel.frequency}</span>
          </button>`).join("")}
      </div>
    </article>`;
}

const renderers = { stat: renderStat, inv: renderInventory, data: renderData, map: renderMap, radio: renderRadio };

function applySelection() {
  const items = [...panel.querySelectorAll("[data-selectable]")];
  const maximumIndex = Math.max(0, items.length - 1);
  const selectedIndex = Math.min(state.selectedByTab[state.activeTab] ?? 0, maximumIndex);
  state.selectedByTab[state.activeTab] = selectedIndex;
  items.forEach((item, index) => {
    const selected = index === selectedIndex;
    item.dataset.selected = String(selected);
    item.tabIndex = selected ? 0 : -1;
  });
}

function applyMotionPolicy() {
  const decision = currentDecision();
  watch.dataset.animationMode = decision.mode;
  watch.dataset.frontmost = String(state.lifecycle.isFrontmost);
  lifecycleButton.setAttribute("aria-pressed", String(state.lifecycle.isFrontmost));
  lifecycleLabel.textContent = state.lifecycle.isFrontmost ? "FRONT" : "BACK";
  lifecycleButton.setAttribute(
    "aria-label",
    `Simulated lifecycle is ${state.lifecycle.phase}. Toggle ${state.lifecycle.isFrontmost ? "background" : "frontmost"}.`,
  );
}

function render() {
  tabButtons.forEach((button) => {
    const selected = button.dataset.tab === state.activeTab;
    button.setAttribute("aria-selected", String(selected));
    button.tabIndex = selected ? 0 : -1;
  });
  panel.setAttribute("aria-label", `${state.activeTab.toUpperCase()} panel`);
  panel.innerHTML = renderers[state.activeTab]();
  applySelection();
  applyMotionPolicy();
}

function signalInteraction() {
  state.isInteracting = true;
  applyMotionPolicy();
  clearTimeout(interactionTimer);
  interactionTimer = window.setTimeout(() => {
    state.isInteracting = false;
    applyMotionPolicy();
    if (state.activeTab === "data") render();
  }, 650);
}

function setTab(tab, focusTab = false) {
  if (!TAB_IDS.includes(tab)) return;
  state.activeTab = tab;
  signalInteraction();
  render();
  if (focusTab) document.querySelector(`[data-tab="${tab}"]`)?.focus();
}

function moveCurrentSelection(delta, focusItem = true) {
  const items = [...panel.querySelectorAll("[data-selectable]")];
  if (!items.length) return;
  state.selectedByTab[state.activeTab] = moveSelection(
    state.selectedByTab[state.activeTab] ?? 0,
    delta,
    items.length,
  );
  signalInteraction();
  applySelection();
  if (focusItem) panel.querySelector('[data-selected="true"]')?.focus({ preventScroll: false });
}

function toggleLifecycle() {
  const event = state.lifecycle.isFrontmost ? "background" : "frontmost";
  state.lifecycle = transitionLifecycle(state.lifecycle, event);
  render();
}

function cycleThermal() {
  const values = ["nominal", "fair", "serious", "critical"];
  state.thermalState = values[(values.indexOf(state.thermalState) + 1) % values.length];
}

function resetHarness() {
  state.lifecycle = initialLifecycleState();
  state.manualOverride = "auto";
  state.simulatedReduceMotion = false;
  state.lowPowerMode = false;
  state.batteryLevel = 78;
  state.thermalState = "nominal";
}

function activateControl(control) {
  if (!control) return;
  const index = Number(control.dataset.index);
  if (Number.isInteger(index)) state.selectedByTab[state.activeTab] = index;

  switch (control.dataset.action) {
    case "equip":
      state.equippedItem = index;
      break;
    case "override":
      state.manualOverride = control.dataset.value;
      break;
    case "lifecycle":
      toggleLifecycle();
      return;
    case "low-power":
      state.lowPowerMode = !state.lowPowerMode;
      break;
    case "reduce-motion":
      state.simulatedReduceMotion = !state.simulatedReduceMotion;
      break;
    case "battery":
      state.batteryLevel = state.batteryLevel <= 10 ? 100 : Math.max(0, state.batteryLevel - 10);
      break;
    case "thermal":
      cycleThermal();
      break;
    case "reset":
      resetHarness();
      break;
    case "waypoint":
      state.waypoint = Number(control.dataset.value);
      break;
    case "channel":
      state.radioChannel = index;
      break;
    default:
      break;
  }
  signalInteraction();
  render();
}

tabButtons.forEach((button) => {
  button.addEventListener("click", () => setTab(button.dataset.tab, true));
});

panel.addEventListener("click", (event) => {
  const control = event.target.closest("[data-selectable]");
  if (control) activateControl(control);
});

lifecycleButton.addEventListener("click", toggleLifecycle);
document.querySelector("#crown-up").addEventListener("click", () => moveCurrentSelection(-1));
document.querySelector("#crown-down").addEventListener("click", () => moveCurrentSelection(1));

document.addEventListener("keydown", (event) => {
  if (["ArrowLeft", "ArrowRight", "PageUp", "PageDown", "Home", "End"].includes(event.key)) {
    event.preventDefault();
    setTab(tabFromKey(event.key, state.activeTab), true);
    return;
  }
  if (event.key === "ArrowUp" || event.key === "[") {
    event.preventDefault();
    moveCurrentSelection(-1);
    return;
  }
  if (event.key === "ArrowDown" || event.key === "]") {
    event.preventDefault();
    moveCurrentSelection(1);
    return;
  }
  if ((event.key === "Enter" || event.key === " ") && document.activeElement === panel) {
    event.preventDefault();
    activateControl(panel.querySelector('[data-selected="true"]'));
  }
  if (/^[1-5]$/.test(event.key)) setTab(TAB_IDS[Number(event.key) - 1], true);
});

watch.addEventListener("wheel", (event) => {
  event.preventDefault();
  wheelAccumulator += event.deltaY;
  if (Math.abs(wheelAccumulator) < 22) return;
  const direction = Math.sign(wheelAccumulator);
  wheelAccumulator = 0;
  if (event.shiftKey) setTab(moveTab(state.activeTab, direction), true);
  else moveCurrentSelection(direction);
}, { passive: false });

document.addEventListener("visibilitychange", () => {
  state.lifecycle = transitionLifecycle(state.lifecycle, document.hidden ? "background" : "frontmost");
  render();
});

mediaReduceMotion.addEventListener("change", render);

function updateClock() {
  const now = new Date();
  clock.dateTime = now.toISOString();
  clock.textContent = new Intl.DateTimeFormat([], { hour: "2-digit", minute: "2-digit", hour12: false }).format(now);
}

updateClock();
window.setInterval(updateClock, 30_000);
render();
