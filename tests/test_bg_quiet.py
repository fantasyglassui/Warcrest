"""In battlegrounds and arenas: nothing from the Wanted list, and no raid-channel
messages (the battleground's raid isn't yours: "You are not in a raid group")."""
from harness import Guild
from test_wanted import death


def in_bg(c):
    c.run('inInstance, instanceType = true, "pvp"')


def test_a_world_sighting_doesnt_interrupt_your_battleground():
    # The screenshot: "Wanted: Ghost ... spotted in Darkspear Islands by Sathryus", seen in a battleground.
    guild = Guild([("Sathryus", 1), ("Bob", 3)])
    bob = guild["Bob"]
    in_bg(bob)
    guild["Sathryus"].ns.Send("S", "Ghost", "Darkspear Islands", 2, "", "", "", int(guild.clock))
    guild.run(2)
    assert bob.said("Ghost") == []
    assert [s.name for s in bob.ns.db.spotted.values()] == ["Ghost"]   # still kept for the Wanted list
    bob.run('inInstance, instanceType = false, "none"')
    guild["Sathryus"].ns.Send("S", "Ghost", "Darkspear Islands", 2, "", "", "", int(guild.clock) + 120)
    guild.jump(120)
    guild.run(2)
    assert len(bob.said("Ghost")) == 1                                   # back in the world: shown


def test_nobody_reports_wanted_players_from_inside_a_battleground():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    for i, who in enumerate(["Bob", "Alice", "Bob"]):
        death(bob, who, 3000 - i * 100)
    assert len(list(bob.ns.WantedList().values())) == 1
    in_bg(bob)
    bob.run('NEARBY = { { name = "Ganker", player = true } }')
    bob.lua.eval('function(ns) ns.NearbyUnits = function() return { "target" } end; '
                 'ns.UnitInfo = function() return "Ganker", true end end')(bob.ns)
    guild.run(5)
    assert not [m for m in guild.sent if m[0] == "Bob" and m[3].startswith("S^")]
    bob.run('inInstance, instanceType = false, "none"')
    guild.run(3)
    assert [m for m in guild.sent if m[0] == "Bob" and m[3].startswith("S^")]   # out in the world: reported


def test_sightings_from_inside_a_battleground_are_ignored():
    # (An older version could report one.)
    guild = Guild([("Alice", 1), ("Bob", 3)])
    guild["Alice"].ns.Send("S", "Ghost", "Warsong Gulch", 2, "", "", "", int(guild.clock))
    guild.run(2)
    assert guild["Bob"].said("Ghost") == []
    assert len(list(guild["Bob"].ns.db.spotted.values())) == 0


def test_no_raid_channel_messages_in_a_battleground_raid():
    guild = Guild([("Alice", 1), ("Bob", 3)], raid=["Alice", "Bob"])
    a = guild["Alice"]
    a.run("instanceGroup = true")          # the battleground's raid, not yours
    in_bg(a)
    start = len(guild.sent)
    a.fire("GROUP_ROSTER_UPDATE")
    a.fire("PLAYER_EQUIPMENT_CHANGED")
    a.ns.SendRaid("RZQ")
    guild.run(10)
    assert not [m for m in guild.sent[start:] if m[0] == "Alice" and m[2] == "RAID"]
    assert a.errors() == []
    # Your own raid: they go.
    a.run("instanceGroup = false")
    a.ns.SendRaid("RZQ")
    guild.run(3)
    assert [m for m in guild.sent[start:] if m[0] == "Alice" and m[2] == "RAID"]


def test_join_and_leave_lines_are_hidden_in_a_battleground():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    a = guild["Alice"]
    show = lambda text: a.lua.globals().ShowChat("CHAT_MSG_SYSTEM", text)
    joined = "|Hplayer:Grimtusk|h[Grimtusk]|h has joined the battle."
    left = "Grimtusk has left the battle."
    assert show(joined) == joined                 # out in the world: left alone
    in_bg(a)
    assert show(joined) is None and show(left) is None
    assert show("You are now Away.") == "You are now Away."
    a.ns.db.hideBGJoins = False                   # the setting off: shown
    assert show(joined) == joined
    assert a.errors() == []
