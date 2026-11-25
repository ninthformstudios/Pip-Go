/**
 * Deterministic visual-motion policy for the PIP-GO prototype.
 * Earlier rules have higher priority. Safety and lifecycle constraints always
 * win over a manual request for more motion.
 */

export const ANIMATION_MODES = Object.freeze({
  PAUSED: "paused",
  MINIMAL: "minimal",
  AMBIENT: "ambient",
  ACTIVE: "active",
});

export const MANUAL_OVERRIDES = Object.freeze(["auto", "off", "calm", "full"]);

const MODE_TOKENS = Object.freeze({
  paused: Object.freeze({ durationScale: 0, shimmer: false, particles: 0, refreshHz: 0 }),
  minimal: Object.freeze({ durationScale: 0.01, shimmer: false, particles: 0, refreshHz: 1 }),
  ambient: Object.freeze({ durationScale: 1.4, shimmer: true, particles: 4, refreshHz: 8 }),
  active: Object.freeze({ durationScale: 1, shimmer: true, particles: 9, refreshHz: 15 }),
});

function decision(mode, reason, priority) {
  return Object.freeze({ mode, reason, priority, ...MODE_TOKENS[mode] });
}

function normalizedBattery(value) {
  const numeric = Number(value);
  return Number.isFinite(numeric) ? Math.min(100, Math.max(0, numeric)) : 100;
}

/**
 * @param {object} input
 * @param {boolean} [input.isFrontmost=true]
 * @param {boolean} [input.reduceMotion=false]
 * @param {boolean} [input.lowPowerMode=false]
 * @param {number} [input.batteryLevel=100]
 * @param {'nominal'|'fair'|'serious'|'critical'} [input.thermalState='nominal']
 * @param {'auto'|'off'|'calm'|'full'} [input.manualOverride='auto']
 * @param {boolean} [input.isInteracting=false]
 */
export function resolveAnimationMode(input = {}) {
  const {
    isFrontmost = true,
    reduceMotion = false,
    lowPowerMode = false,
    thermalState = "nominal",
    isInteracting = false,
  } = input;
  const batteryLevel = normalizedBattery(input.batteryLevel);
  const manualOverride = MANUAL_OVERRIDES.includes(input.manualOverride)
    ? input.manualOverride
    : "auto";

  // P0: no decorative work while the app is not frontmost.
  if (!isFrontmost) return decision(ANIMATION_MODES.PAUSED, "not-frontmost", 0);

  // P1: the OS/user accessibility preference is never overridden.
  if (reduceMotion) return decision(ANIMATION_MODES.MINIMAL, "reduce-motion", 1);

  // P2: thermal and battery emergency guards outrank manual controls.
  if (thermalState === "critical" || batteryLevel <= 10) {
    return decision(ANIMATION_MODES.MINIMAL, "resource-critical", 2);
  }

  // P3: explicit manual choices. "Full" can still be capped by P2 above.
  if (manualOverride === "off") return decision(ANIMATION_MODES.PAUSED, "manual-off", 3);
  if (manualOverride === "calm") return decision(ANIMATION_MODES.AMBIENT, "manual-calm", 3);
  if (manualOverride === "full") return decision(ANIMATION_MODES.ACTIVE, "manual-full", 3);

  // P4: automatic conservation guard.
  if (lowPowerMode || batteryLevel <= 25 || thermalState === "serious") {
    return decision(ANIMATION_MODES.AMBIENT, "resource-conservation", 4);
  }

  // P5: interaction temporarily raises the visual response rate.
  if (isInteracting) return decision(ANIMATION_MODES.ACTIVE, "interaction", 5);

  // P6: stable fallback for missing, invalid, or idle input.
  return decision(ANIMATION_MODES.AMBIENT, "idle-default", 6);
}
