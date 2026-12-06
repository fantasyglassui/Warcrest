"""Names in PvP: first names only, or first name and surname."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3)]


def test_first_names_or_full_names():
    guild = Guild(M)
    bob = guild["Bob"]
    kill = bob.lua.eval('{ t = 1, kind = "kill_world", victim = "Grak", zone = "Duskwood", killers = { "Bob", "Alice" } }')
    bob.ns.LearnSurname("Grak", "Bonecrusher")
    assert " killed Grak in Duskwood" in bob.ns.DescribeKill(kill)
    bob.ns.db.pvpFullNames = True
    full = bob.ns.DescribeKill(kill)
    assert "Grak Bonecrusher in Duskwood" in full
    # Guildmates' surnames come from the roster ("Name-Surname").
    surname = bob.ns.Surname("Alice")
    assert surname and ("Alice " + surname) in full
    death = bob.lua.eval('{ who = "Bob", kind = "pvp", killer = "Grak", zone = "Duskwood" }')
    assert "killed by Grak Bonecrusher" in bob.ns.DescribeDeath(death)
    assert bob.ns.PvPName("Zug") == "Zug"              # no surname known: first name
    # The switch on the PvP tab.
    bob.ns.OpenPanel("kills")
    bob.ns.RefreshPanel()
    assert not bob.errors()


def test_surnames_are_learned_from_players_you_see():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.run('units.target = { name = "Morg", realm = "Skullsplitter", player = true, hostile = true }')
    bob.fire("PLAYER_TARGET_CHANGED")
    assert bob.ns.Surname("Morg") == "Skullsplitter"
