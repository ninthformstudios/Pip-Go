import test from "node:test";
import assert from "node:assert/strict";

import { initialLifecycleState, transitionLifecycle } from "../src/lifecycle.js";

test("lifecycle launches active and frontmost", () => {
  const state = initialLifecycleState();
  assert.equal(state.phase, "active");
  assert.equal(state.isFrontmost, true);
  assert.equal(state.sequence, 0);
});

test("background and wake transitions are deterministic", () => {
  const background = transitionLifecycle(initialLifecycleState(), "background");
  const wake = transitionLifecycle(background, "wake");
  assert.deepEqual(background, {
    phase: "background",
    isFrontmost: false,
    sequence: 1,
    lastEvent: "background",
  });
  assert.deepEqual(wake, {
    phase: "active",
    isFrontmost: true,
    sequence: 2,
    lastEvent: "wake",
  });
});

test("unknown lifecycle events leave the state unchanged", () => {
  const state = initialLifecycleState();
  assert.equal(transitionLifecycle(state, "teleport"), state);
});
