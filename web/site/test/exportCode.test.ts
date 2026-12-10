import { test } from "node:test";
import assert from "node:assert/strict";
import { decodeExport, sameGuild, ExportError } from "../lib/exportCode.ts";

const code = (o: unknown) => "WCX1:" + Buffer.from(JSON.stringify(o)).toString("base64");

test("reads an export and cleans it", () => {
  const e = decodeExport(code({ v: 1, guild: "The Imperium", by: "Bob", t: 5,
    roster: [{ name: "Bob", class: "WARRIOR", dkp: 12, rep: Infinity }, { name: "" }],
    raids: [{ id: "Alice:1:1", title: "MC", signups: [{ name: "Bob", status: "hacked", role: "dps" }] }] }));
  assert.equal(e.guild, "The Imperium");
  assert.equal(e.roster.length, 1);
  assert.equal(e.roster[0].rep, 0);
  assert.equal(e.raids[0].signups[0].status, "tentative");
  assert.deepEqual(e.kills, []);
});

test("explains what's wrong", () => {
  assert.throws(() => decodeExport("hello"), ExportError);
  assert.throws(() => decodeExport("WCX1:%%%"), /incomplete/);
  assert.throws(() => decodeExport(code({ v: 2, guild: "x" })), /newer/);
  assert.throws(() => decodeExport(code({ v: 1 })), /no guild/);
});

test("guild names match without case or spaces", () => {
  assert.ok(sameGuild("The Imperium", "theimperium"));
  assert.ok(!sameGuild("The Imperium", "Night Watch"));
});

test("reads a real export made by the add-on", async () => {
  const { readFileSync } = await import("node:fs");
  const code = readFileSync(new URL("./fixtures/export.txt", import.meta.url), "utf8");
  const e = decodeExport(code);
  assert.equal(e.guild, "The Imperium");
  assert.equal(e.by, "Bob");
  assert.ok(e.roster.some((m) => m.name === "Cara"));
  assert.equal(e.kills[0].victim, "Grak");
  assert.equal(e.raids[0].title, 'Molten "Core" ünïcode');
  assert.equal(e.raids[0].notes, "Bring fire resist\nand pots");
  assert.deepEqual(e.raids[0].signups[0], { name: "Bob", status: "accept", role: "tank" });
});

test("reads attendance, soft reserves and lockouts (add-on 5.5.2), and older exports without them", () => {
  const e = decodeExport(code({ v: 1, guild: "G", nights30: 4,
    roster: [{ name: "Bob", nights30: 3, lastRaid: 100 }, { name: "Cara" }],
    raids: [{ id: "a:1", title: "MC", srPer: 1, reserves: [{ name: "Bob", item: "Choker", id: 18814 }, { name: "", item: "x" }] }],
    lockouts: [{ name: "Bob", raid: "ony", raidName: "Onyxia's Lair", id: 9, done: 1, total: 1, reset: 999 }] }));
  assert.equal(e.nights30, 4);
  assert.equal(e.roster[0].nights30, 3);
  assert.equal(e.roster[1].nights30, undefined);
  assert.deepEqual(e.raids[0].reserves, [{ name: "Bob", item: "Choker", id: 18814 }]);
  assert.equal(e.lockouts?.[0].raidName, "Onyxia's Lair");
  const old = decodeExport(code({ v: 1, guild: "G", raids: [{ id: "a:1" }] }));
  assert.equal(old.lockouts, undefined);
  assert.equal(old.raids[0].reserves, undefined);
});

test("reads loot won and the guild bank (add-on 5.6.0)", () => {
  const e = decodeExport(code({ v: 1, guild: "G", by: "Bob",
    loot: [{ t: 9, name: "Bob", item: "Leggings of Transcendence", id: 16922, dkp: 40, how: "dkp" }, { name: "x" }, { t: 1, name: "Cara", item: "Ring", how: "magic" }],
    bank: { money: 5000000, tabs: [{ i: 1, name: "Mats", t: 3, items: [{ id: 14047, n: 20, name: "Runecloth" }, { id: 0, n: 1 }] }],
      requests: [{ by: "Bob", item: 14047, name: "Runecloth", n: 5, t: 4 }, { by: "", item: 1 }] } }));
  assert.equal(e.loot?.length, 2);
  assert.equal(e.loot?.[0].dkp, 40);
  assert.equal(e.loot?.[1].how, "dkp");
  assert.equal(e.bank?.money, 5000000);
  assert.deepEqual(e.bank?.tabs[0].items, [{ id: 14047, n: 20, name: "Runecloth" }]);
  assert.equal(e.bank?.requests.length, 1);
  assert.equal(decodeExport(code({ v: 1, guild: "G" })).bank, undefined);
});
