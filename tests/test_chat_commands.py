"""/warcrest stats and /warcrest last."""
from harness import Guild


def ready():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    for c in guild.clients.values():
        c.login()
    guild.run(15)
    return guild


def test_stats_sums_up_your_numbers():
    guild = ready()
    alice = guild["Alice"]
    t = int(guild.clock)
    alice.ns.MergeKill(alice.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc", zone = "STV", killers = { "Alice" } }' % (t - 60)))
    alice.said()
    alice.run('SlashCmdList.WARCREST("stats")')
    out = "\n".join(alice.said())
    assert "Your numbers:" in out
    assert "PvP kills: 1 this month, 1 in all. Deaths: 0. K/D 1. Best streak:" in out
    assert "Guild rep:" in out and "Achievements:" in out
    assert not alice.errors()


def test_last_alerts_are_kept_and_shown_again():
    guild = ready()
    alice = guild["Alice"]
    alice.said()
    alice.run('SlashCmdList.WARCREST("last")')
    assert any("No alerts yet." in x for x in alice.said())
    for i in range(60):
        alice.ns.Notify("Alert number %d" % i, None, None, True, "kill")
    assert len(alice.ns.AlertLog()) == 50
    alice.said()
    alice.run('SlashCmdList.WARCREST("last 3")')
    out = alice.said()
    assert any("The last 3 alerts:" in x for x in out)
    assert [x.strip()[7:] for x in out if "Alert number" in x] == ["Alert number 57", "Alert number 58", "Alert number 59"]


def test_mute_alerts_about_one_guildmate_for_today():
    guild = ready()
    alice = guild["Alice"]
    alice.ns.Notify("Bob killed Grak", None, None, False, "kill", None, "Bob")
    assert alice.ns.MutedToday("Bob") is False
    alice.ns.MuteToday("Bob-Realm")
    assert alice.ns.MutedToday("Bob")
    alice.said()
    alice.lua.eval('function(ns) local show = ns.ShowBanner; ns.bannersShown = 0; '
                   'ns.ShowBanner = function(...) ns.bannersShown = ns.bannersShown + 1; return show(...) end end')(alice.ns)
    alice.ns.Notify("Bob killed Zug", None, None, False, "kill", None, "Bob")
    assert alice.said("Bob killed Zug")                        # still in chat
    assert alice.ns.bannersShown == 0                          # but no banner
    alice.ns.Notify("Cara killed Zug", None, None, False, "kill", None, "Cara")
    assert alice.ns.bannersShown == 1
    # The next day it's over; /wc unmute ends it at once.
    alice.ns.db.mutedWho.day = "2000-01-01"
    assert not alice.ns.MutedToday("Bob")
    alice.ns.MuteToday("Bob")
    alice.run('SlashCmdList.WARCREST("unmute")')
    assert not alice.ns.MutedToday("Bob")
    assert not alice.errors()


def test_recent_alerts_window():
    guild = ready()
    alice = guild["Alice"]
    alice.ns.Notify("First alert", None, None, True, "kill")
    alice.ns.Notify("Second alert", None, None, True, "death")
    recent = alice.ns.RecentAlerts()
    assert [recent[i].text for i in range(1, 3)] == ["Second alert", "First alert"]
    alice.ns.ShowAlertLog()
    assert alice.lua.eval("WarcrestAlertLog:IsShown()")
    alice.ns.OpenPanel("settings", "alerts")
    assert not alice.errors()


def test_did_you_mean():
    from harness import Guild as G
    guild = G([("Alice", 1)])
    a = guild["Alice"]
    assert a.ns.ClosestCommand("wishlsit") == "wishlist"
    assert a.ns.ClosestCommand("kils") == "kills"
    assert a.ns.ClosestCommand("xyzzyq") is None
    a.run('SlashCmdList.WARCREST("acheivements")')
    assert any("Did you mean /wc achievements?" in x for x in a.said())
