"""While you were away: a window after two days or more, a chat line otherwise."""
from harness import Guild


def window(c):
    return c.lua.eval("WarcrestAway")


def test_away_window_after_two_days():
    guild = Guild([("Gm", 0), ("Alice", 1)])
    gm, alice = guild["Gm"], guild["Alice"]
    now = alice.lua.eval("GetServerTime()")
    gm.ns.CreateRaid("Molten Core", now + 86400, "")
    guild.run(3)
    assert alice.ns.ShowAwayWindow(now - 3 * 86400, now)
    w = window(alice)
    assert w.IsShown(w)
    assert "3 days ago" in w.since.GetText(w.since)
    assert "Molten Core" in w.raids.GetText(w.raids)       # not answered yet
    assert w.open.IsShown(w.open)
    assert alice.errors() == []


def test_nothing_to_tell_shows_nothing():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    now = alice.lua.eval("GetServerTime()")
    assert not alice.ns.ShowAwayWindow(now - 3 * 86400, now)


def test_weekly_recap_still_works():
    guild = Guild([("Alice", 1)])
    r = guild["Alice"].ns.WeeklyRecap(-1)
    assert r.week is not None and r.empty
