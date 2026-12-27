import { test } from "node:test";
import assert from "node:assert/strict";
import { decodeExport } from "../lib/exportCode.ts";
import { chapter, wrappedGuild, wrappedPlayer, seasonOfKey, seasonBoards, between } from "../lib/legacy.ts";

const code = (o: unknown) => "WCX1:" + Buffer.from(JSON.stringify(o)).toString("base64");
const ex = decodeExport(code({
  v: 1, guild: "The Imperium", roster: [], kills: [], deaths: [], battles: [], raids: [], events: [], achievements: [],
  annals: [
    { key: "2026-03", guild: { kills: 60, deaths: 12, nights: 4, bosses: 18, firsts: ["Lucifron", "Ragnaros"], rivals: [{ guild: "Bloodfang", k: 9, d: 3 }], joined: 2, rep: 12000, bwon: 2, blost: 1, junk: "x" },
      p: { Bob: { k: 40, n: 4, r: 6000, zz: 3 }, Cara: { k: 20, n: 3, a: 4 } } },
    { key: "2027-02", guild: { kills: 3 }, p: { Cara: { k: 3 } } },
    { key: "nope", guild: {} },
  ],
  wars: [{ guild: "Bloodfang", from: 1, to: 2, days: 7, us: 5, them: 2, result: "won", top: [{ name: "Bob", n: 3 }] }],
  renown: { points: 2200, level: 2, into: 200, need: 2500, epithet: "" },
  season: { n: 1, label: "Jan-Mar 2027", from: 1, to: 2 },
}));

test("reads the 6.5 fields, dropping anything unknown", () => {
  assert.equal(ex.annals!.length, 2);
  assert.deepEqual(ex.annals![0].p.Bob, { k: 40, n: 4, r: 6000 });
  assert.equal((ex.annals![0].guild as any).junk, undefined);
  assert.equal(ex.wars![0].result, "won");
  assert.equal(ex.renown!.level, 2);
});

test("writes the same chapter as the add-on", () => {
  const c = chapter(ex.annals!, "2026-03")!;
  assert.equal(c.title, "The Month Ragnaros Fell");
  const text = c.paragraphs.join(" ");
  assert.match(text, /For the first time, Lucifron and Ragnaros fell\./);
  assert.match(text, /Bob led the hunt with 40 killing blows\. They won 2 battles and lost 1\./);
  assert.match(text, /<Bloodfang> was beaten, 9 kills to 3\./);
  assert.equal(c.heroes[0].name, "Bob");
});

test("wrapped, and seasons numbered from 2027", () => {
  assert.equal(wrappedGuild(ex.annals!, 2026, "The Imperium", 2)[1].big, "60");
  assert.equal(wrappedPlayer(ex.annals!, 2026, "bob")[1].big, "40");
  assert.equal(wrappedPlayer(ex.annals!, 2026, "Nobody").length, 0);
  assert.equal(seasonOfKey("2027-02").name, "Season 1");
  assert.equal(seasonOfKey("2027-05").n, 2);
  assert.equal(seasonOfKey("2026-12").name, "Preseason");
  assert.equal(seasonBoards(ex.annals!, "2027-01", "2027-03")[0].rows[0].name, "Cara");
  assert.equal(between(ex.annals!, "2026-01", "2026-12").guild.active, 2);
});
