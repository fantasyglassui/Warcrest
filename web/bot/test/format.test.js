import { test } from "node:test";
import assert from "node:assert/strict";
import { parseDay, channelFor, reserveLines, attendance, recapText, recapDue, lootLines, helpText } from "../format.js";

const now = new Date(Date.UTC(2026, 11, 9, 20)); // Wednesday, Dec 9 2026

test("dates typed in commands", () => {
  assert.equal(parseDay("today", now), "2026-12-09");
  assert.equal(parseDay("tomorrow", now), "2026-12-10");
  assert.equal(parseDay("friday", now), "2026-12-11");
  assert.equal(parseDay("wed", now), "2026-12-16"); // the next one, not today
  assert.equal(parseDay("dec 12", now), "2026-12-12");
  assert.equal(parseDay("December 12th", now), "2026-12-12");
  assert.equal(parseDay("12 dec", now), "2026-12-12");
  assert.equal(parseDay("12/24", now), "2026-12-24");
  assert.equal(parseDay("1/3", now), "2027-01-03"); // passed this year: next year
  assert.equal(parseDay("2026-12-31", now), "2026-12-31");
  assert.equal(parseDay("feb 30", now), null);
  assert.equal(parseDay("soon", now), null);
  assert.equal(parseDay("", now), null);
});

test("each kind of post has a channel, falling back to the raid channel", () => {
  const g = { discord_channel_id: "1", discord_officer_channel_id: "2", discord_announce_channel_id: null };
  assert.equal(channelFor(g, "raids"), "1");
  assert.equal(channelFor(g, "officers"), "2");
  assert.equal(channelFor(g, "announcements"), "1");
});

test("reserves, contested first", () => {
  const lines = reserveLines([
    { item: "Choker", character: "Sue" }, { item: "Ring", character: "Dan" }, { item: "Choker", character: "Bob" },
  ]);
  assert.deepEqual(lines, ["**Choker**: Bob, Sue (roll)", "**Ring**: Dan"]);
});

test("attendance counts raids signed up for", () => {
  const raids = [{ id: "a" }, { id: "b" }, { id: "c" }];
  const su = [
    { raid_id: "a", character: "Bob", status: "signed" }, { raid_id: "b", character: "bob", status: "signed" },
    { raid_id: "c", character: "Bob", status: "absent" }, { raid_id: "x", character: "Bob", status: "signed" },
  ];
  assert.deepEqual(attendance(raids, su, "Bob"), { signed: 2, of: 3 });
});

test("the weekly recap", () => {
  const text = recapText("The Imperium", {
    raids: [{ title: "Molten Core" }, { title: "Molten Core" }, { title: "Onyxia" }],
    loot: [{ item: "Thunderfury", character: "Bob" }],
    hunters: [["Lyra", 12], ["Brakk", 9]],
    next: [{ title: "BWL", starts_at: "2026-12-10T01:00:00Z" }],
    newMembers: ["Sue"],
  }, "https://www.warcrest-addon.com", "the-imperium");
  assert.match(text, /\*\*3\*\* raids: Molten Core, Onyxia/);
  assert.match(text, /Thunderfury \(Bob\)/);
  assert.match(text, /Lyra \(12\), Brakk \(9\)/);
  assert.match(text, /Welcome Sue/);
  assert.match(text, /BWL <t:\d+:F>/);
  assert.equal(recapText("X", { raids: [], loot: [], hunters: [], next: [], newMembers: [] }), null);
});

test("the recap goes out on Monday afternoons, once", () => {
  const mon = new Date(Date.UTC(2026, 11, 14, 16));
  assert.equal(recapDue(null, mon), true);
  assert.equal(recapDue("2026-12-14T15:01:00Z", mon), false);
  assert.equal(recapDue("2026-12-07T15:01:00Z", mon), true);
  assert.equal(recapDue(null, new Date(Date.UTC(2026, 11, 14, 10))), false);
  assert.equal(recapDue(null, now), false);
});

test("loot lines and help", () => {
  assert.deepEqual(lootLines([{ item: "Thunderfury", character: "Bob", boss: "Garr", awarded_at: "2026-12-09T03:00:00Z" }]), ["**Thunderfury** · Bob · Garr · Dec 9"]);
  assert.match(helpText(""), /\/warcrest channel/);
});
