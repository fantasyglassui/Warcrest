"""Talents: each guildmate's build is read from the game's trait system and
shared, the class's whole tree is kept for the website, and officers set the
guild's build for a class and role."""
from harness import Guild

M = [("Alice", 1, "WARRIOR"), ("Bob", 3, "WARRIOR"), ("Cara", 3, "MAGE")]


def lst(t):
    return [t[i] for i in range(1, len(t) + 1)] if t else []


TREE = """talentTree.nodes = {
  [11] = { x = 1, y = 1, group = 1, max = 5, spell = 12282, name = "Improved Heroic Strike", rank = %d, to = { 12 } },
  [12] = { x = 2, y = 2, group = 1, max = 1, spell = 12294, name = "Mortal Strike", rank = %d },
  [21] = { x = 5, y = 1, group = 2, max = 5, spell = 12317, name = "Cruelty", rank = %d },
  [31] = { x = 9, y = 1, group = 3, max = 5, spell = 12298, name = "Shield Specialization", rank = 0 },
}
talentTree.import = "%s" """


def talents(client, a, b, c, imp="CoPAAAAAAAAAAAAAAAAAAAAAAAAA"):
    client.run(TREE % (a, b, c, imp))
    client.fire("TRAIT_CONFIG_UPDATED", 7)


def test_reading_your_build_from_the_game():
    guild = Guild(M)
    alice = guild["Alice"]
    talents(alice, 5, 1, 3)
    b = alice.ns.ReadMyTalents()
    assert b["class"] == "WARRIOR"
    assert lst(b["trees"]) == ["Arms", "Fury", "Protection"]
    assert lst(b["split"]) == [6, 3, 0] and b["spec"] == 1
    assert b["ranks"][11] == 5 and b["ranks"][12] == 1 and b["ranks"][31] is None
    nodes = {n["id"]: n for n in lst(b["layout"]["nodes"])}
    assert nodes[12]["name"] == "Mortal Strike" and nodes[12]["tree"] == 1 and nodes[12]["max"] == 1
    assert lst(nodes[11]["to"]) == [12]
    assert b["import"] == "CoPAAAAAAAAAAAAAAAAAAAAAAAAA"


def test_builds_are_shared_and_kept():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    talents(bob, 5, 1, 3, "B" * 300)   # a long import string goes in parts
    guild.run(6)
    b = cara.ns.TalentsOf("Bob")
    assert b["class"] == "WARRIOR" and lst(b["split"]) == [6, 3, 0]
    assert cara.ns.TalentSpecName(b) == "Arms"
    assert cara.ns.TalentSplitText(b) == "Arms 6 / Fury 3 / Protection 0"
    assert b["ranks"][12] == 1 and b["import"] == "B" * 300
    # Your class's whole tree is kept for the website.
    layout = bob.ns.db.talentLayout
    assert layout["class"] == "WARRIOR" and layout["build"] == "1.60.1.71309"
    assert len(lst(layout["nodes"])) == 4
    # Only sent again when it changes.
    sent = len([m for m in guild.sent if m[3].startswith("TB^")])
    bob.fire("PLAYER_TALENT_UPDATE")
    guild.run(5)
    assert len([m for m in guild.sent if m[3].startswith("TB^")]) == sent


def test_guild_builds_and_how_far_you_are():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    talents(bob, 5, 1, 3)
    guild.run(6)
    assert cara.ns.SetGuildBuild("dps", "Bob", "Our arms build") is None  # not an officer
    assert alice.ns.SetGuildBuild("dps", "Bob", "Our arms build | MS at 31")
    guild.run(4)
    g = cara.ns.GuildBuild("WARRIOR", "dps")
    assert g["name"] == "Bob" and g["note"] == "Our arms build / MS at 31"
    assert lst(g["split"]) == [6, 3, 0] and g["ranks"][12] == 1
    # Alice has 2 points in Improved Heroic Strike and nothing else: 7 points short.
    talents(alice, 2, 0, 0)
    mine = alice.ns.ReadMyTalents()["ranks"]
    assert alice.ns.TalentDifference(mine, alice.ns.GuildBuild("WARRIOR", "dps")["ranks"]) == 7
    alice.ns.ClearGuildBuild("WARRIOR", "dps")
    guild.run(3)
    assert cara.ns.GuildBuild("WARRIOR", "dps") is None


def test_asking_at_login():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    talents(bob, 5, 1, 0)
    guild.set_online("Cara", False)
    guild.run(6)
    guild.set_online("Cara", True)
    cara.login()
    cara.ns.AskTalents()
    guild.run(15)
    assert lst(cara.ns.TalentsOf("Bob")["split"]) == [6, 0, 0]


def test_export_has_the_tree_and_the_builds():
    import base64, json
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    talents(alice, 5, 1, 3)
    talents(bob, 5, 1, 0)
    guild.run(6)
    alice.ns.SetGuildBuild("dps", "Bob", "")
    guild.run(4)
    data = json.loads(base64.b64decode(alice.ns.SiteExportCode()[5:]))
    t = data["talents"]
    assert t["layout"]["class"] == "WARRIOR" and len(t["layout"]["nodes"]) == 4
    assert {b["name"] for b in t["builds"]} == {"Alice", "Bob"}
    assert t["guild"][0]["role"] == "dps" and t["guild"][0]["ranks"] == {"11": 5, "12": 1}
