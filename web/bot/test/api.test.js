import { test } from "node:test";
import assert from "node:assert/strict";
import { PermissionFlagsBits } from "discord.js";
import { channelInfo } from "../api.js";

const channel = (allowed) => ({
  id: "1", name: "raids", rawPosition: 2, parent: { name: "Guild" },
  permissionsFor: () => ({ has: (flag) => allowed.includes(flag) }),
});

test("a channel the bot can post in", () => {
  const all = [PermissionFlagsBits.ViewChannel, PermissionFlagsBits.SendMessages, PermissionFlagsBits.EmbedLinks, PermissionFlagsBits.ReadMessageHistory];
  assert.deepEqual(channelInfo(channel(all), {}), { id: "1", name: "raids", category: "Guild", position: 2, missing: [], threads: false });
  const withThreads = [...all, PermissionFlagsBits.CreatePublicThreads, PermissionFlagsBits.SendMessagesInThreads];
  assert.equal(channelInfo(channel(withThreads), {}).threads, true);
});

test("what the bot is missing, in words", () => {
  const info = channelInfo(channel([PermissionFlagsBits.ViewChannel]), {});
  assert.deepEqual(info.missing, ["send messages", "embed links", "read message history"]);
});
