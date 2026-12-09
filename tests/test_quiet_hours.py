"""Quiet hours: no banners or sounds at set times, then a short summary."""
from harness import Guild


def test_hours_over_midnight_and_within_a_day():
    bob = Guild([("Alice", 1), ("Bob", 3)])["Bob"]
    db = bob.ns.db
    assert not bob.ns.InQuietHours(2)               # off unless turned on
    db.quietHours, db.quietFrom, db.quietTo = True, 23, 7
    assert bob.ns.InQuietHours(23) and bob.ns.InQuietHours(2) and not bob.ns.InQuietHours(7)
    assert not bob.ns.InQuietHours(12)
    db.quietFrom, db.quietTo = 13, 15
    assert bob.ns.InQuietHours(13) and bob.ns.InQuietHours(14) and not bob.ns.InQuietHours(15)
    db.quietFrom = db.quietTo = 9
    assert not bob.ns.InQuietHours(9)               # the same hour twice: nothing held


def test_alerts_are_held_then_summed_up():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    db = bob.ns.db
    hour = int(bob.lua.eval('date("%H")'))
    db.quietHours, db.quietFrom, db.quietTo = True, hour, (hour + 1) % 24
    bob.said()
    for i in range(9):
        bob.ns.Notify("Kill %d" % i, None, None, False, "kill")
    bob.ns.Notify("Bob died", None, None, False, "death")
    assert not bob.said("Kill 0") and len(list(bob.ns.ShownBanners().values())) == 0
    db.quietHours = False
    guild.run(61)
    out = "\n".join(bob.said())
    assert "While you were busy, 10 alerts came in: 9 Guild kill, 1 Guild member down" in out
    assert "Bob died" in out and "Kill 8" in out
    assert "Kill 0" not in out                       # only the latest few are listed
    assert "...and 4 more" in out


def test_alerts_are_held_while_away_from_the_keyboard():
    from harness import Guild as G
    guild = G([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    bob.run("afk = true")
    assert bob.ns.IsQuiet()
    bob.said()
    bob.ns.Notify("Something happened", None, None, None, "kill")
    assert not bob.said("Something happened")          # held
    bob.run("afk = false")
    bob.fire("PLAYER_FLAGS_CHANGED", "player")
    guild.run(2)
    assert bob.said("While you were busy, 1 alert came in")
    bob.run('SlashCmdList.WARCREST("afk")')              # turned off
    bob.run("afk = true")
    assert not bob.ns.IsQuiet()


def test_quiet_hours_on_weekdays_only():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    db = bob.ns.db
    db.quietHours, db.quietFrom, db.quietTo = True, 23, 7
    friday = bob.lua.eval("time({ year = 2026, month = 12, day = 11, hour = 23, min = 30 })")
    saturday_morning = bob.lua.eval("time({ year = 2026, month = 12, day = 12, hour = 3, min = 0 })")
    monday = bob.lua.eval("time({ year = 2026, month = 12, day = 14, hour = 23, min = 30 })")
    guild.clock = friday
    assert bob.ns.InQuietHours(23)
    bob.run('SlashCmdList.WARCREST("quiet weekdays")')
    assert db.quietWeekdays
    assert not bob.ns.InQuietHours(23)              # Friday night stays loud
    guild.clock = saturday_morning
    assert not bob.ns.InQuietHours(3)               # still Friday night's quiet hours
    guild.clock = monday
    assert bob.ns.InQuietHours(23)
