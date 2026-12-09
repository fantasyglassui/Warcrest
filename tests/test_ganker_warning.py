"""Ganker warning: a Wanted player seen in your zone while you're under level 40."""
from harness import Guild


def test_low_level_in_the_same_zone_gets_the_warning():
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    guild["Bob"].run("playerLevel = 24")
    guild["Cara"].run("playerLevel = 24")
    guild["Alice"].ns.Send("S", "Xbalanque", "Stranglethorn Vale", 3, "", "", "", int(guild.clock))
    guild.run(2)
    bob = guild["Bob"].said("Xbalanque")
    assert bob == ["[The Imperium] Careful: Xbalanque, who has killed guild members 3 times, is in Stranglethorn Vale with you."]
    # Someone at max level in the zone gets the usual sighting.
    assert guild["Bob"].ns.IsGankerWarning(guild["Bob"].lua.eval('{ zone = "Stranglethorn Vale" }'))
    assert not guild["Bob"].ns.IsGankerWarning(guild["Bob"].lua.eval('{ zone = "Stranglethorn Vale" }'), 60)
    assert not guild["Bob"].ns.IsGankerWarning(guild["Bob"].lua.eval('{ zone = "Feralas" }'))


def test_warning_shows_even_in_quiet_hours_and_with_chat_only():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    bob.run("playerLevel = 30")
    db = bob.ns.db
    hour = int(bob.lua.eval('date("%H")'))
    db.quietHours, db.quietFrom, db.quietTo = True, hour, (hour + 1) % 24
    db.alertStyle = "off"
    guild["Alice"].ns.Send("S", "Xbalanque", "Stranglethorn Vale", 0, "", "", "", int(guild.clock))
    guild.run(2)
    assert bob.said("a Wanted player, is in Stranglethorn Vale with you")


def test_max_level_sees_the_usual_sighting():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    guild["Alice"].ns.Send("S", "Xbalanque", "Stranglethorn Vale", 2, "", "", "", int(guild.clock))
    guild.run(2)
    lines = guild["Bob"].said("Xbalanque")
    assert len(lines) == 1 and "spotted in Stranglethorn Vale" in lines[0]
