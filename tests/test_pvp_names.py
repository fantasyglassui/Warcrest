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
    # The PvP tab still draws (the switch is in Settings now).
    bob.ns.OpenPanel("kills")
    bob.ns.RefreshPanel()
    assert not bob.errors()


def test_surnames_are_learned_from_players_you_see():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.run('units.target = { name = "Morg", realm = "Skullsplitter", player = true, hostile = true }')
    bob.fire("PLAYER_TARGET_CHANGED")
    assert bob.ns.Surname("Morg") == "Skullsplitter"


def test_surnames_are_shared_with_the_guild():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    bob.run('units.target = { name = "Morg", realm = "Skullsplitter", player = true, hostile = true }')
    bob.fire("PLAYER_TARGET_CHANGED")
    guild.run(15)
    assert alice.ns.Surname("Morg") == "Skullsplitter"
    # Guildmates' own surnames aren't sent: the roster has them.
    sent = [m[3] for m in guild.sent if m[3].startswith("SN^")]
    assert sent and all("Alice" not in m and "Bob" not in m for m in sent)


def test_kill_messages_carry_the_surname():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    bob.ns.LearnSurname("Grak", "Bonecrusher")
    # An older version's message (no surname) and a 5.6.1 one.
    bob.ns.Send("K", "kill_world", "Grak", "Duskwood", 1765000000, "1.0", "60", "1", "", "Bonecrusher")
    guild.run(10)
    assert alice.ns.Surname("Grak") == "Bonecrusher"
