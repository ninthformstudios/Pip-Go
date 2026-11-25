import test from "node:test";
import assert from "node:assert/strict";

import { ANIMATION_MODES, resolveAnimationMode } from "../src/animation-rules.js";

test("background lifecycle is the highest-priority pause", () => {
  const result = resolveAnimationMode({
    isFrontmost: false,
    reduceMotion: true,
    manualOverride: "full",
  });
  assert.equal(result.mode, ANIMATION_MODES.PAUSED);
  assert.equal(result.reason, "not-frontmost");
  assert.equal(result.priority, 0);
  assert.equal(result.refreshHz, 0);
});

test("reduced motion cannot be defeated by a full manual override", () => {
  const result = resolveAnimationMode({ reduceMotion: true, manualOverride: "full" });
  assert.equal(result.mode, ANIMATION_MODES.MINIMAL);
  assert.equal(result.reason, "reduce-motion");
});

test("critical resource limits outrank a manual full request", () => {
  const thermal = resolveAnimationMode({ thermalState: "critical", manualOverride: "full" });
  const battery = resolveAnimationMode({ batteryLevel: 10, manualOverride: "full" });
  assert.deepEqual([thermal.mode, battery.mode], [ANIMATION_MODES.MINIMAL, ANIMATION_MODES.MINIMAL]);
  assert.deepEqual([thermal.reason, battery.reason], ["resource-critical", "resource-critical"]);
});

test("manual override modes map deterministically", () => {
  assert.equal(resolveAnimationMode({ manualOverride: "off" }).mode, ANIMATION_MODES.PAUSED);
  assert.equal(resolveAnimationMode({ manualOverride: "calm" }).mode, ANIMATION_MODES.AMBIENT);
  assert.equal(resolveAnimationMode({ manualOverride: "full" }).mode, ANIMATION_MODES.ACTIVE);
});

test("automatic conservation is applied for low power, low battery, and serious thermal state", () => {
  for (const input of [
    { lowPowerMode: true },
    { batteryLevel: 25 },
    { thermalState: "serious" },
  ]) {
    const result = resolveAnimationMode(input);
    assert.equal(result.mode, ANIMATION_MODES.AMBIENT);
    assert.equal(result.reason, "resource-conservation");
  }
});

test("interaction selects active mode only after higher-priority rules pass", () => {
  const active = resolveAnimationMode({ isInteracting: true });
  const conserved = resolveAnimationMode({ isInteracting: true, lowPowerMode: true });
  assert.equal(active.mode, ANIMATION_MODES.ACTIVE);
  assert.equal(active.reason, "interaction");
  assert.equal(conserved.mode, ANIMATION_MODES.AMBIENT);
});

test("invalid and absent inputs use a stable ambient fallback", () => {
  const empty = resolveAnimationMode();
  const invalid = resolveAnimationMode({
    manualOverride: "hyperdrive",
    batteryLevel: "not-a-number",
    thermalState: "unknown",
  });
  assert.equal(empty.mode, ANIMATION_MODES.AMBIENT);
  assert.equal(empty.reason, "idle-default");
  assert.deepEqual(invalid, empty);
  assert.ok(Object.isFrozen(empty));
});

test("battery input is clamped before rule evaluation", () => {
  assert.equal(resolveAnimationMode({ batteryLevel: -50 }).reason, "resource-critical");
  assert.equal(resolveAnimationMode({ batteryLevel: 500 }).reason, "idle-default");
});
