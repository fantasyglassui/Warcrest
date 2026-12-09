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
