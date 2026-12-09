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
