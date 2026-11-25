import test from "node:test";
import assert from "node:assert/strict";

import { TAB_IDS, moveSelection, moveTab, tabFromKey, wrapIndex } from "../src/navigation.js";

test("wrapIndex wraps in both directions", () => {
  assert.equal(wrapIndex(5, 5), 0);
  assert.equal(wrapIndex(-1, 5), 4);
  assert.equal(wrapIndex(3, 0), 0);
});

test("tab movement loops across all five sections", () => {
  assert.equal(moveTab("stat", -1), "radio");
  assert.equal(moveTab("radio", 1), "stat");
  assert.deepEqual(TAB_IDS, ["stat", "inv", "data", "map", "radio"]);
});

test("an unknown tab safely starts from STAT", () => {
  assert.equal(moveTab("missing", 1), "inv");
  assert.equal(moveTab("missing", -1), "radio");
});

test("selection movement wraps and handles an empty list", () => {
  assert.equal(moveSelection(0, -1, 4), 3);
  assert.equal(moveSelection(3, 1, 4), 0);
  assert.equal(moveSelection(8, 1, 0), 0);
});

test("keyboard mapping supports arrows, paging, and endpoints", () => {
  assert.equal(tabFromKey("ArrowRight", "inv"), "data");
  assert.equal(tabFromKey("PageUp", "stat"), "radio");
  assert.equal(tabFromKey("Home", "map"), "stat");
  assert.equal(tabFromKey("End", "stat"), "radio");
  assert.equal(tabFromKey("Escape", "data"), "data");
});
