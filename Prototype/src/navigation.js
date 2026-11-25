export const TAB_IDS = Object.freeze(["stat", "inv", "data", "map", "radio"]);

export function wrapIndex(index, length) {
  if (!Number.isInteger(length) || length <= 0) return 0;
  return ((index % length) + length) % length;
}

export function moveTab(currentTab, delta) {
  const currentIndex = TAB_IDS.indexOf(currentTab);
  const safeIndex = currentIndex < 0 ? 0 : currentIndex;
  return TAB_IDS[wrapIndex(safeIndex + Math.sign(delta), TAB_IDS.length)];
}

export function moveSelection(currentIndex, delta, itemCount) {
  if (!itemCount) return 0;
  return wrapIndex(currentIndex + Math.sign(delta), itemCount);
}

export function tabFromKey(key, currentTab) {
  if (key === "Home") return TAB_IDS[0];
  if (key === "End") return TAB_IDS.at(-1);
  if (key === "ArrowLeft" || key === "PageUp") return moveTab(currentTab, -1);
  if (key === "ArrowRight" || key === "PageDown") return moveTab(currentTab, 1);
  return currentTab;
}
