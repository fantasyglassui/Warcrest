"""Battle reports: kills and deaths close together in one zone make one battle."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def kill(c, t, victim, killers, zone="Hillsbrad Foothills", vg="Horde Raiders"):
    c.ns.MergeKill(c.lua.eval('{ t = %d, kind = "kill_world", victim = "%s", zone = "%s", vg = "%s", killers = { %s } }'
                              % (t, victim, zone, vg, ",".join('"%s"' % k for k in killers))))


def death(c, t, who, killer, zone="Hillsbrad Foothills"):
    c.ns.MergeDeath(c.lua.eval('{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "%s", killer = "%s", kg = "Horde Raiders" }'
                               % (t, who, zone, killer)))


def test_a_fight_becomes_one_battle_with_a_report():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.login()
    guild.run(15)
    t = int(guild.clock)
    kill(bob, t, "Grak", ["Bob", "Alice"])
    kill(bob, t + 30, "Zug", ["Bob"])
    death(bob, t + 60, "Alice", "Morg")
    kill(bob, t + 90, "Morg", ["Alice", "Bob"])
    kill(bob, t + 120, "Thok", ["Cara"], zone="Arathi Highlands")   # elsewhere: not this battle
    bob.said()
    battles = list(bob.ns.Battles().values())
    assert len(battles) == 1
    b = battles[0]
    assert (b.zone, b.ourKills, b.theirKills) == ("Hillsbrad Foothills", 3, 1)
    assert b.top.kills == 2
    assert (b.helper.name, b.helper.assists) == ("Bob", 2)     # the battle's best helper
    report = bob.ns.BattleReportLines(b)
    assert "Most assists: Bob (2)." in report[3]
    timeline = [x[7:] for x in bob.ns.BattleTimeline(b).values()]
    assert timeline == ["Alice killed Grak (with Bob)", "Bob killed Zug", "Morg killed Alice", "Alice killed Morg (with Bob)"]
    assert bob.ns.BattleResult(b) == "won"
    assert "Horde Raiders (3)" in bob.ns.BattleGuilds(b)
    assert not bob.ns.BattleOver(b)
    # Over after a few quiet minutes: Bob was in it, so he gets a report.
    guild.run(7 * 60, step=1)
    out = "\n".join(bob.said())
    assert "Battle in Hillsbrad Foothills: we got 3, they got 1. We won." in out
    assert "Us: 2 guild members. Them: 3" in out
    guild.run(60, step=1)
    assert bob.said("Battle in") == []           # once
    assert bob.ns.BattleOneLine(b) == "Battle in Hillsbrad Foothills: 3 to 1, we won. Top: Alice (2)."
    w = bob.ns.BattlesThisWeek()
    assert (w.total, w.won, w.lost) == (1, 1, 0)
    bob.ns.OpenPanel("wanted", "battles")
    panel = bob.lua.eval("WarcrestPanel")
    assert "this week: " in panel.subheading.GetText(panel.subheading)
    assert not bob.errors()


def test_a_single_gank_is_not_a_battle_and_gaps_split_battles():
    guild = Guild(M)
    bob = guild["Bob"]
    t = int(guild.clock)
    kill(bob, t, "Grak", ["Bob"])
    death(bob, t + 20, "Bob", "Grak")
    assert len(list(bob.ns.Battles().values())) == 0
    for i in range(4):
        kill(bob, t + 1000 + i * 30, "Foe%d" % i, ["Bob", "Alice"])
    for i in range(4):
        kill(bob, t + 2000 + i * 30, "Foe%d" % (i + 10), ["Bob", "Cara"])
    assert len(list(bob.ns.Battles().values())) == 2


def test_battles_in_the_weekly_recap_and_as_text():
    guild = Guild(M)
    bob = guild["Bob"]
    t = int(guild.clock)
    for i in range(4):
        kill(bob, t + i * 30, "Foe%d" % i, ["Bob", "Alice"])
    b = list(bob.ns.Battles().values())[0]
    text = bob.ns.BattleDiscordText(b)
    assert text.startswith("**") and "We won." in text and "|c" not in text
    lines = list(bob.ns.RecapLines(bob.ns.WeeklyRecap(0)).values())
    assert any(line.startswith("Battles: 1, won 1.") for line in lines)
