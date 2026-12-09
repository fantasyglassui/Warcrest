import { test } from "node:test";
import assert from "node:assert/strict";
import { characterSlug, displayName, guildSlug, slugFromHref, classFromId, classToken } from "../lib/blizzard.ts";

test("character slugs are first-surname in lower case", () => {
  assert.equal(characterSlug("Erlyn Farthing"), "erlyn-farthing");
  assert.equal(characterSlug(" Erlyn-Farthing "), "erlyn-farthing");
  assert.equal(characterSlug("Éla  Brightwater"), "éla-brightwater");
  assert.equal(displayName("erlyn-farthing"), "Erlyn Farthing");
});

test("guild slugs drop apostrophes and hyphenate spaces", () => {
  assert.equal(guildSlug("Knights of the Dawn"), "knights-of-the-dawn");
  assert.equal(guildSlug("Rogue's Gallery"), "rogues-gallery");
});

test("slugs come from API links, and classes from ids or names", () => {
  assert.equal(slugFromHref("https://us.api.blizzard.com/profile/wow/character/erlyn-farthing?namespace=profile-forever-us"), "erlyn-farthing");
  assert.equal(slugFromHref(undefined), "");
  assert.equal(classFromId(8), "MAGE");
  assert.equal(classToken("Death Knight"), "DEATHKNIGHT");
});
