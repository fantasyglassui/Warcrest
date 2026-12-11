import { test } from "node:test";
import assert from "node:assert/strict";
import { parseRaidButton, raidButtonId, signupFromButton, contentHash } from "../siteRaids.js";

test("raid buttons round-trip and reject junk", () => {
  assert.deepEqual(parseRaidButton(raidButtonId("abc", "healer")), { raidId: "abc", action: "healer" });
  assert.equal(parseRaidButton("sr|abc|dance"), null);
  assert.equal(parseRaidButton("su|abc|tank"), null);
});

test("role buttons sign up; bench keeps the last role", () => {
  assert.deepEqual(signupFromButton("tank"), { status: "signed", role: "tank" });
  assert.deepEqual(signupFromButton("bench", { role: "healer" }), { status: "bench", role: "healer" });
  assert.deepEqual(signupFromButton("absent", null, "melee"), { status: "absent", role: "melee" });
});

test("the post changes only when the raid or its sign-ups do", () => {
  const raid = { title: "MC", split: "", starts_at: "2026-12-10T01:00:00Z", size: 40, notes: "", status: "open" };
  const a = contentHash(raid, [{ character: "Bob", role: "tank", status: "signed" }, { character: "Ann", role: "healer", status: "signed" }]);
  const b = contentHash(raid, [{ character: "Ann", role: "healer", status: "signed" }, { character: "Bob", role: "tank", status: "signed" }]);
  assert.equal(a, b);
  assert.notEqual(a, contentHash({ ...raid, status: "locked" }, []));
});

test("raid posts name the leader and count soft reserves", async () => {
  const { raidEmbed, contentHash } = await import("../siteRaids.js");
  const raid = { id: "r1", title: "Molten Core", split: "", starts_at: "2026-12-10T01:00:00Z", size: 40, notes: "", status: "open", leader: "Thorne", reserves: 3 };
  const d = raidEmbed(raid, [], "https://x", "g").toJSON().description;
  assert.match(d, /Led by \*\*Thorne\*\*/);
  assert.match(d, /3 soft reserves/);
  assert.notEqual(contentHash(raid, []), contentHash({ ...raid, reserves: 4 }, []));
});

test("going and can't-make-it from a direct message", async () => {
  const { signupFromButton, parseRaidButton } = await import("../siteRaids.js");
  assert.deepEqual(parseRaidButton("sr|abc|going"), { raidId: "abc", action: "going" });
  assert.deepEqual(signupFromButton("going", { role: "tank" }, "melee"), { status: "signed", role: "tank" });
  assert.deepEqual(signupFromButton("going", null, "healer"), { status: "signed", role: "healer" });
  assert.deepEqual(signupFromButton("cant", null, "healer"), { status: "absent", role: "healer" });
});

test("specs that fit a role, and the spec picker's id", async () => {
  const { specsFor, parseSpecMenu, specMenuId, shortSpec } = await import("../siteRaids.js");
  assert.deepEqual(specsFor("WARRIOR", "tank"), ["Protection"]);
  assert.deepEqual(specsFor("priest", "healer"), ["Discipline", "Holy"]);
  assert.deepEqual(specsFor("", "tank"), []);
  assert.deepEqual(parseSpecMenu(specMenuId("r1", "Bram Ironvale")), { raidId: "r1", character: "Bram Ironvale" });
  assert.equal(parseSpecMenu("sr|r1|tank"), null);
  assert.equal(shortSpec("Restoration"), "Resto");
});

test("the day-before ask: once, between a day and three hours out", async () => {
  const { askDue } = await import("../siteRaids.js");
  const start = Date.parse("2026-12-12T20:00:00Z");
  const raid = { status: "open", starts_at: new Date(start).toISOString() };
  assert.equal(askDue(raid, start - 25 * 3600_000), false);
  assert.equal(askDue(raid, start - 20 * 3600_000), true);
  assert.equal(askDue(raid, start - 2 * 3600_000), false);
  assert.equal(askDue({ ...raid, status: "locked" }, start - 20 * 3600_000), false);
});

test("each raid keeps its colour, and specs show in the post", async () => {
  const { raidHue, raidEmbed } = await import("../siteRaids.js");
  assert.equal(raidHue("Molten Core · Group A"), raidHue("molten core"));
  assert.notEqual(raidHue("Molten Core"), raidHue("Zul'Gurub"));
  const e = raidEmbed({ id: "r", title: "Molten Core", split: "", starts_at: "2026-12-12T20:00:00Z", size: 40, status: "open", notes: "" },
    [{ character: "Bram", role: "tank", status: "signed", spec: "Protection" }], "", "g").toJSON();
  assert.match(e.fields[0].value, /Bram \(Prot\)/);
});
