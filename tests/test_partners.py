"""Guild > Levelling: guildmates online near your level, to level with."""
from harness import Guild


def names(rows):
    return [rows[i].name for i in range(1, len(rows) + 1)]


def test_partners_near_your_level_closest_first():
    guild = Guild([("Alice", 1, "MAGE", 30), ("Bob", 3, "PRIEST", 32), ("Cara", 3, "ROGUE", 29),
                   ("Dan", 3, "WARRIOR", 34), ("Eve", 3, "HUNTER", 60), ("Finn", 3, "DRUID", 31)])
    guild.set_online("Finn", False)
    alice = guild["Alice"]
    rows, at_max = alice.ns.LevellingPartners(30, "Elsewhere")
    assert not at_max
    # Within 3 levels, online, not max level, not you; the closest level first.
    assert names(rows) == ["Cara", "Bob"]
    assert rows[1].gap == -1 and rows[2].gap == 2


def test_same_zone_comes_first_and_max_level_sees_everyone_levelling():
    guild = Guild([("Alice", 1, "MAGE", 60), ("Bob", 3, "PRIEST", 12), ("Cara", 3, "ROGUE", 45)])
    rows, at_max = guild["Alice"].ns.LevellingPartners(60, "Zone")
    assert at_max and names(rows) == ["Cara", "Bob"]      # everyone levelling, the highest first
    assert rows[1].sameZone
    rows, _ = guild["Bob"].ns.LevellingPartners(12, "Zone")
    assert names(rows) == []


def test_levelling_page_draws():
    guild = Guild([("Alice", 1, "MAGE", 30), ("Bob", 3, "PRIEST", 31)])
    alice = guild["Alice"]
    alice.run("playerLevel = 30")
    alice.ns.OpenPanel("partners")
    assert alice.errors() == []
    assert alice.ns.InviteName("Bob")
    assert "Bob" in str(alice.lua.eval("invited[#invited]"))


def test_a_dungeon_that_suits_everyone_near_your_level():
    guild = Guild([("Alice", 1, "MAGE", 30), ("Bob", 3, "PRIEST", 32), ("Cara", 3, "ROGUE", 29)])
    alice = guild["Alice"]
    alice.run("playerLevel = 30")
    s = alice.ns.DungeonSuggestion()
    assert s is not None
    ok = {d.name for d in alice.ns.DungeonsFor(alice.lua.table_from([30, 32, 29])).values()}
    assert s.dungeon in ok
    assert "Gnomeregan" in ok and "Ragefire Chasm" not in ok and "Stratholme" not in ok
    assert alice.ns.PostDungeonSuggestion()
    alice.ns.OpenPanel("partners")
    assert alice.errors() == []


def test_no_suggestion_at_max_level_or_alone():
    guild = Guild([("Alice", 1, "MAGE", 60), ("Bob", 3, "PRIEST", 12)])
    alice = guild["Alice"]
    alice.run("playerLevel = 60")
    assert alice.ns.DungeonSuggestion() is None
    guild["Bob"].run("playerLevel = 12")
    assert guild["Bob"].ns.DungeonSuggestion() is None
