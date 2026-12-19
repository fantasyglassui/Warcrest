"""Sharing a raid, kill or achievement in guild chat, and Warcrest's clickable links."""
from harness import Guild

MEMBERS = [("Alice", 1), ("Bob", 3)]


def test_shared_raid_reaches_guildmates_as_a_link_that_opens_it():
    guild = Guild(MEMBERS)
    alice, bob = guild["Alice"], guild["Bob"]
    rid = alice.ns.CreateRaid("Molten Core", int(guild.clock) + 86400, "").id
    guild.run(3)
    assert alice.ns.ShareRaid(rid)
    text = alice.lua.eval("openedChat[#openedChat]")
    assert "Molten Core" in text and "|" not in text
    # She sends it: the game shows it in guild chat.
    alice.fire("CHAT_MSG_GUILD", text, "Alice-Realm")
    guild.run(3)
    line = [l for l in bob.said() if "shared" in l][-1]
    assert "|Haddon:Warcrest:raid:" + rid.replace(":", "~") in line
    link = line.split("|H")[2].split("|h")[0]
    opened = []
    bob.ns.SelectRaid = lambda i: opened.append(i)
    bob.lua.eval('function(l) EventRegistry:TriggerEvent("SetItemRef", l) end')(link)
    assert opened == [rid]
    assert alice.errors() == [] and bob.errors() == []


def test_an_edited_line_is_not_announced():
    guild = Guild(MEMBERS)
    alice, bob = guild["Alice"], guild["Bob"]
    rid = alice.ns.CreateRaid("Onyxia", int(guild.clock) + 86400, "").id
    guild.run(3)
    alice.ns.ShareRaid(rid)
    alice.fire("CHAT_MSG_GUILD", "something else entirely", "Alice-Realm")
    guild.run(3)
    assert not [l for l in bob.said() if "shared" in l]


def test_links_become_plain_text_in_banners():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    link = alice.ns.Link("raid", "abc", "Molten Core")
    assert alice.ns.Unlink("Raid: " + link + " soon") == "Raid: Molten Core soon"
    assert alice.ns.ClickLink("addon:Other:raid:abc") is False


def test_share_a_kill():
    from test_more_achievements import add_kills
    guild = Guild(MEMBERS)
    add_kills(guild, [("Alice", "Grak", "Duskwood", int(guild.clock) - 60)])
    alice = guild["Alice"]
    alice.run("shared = nil; ChatFrameUtil.OpenChat = function(t) shared = t end; ChatFrameUtil.InsertLink = function() return false end")
    k = alice.ns.QueryKills("all")[1]
    assert alice.ns.ShareKill(k)
    text = alice.lua.eval("shared")
    assert "Grak" in text and "|" not in text
