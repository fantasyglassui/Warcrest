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
