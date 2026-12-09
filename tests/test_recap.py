"""The weekly recap after the Tuesday reset."""
from harness import Guild

DAY = 86400
LEGS = "|cffa335ee|Hitem:2::::::::60:::::::|h[Stormrage Legguards]|h|r"


def busy_week():
    # Starts Friday; the week turns over on Tuesday at 15:00 UTC.
    guild = Guild([("Gm", 0), ("Alice", 1), ("Bob", 3), ("Cara", 3)], raid=["Alice", "Bob", "Cara"])
    cara = guild["Cara"]
    for c in guild.clients.values():
        c.login()
    guild.run(200, step=1)
    assert cara.said("Last week") == []   # just installed: no recap yet

    t = int(guild.clock)
    for i, (victim, killers) in enumerate([("Ganker", ["Bob"]), ("Sneaky", ["Bob", "Alice"]), ("Rogue", ["Alice"])]):
        cara.ns.MergeKill(cara.lua.eval('{ t = %d, kind = "kill_world", victim = "%s", zone = "STV", killers = { %s } }'
                                        % (t + i * 600, victim, ",".join('"%s"' % k for k in killers))))
    for i, who in enumerate(["Cara", "Bob", "Cara"]):
        cara.ns.MergeDeath(cara.lua.eval('{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "STV", killer = "Ganker-Stormrage" }'
                                         % (t + 3000 + i * 600, who)))

    a = guild["Alice"].ns
    a.StartRaidSession("", "Molten Core", 10, 0, 15)
    guild.run(3)
    guild["Alice"].fire("ENCOUNTER_END", 672, "Ragnaros", 9, 40, 1)
    guild.run(3)
    a.StartAuction(LEGS, 5, 20)
    guild.run(2)
    guild["Bob"].ns.PlaceBid(12)
    guild.run(25)
    a.EndRaidSession()
    guild.run(3)
    return guild


def test_this_week_so_far():
    guild = busy_week()
    r = guild["Cara"].ns.WeeklyRecap(0)
    assert (r.kills, r.deaths, r.raidNights, r["items"]) == (3, 3, 1, 1)
    top = [(r.hunters[i].name, r.hunters[i].count) for i in range(1, len(r.hunters) + 1)]
    assert sorted(n for n, _ in top) == ["Alice", "Bob"] and top[0][1] == 2
    assert r.nemesis.name == "Ganker" and r.nemesis.count == 3
    assert list(r.bosses.values()) == ["Ragnaros"]
    assert r.biggest.winner == "Bob" and r.biggest.amount == 12


def test_recap_after_the_reset():
    guild = busy_week()
    cara = guild["Cara"]
    cara.said()
    guild.jump(5 * DAY)
    cara.login()
    guild.run(200, step=1)
    out = cara.said()
    start = [i for i, line in enumerate(out) if "Last week in the guild" in line]
    assert len(start) == 1
    body = "\n".join(out[start[0]:])
    assert "PvP: 3 enemy players killed." in body
    assert "Top Head Hunters: 1." in body
    assert "Guild members killed by enemy players: 3.  Most kills on us: Ganker (3)." in body
    assert "Raids: 1 raid night (Molten Core), 1 boss killed." in body
    assert "Loot: 1 item handed out.  Biggest buy: Bob, " in body and "for 12 DKP." in body

    # Once a week: logging in again doesn't repeat it.
    cara.login()
    guild.run(200, step=1)
    assert cara.said("Last week in the guild") == []
    # But it can be shown on demand.
    cara.run('SlashCmdList.WARCREST("recap")')
    assert cara.said("Last week in the guild")
    for c in guild.clients.values():
        assert c.errors() == []


def test_recap_can_be_turned_off_and_quiet_weeks_say_nothing():
    guild = busy_week()
    bob, gm = guild["Bob"], guild["Gm"]
    bob.ns.db.weeklyRecap = False
    guild.jump(5 * DAY)
    for c in (bob, gm):
        c.said()
        c.login()
    guild.run(200, step=1)
    assert bob.said("Last week") == []
    assert gm.said("Last week in the guild")   # raid and loot are shared, so Gm has a recap too

    # The week after had nothing in it: no recap.
    guild.jump(7 * DAY)
    gm.login()
    guild.run(200, step=1)
    assert gm.said("Last week") == []


def test_recap_page_rep_and_discord_text():
    guild = busy_week()
    cara = guild["Cara"]
    guild.jump(5 * DAY)
    cara.login()
    guild.run(200, step=1)
    r = cara.ns.WeeklyRecap(-1)
    assert r.rep >= 100                          # the raid night and the boss
    names = [r.repTop[i].name for i in range(1, len(r.repTop) + 1)]
    assert "Bob" in names and "Cara" in names
    text = cara.ns.RecapDiscordText(-1)
    assert text.startswith("**")
    assert "\n- PvP: 3 enemy players killed." in text
    assert "Guild rep:" in text and "|c" not in text
    page = cara.ns.ShowRecapPage(-1)
    assert page.stats[1].n.GetText(page.stats[1].n) == "3"
    assert page.IsShown(page)
    cara.ns.ShowRecapPage(-2)
    assert page.offset == -2
    cara.ns.ShowRecapPage(5)                     # never past this week
    assert page.offset == 0
    copy = cara.ns.ShowRecapCopy(text)
    assert copy.box.copyText == text
    # Home shows last week for three days after the reset.
    cara.ns.OpenPanel("home")
    cara.ns.RefreshPanel()
    assert cara.errors() == []


