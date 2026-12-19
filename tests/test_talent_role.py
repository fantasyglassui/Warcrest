"""Spec and role from your talents."""
from harness import Guild

M = [("Alice", 1, "WARRIOR"), ("Bob", 3, "PRIEST")]

TREE = """talentTree.nodes = {
  [11] = { x = 1, y = 1, group = 1, max = 5, spell = 12282, name = "Improved Heroic Strike", rank = %d },
  [21] = { x = 5, y = 1, group = 2, max = 5, spell = 12317, name = "Cruelty", rank = %d },
  [31] = { x = 9, y = 1, group = 3, max = 5, spell = 12298, name = "Shield Specialization", rank = %d },
}"""


def talents(client, a, b, c):
    client.run(TREE % (a, b, c))
    client.fire("TRAIT_CONFIG_UPDATED", 7)


def test_role_and_spec_follow_your_talents():
    guild = Guild(M)
    alice = guild["Alice"]
    talents(alice, 0, 1, 5)
    guild.run(5)
    assert alice.ns.MyRaidRole() == "tank"          # no profile yet: still known
    alice.ns.SaveMyProfile(alice.lua.table_from({"spec": "", "role": ""}))
    talents(alice, 0, 1, 4)
    guild.run(5)
    p = alice.ns.MemberProfile("Alice")
    assert p.spec == "Protection" and p.role == "tank"
    # A respec moves it along.
    talents(alice, 0, 5, 1)
    guild.run(5)
    p = alice.ns.MemberProfile("Alice")
    assert p.spec == "Fury" and p.role == "dps"
    # Typed in by hand: left alone.
    alice.ns.SaveMyProfile(alice.lua.table_from({"spec": "Fury/Prot", "role": "tank"}))
    talents(alice, 5, 0, 1)
    guild.run(5)
    p = alice.ns.MemberProfile("Alice")
    assert p.spec == "Fury/Prot" and p.role == "tank"
    assert alice.errors() == []


def test_tree_names_map_to_roles():
    guild = Guild(M)
    ns = guild["Alice"].ns
    t = guild["Alice"].lua.table_from
    assert tuple(ns.TalentSpec("PRIEST", t(["Discipline", "Holy", "Shadow"]), t([5, 30, 0]))) == ("Holy", "healer")
    assert tuple(ns.TalentSpec("DRUID", t(["Balance", "Feral Combat", "Restoration"]), t([0, 31, 5]), "tank")) == ("Feral Combat", "tank")
    assert ns.TalentSpec("MAGE", t(["Arcane", "Fire", "Frost"]), t([0, 0, 0])) is None
