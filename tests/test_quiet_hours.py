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
