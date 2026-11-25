export const LIFECYCLE_PHASES = Object.freeze({
  ACTIVE: "active",
  INACTIVE: "inactive",
  BACKGROUND: "background",
});

export function initialLifecycleState() {
  return Object.freeze({ phase: LIFECYCLE_PHASES.ACTIVE, isFrontmost: true, sequence: 0, lastEvent: "launch" });
}

/** A small deterministic stand-in for watchOS scene-phase transitions. */
export function transitionLifecycle(state, event) {
  const current = state ?? initialLifecycleState();
  const transitions = {
    frontmost: [LIFECYCLE_PHASES.ACTIVE, true],
    wake: [LIFECYCLE_PHASES.ACTIVE, true],
    inactive: [LIFECYCLE_PHASES.INACTIVE, false],
    background: [LIFECYCLE_PHASES.BACKGROUND, false],
  };
  const next = transitions[event];
  if (!next) return current;
  return Object.freeze({
    phase: next[0],
    isFrontmost: next[1],
    sequence: current.sequence + 1,
    lastEvent: event,
  });
}
