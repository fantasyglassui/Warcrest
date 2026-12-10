import { test } from "node:test";
import assert from "node:assert/strict";
import { place, change, canAdd, valid, encodeRanks, decodeRanks, newerBuild, spent } from "../lib/talentRules.ts";
import type { TalentLayout } from "../lib/exportCode.ts";

// Arms: Improved Heroic Strike (row 1, 3 ranks) -> Deep Wounds (row 2, 3 ranks, needs IHS full);
// Mortal Strike on row 3 (5 points up). Fury: one talent.
const layout: TalentLayout = {
  class: "WARRIOR", build: "1.60.1.71309", t: 1,
  trees: [{ id: 1, name: "Arms" }, { id: 2, name: "Fury" }, { id: 3, name: "Protection" }],
  nodes: [
    { id: 11, x: 10, y: 10, tree: 1, max: 3, name: "Improved Heroic Strike", desc: "", to: [12] },
    { id: 12, x: 10, y: 20, tree: 1, max: 3, name: "Deep Wounds", desc: "", to: [] },
    { id: 14, x: 20, y: 10, tree: 1, max: 5, name: "Tactical Mastery", desc: "", to: [] },
    { id: 13, x: 20, y: 30, tree: 1, max: 1, name: "Mortal Strike", desc: "", to: [] },
    { id: 21, x: 10, y: 10, tree: 2, max: 5, name: "Cruelty", desc: "", to: [] },
  ],
};
const { trees, byId } = place(layout);

test("rows and columns come from where the game puts each talent", () => {
  assert.equal(trees[0].name, "Arms");
  assert.equal(byId.get(13)!.row, 2);
  assert.equal(byId.get(14)!.col, 1);
  assert.deepEqual(byId.get(12)!.from, [11]);
});

test("a row opens after 5 points in that tree, and arrows need the talent before at full rank", () => {
  let r: Record<number, number> = {};
  assert.ok(!canAdd(r, byId, 12));                       // row 2 needs 5 points first
  for (let i = 0; i < 3; i++) r = change(r, byId, 11, 1);
  for (let i = 0; i < 2; i++) r = change(r, byId, 14, 1);
  assert.equal(spent(r), 5);
  assert.ok(canAdd(r, byId, 12));
  r = change(r, byId, 12, 1);
  assert.equal(r[12], 1);
  // Taking a point out of IHS would break Deep Wounds: refused.
  assert.deepEqual(change(r, byId, 11, -1), r);
  // Points in another tree don't open Arms rows.
  assert.ok(!valid({ 21: 5, 12: 1 }, byId));
});

test("51 points at most, and links round-trip", () => {
  assert.ok(!valid({ 11: 3, 14: 5, 21: 5 }, byId, 12));
  assert.deepEqual(decodeRanks(encodeRanks({ 11: 3, 14: 2 })), { 11: 3, 14: 2 });
  assert.deepEqual(decodeRanks("x-11.2"), { 11: 2 });
});

test("newer game builds win", () => {
  assert.ok(newerBuild("1.60.1.71309", "1.60.1.70707"));
  assert.ok(!newerBuild("1.60.1.70707", "1.60.1.71309"));
  assert.ok(!newerBuild("1.60.1.71309", "1.60.1.71309"));
});
