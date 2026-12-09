import { test } from "node:test";
import assert from "node:assert/strict";
import { autoSplit, targetsFor, type SplitPlayer } from "../lib/autosplit.ts";

const mk = (n: number, role: SplitPlayer["role"], cls = "MAGE", extra: Partial<SplitPlayer> = {}) =>
  Array.from({ length: n }, (_, i) => ({ character: `${role}${i}`, role, class: cls, ...extra }));

test("fills two raids by role and benches the extra", () => {
  const raids = [{ id: "A", size: 10, targets: targetsFor(10) }, { id: "B", size: 10, targets: targetsFor(10) }];
  const players = [...mk(4, "tank", "WARRIOR"), ...mk(5, "healer", "PRIEST"), ...mk(6, "melee", "ROGUE"), ...mk(7, "ranged")];
  const r = autoSplit(raids, players, "template");
  for (const id of ["A", "B"]) {
    assert.equal(r.raids[id].filter((p) => p.role === "tank").length, 2);
    assert.equal(r.raids[id].filter((p) => p.role === "healer").length, 2);
  }
  assert.equal(r.bench.length, 22 - 20);
});

test("priority players get seats before others", () => {
  const raids = [{ id: "A", size: 5, targets: { tank: 0, healer: 0, melee: 0, ranged: 5 } }];
  const players = [...mk(5, "ranged"), { character: "Vip", role: "ranged" as const, class: "MAGE", priority: true }];
  const r = autoSplit(raids, players, "template");
  assert.ok(r.raids.A.some((p) => p.character === "Vip"));
});

test("whoever sat out most goes in first", () => {
  const raids = [{ id: "A", size: 2, targets: { tank: 0, healer: 0, melee: 0, ranged: 2 } }];
  const players = [{ character: "a", role: "ranged" as const, class: "MAGE" }, { character: "b", role: "ranged" as const, class: "MAGE" }, { character: "c", role: "ranged" as const, class: "MAGE", benched: 3 }];
  const r = autoSplit(raids, players, "template");
  assert.deepEqual(r.bench.map((p) => p.character), ["b"]);
});

test("loot wishes are spread across raids", () => {
  const t = { tank: 0, healer: 0, melee: 0, ranged: 2 };
  const raids = [{ id: "A", size: 2, targets: t }, { id: "B", size: 2, targets: t }];
  const players = [
    { character: "x", role: "ranged" as const, class: "MAGE", wants: ["Staff"] },
    { character: "y", role: "ranged" as const, class: "MAGE", wants: ["Staff"] },
  ];
  const r = autoSplit(raids, players, "template");
  assert.equal(r.raids.A.length, 1);
  assert.equal(r.raids.B.length, 1);
});

test("'anyone' fills empty seats with any role; 'template' doesn't", () => {
  const raids = [{ id: "A", size: 5, targets: { tank: 1, healer: 1, melee: 0, ranged: 0 } }];
  const players = mk(5, "ranged");
  assert.equal(autoSplit(raids, players, "template").raids.A.length, 0);
  assert.equal(autoSplit(raids, players, "anyone").raids.A.length, 5);
});