def test_kill_of_the_week():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    t = int(guild.clock)

    def kill(at, victim, killer, level):
        bob.ns.MergeKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "%s", zone = "STV", level = %d, killers = { "%s" } }'
                                      % (at, victim, level, killer)))

    def death(at, who, killer):
        bob.ns.MergeDeath(bob.lua.eval('{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "STV", killer = "%s" }'
                                       % (at, who, killer)))
    kill(t + 10, "Bigorc", "Bob", 60)
    r = bob.ns.WeeklyRecap(0)
    assert r.killOfWeek.by == "Bob" and r.killOfWeek.ended == 0
    # Grak kills three guildmates (one before we last got him doesn't count), then Alice ends it.
    death(t - 400, "Bob", "Grak-Realm")
    kill(t + 30, "Grak", "Bob", 50)
    for i in range(3):
        death(t + 100 + i * 200, "Bob", "Grak-Realm")
    kill(t + 800, "Grak", "Alice", 50)
    r = bob.ns.WeeklyRecap(0)
    assert r.killOfWeek.by == "Alice" and r.killOfWeek.ended == 3
    lines = bob.ns.RecapLines(r)
    text = "\n".join(lines[i] for i in range(1, len(lines) + 1))
    assert "Kill of the week: Alice killed Grak, ending a run of 3 guildmates killed." in text
    # Alice is the streak ender: Bob's kill of Grak ended a run of only one.
    enders = list(bob.ns.StreakEnders(t - 3600, t + 3600).values())
    assert [(e.name, e.count) for e in enders] == [("Alice", 1)]
    bob.ns.OpenPanel("kills")
    bob.ns.RefreshPanel()
    assert not bob.errors()


def test_kd_most_fought_guild_and_help_calls_in_the_recap():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    t = int(guild.clock)
    for i in range(3):
        bob.ns.MergeKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc%d", zone = "STV", vg = "Horde Raiders", killers = { "Bob" } }'
                                      % (t - 1000 + i * 100, i)))
    bob.ns.MergeDeath(bob.lua.eval('{ t = %d, who = "Bob", kind = "pvp", sub = "world", zone = "STV", killer = "Grak", kg = "Horde Raiders" }' % (t - 50)))
    guild["Alice"].ns.LedgerAdd("HL", guild["Alice"].lua.eval('{ ref = "x1", zone = "STV", names = "Bob" }'))
    guild.run(3)
    r = bob.ns.WeeklyRecap(0)
    lines = bob.ns.RecapLines(r)
    text = "\n".join(lines[i] for i in range(1, len(lines) + 1))
    assert "Guild K/D: 3.00." in text
    assert "Most fought: <Horde Raiders>, we killed 3, they killed 1." in text
    assert "Calls for help answered: 1, by 1 guildmate." in text


def test_lowbies_avenged_in_the_recap():
    guild = Guild([("Alice", 1, "WARRIOR", 60), ("Bob", 3, "MAGE", 30), ("Cara", 3, "ROGUE", 60)])
    alice = guild["Alice"]
    t = int(guild.clock)

    def kill(at, victim, killer):
        alice.ns.MergeKill(alice.lua.eval('{ t = %d, kind = "kill_world", victim = "%s", zone = "STV", level = 60, killers = { "%s" } }'
                                          % (at, victim, killer)))

    def death(at, who, killer):
        alice.ns.MergeDeath(alice.lua.eval('{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "STV", killer = "%s" }'
                                           % (at, who, killer)))
    death(t - 600, "Bob", "Grak-Realm")      # Bob (30) is ganked...
    kill(t - 300, "Grak", "Alice")            # ...and Alice (60) gets him
    death(t - 600, "Cara", "Zug-Realm")       # Cara is 60: not a lowbie
    kill(t - 200, "Zug", "Alice")
    death(t - 9000, "Bob", "Vex-Realm")       # too long before
    kill(t - 100, "Vex", "Cara")
    r = alice.ns.WeeklyRecap(0)
    assert r.lowbies == 1
    lines = alice.ns.RecapLines(r)
    text = "\n".join(lines[i] for i in range(1, len(lines) + 1))
    assert "Lowbies avenged: once" in text
    # Alice's own week, for her only.
    assert alice.ns.RecapMine(r).startswith("Your week: ") and "2 kills" in alice.ns.RecapMine(r)
    assert "Your week" not in alice.ns.RecapDiscordText(0)
    page = alice.ns.ShowRecapPage(0)
    assert "Your week" in page.lines[1].GetText(page.lines[1])


def test_while_you_were_away():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    t = int(guild.clock)
    since = t - 5 * 3600
    for i in range(3):
        bob.ns.MergeKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc%d", zone = "STV", killers = { "Alice" } }'
                                      % (t - 3600 + i * 60, i)))
    bob.ns.MergeDeath(bob.lua.eval('{ t = %d, who = "Alice", kind = "pvp", sub = "world", zone = "STV", killer = "Grak" }' % (t - 600)))
    line = bob.ns.AwaySummary(since, t)
    assert line.startswith("While you were away: 3 kills, 1 guildmate killed")
    assert bob.ns.AwaySummary(t - 600, t) is None          # a short break
    assert bob.ns.AwaySummary(None, t) is None
