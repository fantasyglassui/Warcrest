import { test } from "node:test";
import assert from "node:assert/strict";
import { signupId, parseSignupId, raidSummary, upcoming } from "../lib.js";

test("button ids round-trip and refuse junk", () => {
  const id = signupId("Alice:1800000000:1", "accept", "tank");
  assert.ok(id.length <= 100);
  assert.deepEqual(parseSignupId(id), { raidId: "Alice:1800000000:1", status: "accept", role: "tank" });
  assert.equal(parseSignupId("su|x|hacked|tank"), null);
  assert.equal(parseSignupId("other"), null);
});

test("raid post counts game and Discord sign-ups, the game's winning", () => {
  const raid = { id: "r1", title: "MC", start: 1800000000, notes: "Fire resist", signups: [{ name: "Bob", status: "accept", role: "tank" }] };
  const web = [{ raid_id: "r1", character: "Cara", status: "accept", role: "healer" },
               { raid_id: "r1", character: "bob", status: "decline", role: "dps" },
               { raid_id: "r2", character: "Dan", status: "accept", role: "dps" }];
  const text = raidSummary(raid, web, "https://site", "imperium");
  assert.match(text, /\*\*2 coming\*\*: 1 tanks, 1 healers, 0 DPS/);
  assert.match(text, /Tanks: Bob/);
  assert.match(text, /https:\/\/site\/g\/imperium\/raids/);
});

test("upcoming keeps recent and future raids, soonest first", () => {
  const now = 1000000;
  const list = upcoming([{ start: now + 50 }, { start: now - 100000 }, { start: now + 10 }], now);
  assert.deepEqual(list.map((r) => r.start), [now + 10, now + 50]);
});
