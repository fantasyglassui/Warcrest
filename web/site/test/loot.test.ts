import { test } from "node:test";
import assert from "node:assert/strict";
import { parseRclc, bisCode, readBisCode, srWeight } from "../lib/loot.ts";
import { ep } from "../lib/itemMath.ts";

test("reads RCLootCouncil CSV with quotes and realm names", () => {
  const csv = 'player,date,time,id,item,itemID,itemString,response,votes,class,instance,boss\n' +
    '"Bob-Forever",25/11/26,21:04:10,1,"[Onslaught Girdle]",19137,item:19137,Need,2,WARRIOR,Molten Core,Ragnaros\n' +
    'Ann,25/11/26,21:05:00,2,"Staff, of Dominance",18842,item:18842,Off spec,0,MAGE,Molten Core,Golemagg\n';
  const { awards, skipped } = parseRclc(csv);
  assert.equal(skipped, 0);
  assert.equal(awards.length, 2);
  assert.equal(awards[0].character, "Bob");
  assert.equal(awards[0].item, "Onslaught Girdle");
  assert.equal(awards[0].itemId, 19137);
  assert.equal(awards[1].item, "Staff, of Dominance");
  assert.equal(awards[0].at.toISOString(), "2026-11-25T21:04:10.000Z");
});

test("BiS codes round-trip and reject junk", () => {
  const code = bisCode("Fury Warrior", 3, { Head: { name: "Lionheart Helm", id: 12640 } });
  const back = readBisCode(code)!;
  assert.equal(back.spec, "Fury Warrior");
  assert.equal(back.items.Head.id, 12640);
  assert.equal(readBisCode("nope"), null);
});

test("SR weight counts the raids in a row on the same item", () => {
  const h = [{ raid: "c", items: ["Staff"] }, { raid: "b", items: ["Staff"] }, { raid: "a", items: ["Ring"] }];
  assert.equal(srWeight(h, "Staff"), 2);
  assert.equal(srWeight(h, "Ring"), 0);
});

test("EP adds weighted stats", () => {
  const item = { id: 1, name: "x", quality: "EPIC", slot: "Head", level: 66, stats: [{ type: "STRENGTH", name: "Strength", value: 20 }, { type: "STAMINA", name: "Stamina", value: 10 }], armor: 500, dps: 0 };
  assert.equal(ep(item, { STRENGTH: 2, STAMINA: 0.5, ARMOR: 0.01 }), 50);
});
