"""Shared kill log: everyone ends up with the same kills, and only officers can remove them."""
import re

from harness import Guild, START

T = START - 86400


def add(client, t, victim, killers):
    client.ns.MergeKill(client.lua.eval('{ t = %d, kind = "kill_world", victim = "%s", zone = "STV", killers = { %s } }'
                                        % (t, victim, ",".join('"%s"' % k for k in killers))))


def log(client):
    L = client.ns.db.killLog
    return sorted((L[i].victim, tuple(sorted(L[i].killers.values()))) for i in range(1, len(L) + 1))


def board(client):
    top = client.ns.KillStats(client.ns.db.killLog, 10)
    return [(top[i].name, top[i].count) for i in range(1, len(top) + 1)]


def synced_guild():
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    a, b, c = guild["Alice"], guild["Bob"], guild["Cara"]
    for x in (a, b, c):
        add(x, T, "Ganker", ["Alice"])
    add(a, T + 600, "Sneaky", ["Alice", "Bob"])
    add(c, T + 600, "Sneaky", ["Alice"])
    add(a, T - 3 * 86400, "Rogue", ["Bob"])
    add(c, T - 5 * 86400, "OldGanker", ["Cara"])
    add(b, T - 2 * 86400 + 8, "Camper", ["Bob"])     # the same kill, reported
    add(a, T - 2 * 86400 + 2, "Camper", ["Alice"])   # a few seconds apart
    for _ in range(3):
        for x in (a, b, c):
            x.ns.SyncKills()
            guild.run(30, step=0.5)
    return guild


def test_logs_converge():
    guild = synced_guild()
    a, b, c = guild["Alice"], guild["Bob"], guild["Cara"]
    assert log(a) == log(b) == log(c)
    victims = [v for v, _ in log(a)]
    assert sorted(victims) == ["Camper", "Ganker", "OldGanker", "Rogue", "Sneaky"]
    assert dict(log(a))["Sneaky"] == ("Alice", "Bob")
    assert dict(log(a))["Camper"] == ("Alice", "Bob")
    # Every client picks the same killing blow, so the boards match too.
    assert board(a) == board(b) == board(c)


def test_officer_removal_spreads_member_cannot_remove():
    guild = synced_guild()
    a, b, c = guild["Alice"], guild["Bob"], guild["Cara"]
    guild.set_online("Bob", False)
    rogue = [k for k in a.ns.db.killLog.values() if k.victim == "Rogue"][0]
    a.ns.RemoveKill(rogue)
    guild.run(3)
    assert not any(k.victim == "Rogue" for k in c.ns.db.killLog.values())
    assert any(k.victim == "Rogue" for k in b.ns.db.killLog.values())

    # Bob comes back with the old copy: his sync must not bring it back.
    guild.set_online("Bob", True)
    b.ns.SyncKills()
    guild.run(30, step=0.5)
    b.ns.RequestLedger()
    guild.run(30, step=0.5)
    for x in (a, b, c):
        assert not any(k.victim == "Rogue" for k in x.ns.db.killLog.values())

    before = [len(x.ns.db.killLog) for x in (a, b, c)]
    b.said()
    b.ns.RemoveKill(b.ns.db.killLog[1])
    guild.run(3)
    assert [len(x.ns.db.killLog) for x in (a, b, c)] == before
    assert b.said("officers")


def test_month_ranges_and_champion_announcement():
    # 2027-03-03 12:00 UTC
    guild = Guild([("Alice", 1), ("Bob", 3)], start=1804075200)
    a = guild["Alice"]
    fromT, toT, name, key = a.ns.MonthRange(0)
    assert (name, key) == ("March", "2027-03")
    assert fromT == 1803859200  # 2027-03-01 00:00 UTC
    fromT, toT, name, key = a.ns.MonthRange(-1)
    assert (name, key, (toT - fromT) // 86400) == ("February", "2027-02", 28)
    fromT, toT, name, key = a.ns.MonthRange(-13)
    assert (name, key, (toT - fromT) // 86400) == ("February", "2026-02", 28)
    # Leap year: February 2028 has 29 days.
    guild.jump(365 * 86400)
    fromT, toT, name, key = a.ns.MonthRange(-1)
    assert (name, key, (toT - fromT) // 86400) == ("February", "2028-02", 29)
    guild.jump(-365 * 86400)

    feb_from, feb_to, _, _ = a.ns.MonthRange(-1)
    for i in range(3):
        add(a, feb_from + 3600 * (i + 1), "Victim%d" % i, ["Bob"])
    add(a, feb_from + 86400, "Other", ["Alice"])
    a.said()
    a.ns.AnnounceChampion()
    lines = a.said("Top Head Hunters of February")
    assert len(lines) == 1 and "Bob" in lines[0]
    a.ns.AnnounceChampion()
    assert a.said("Top Head Hunters") == []  # only once per month


def test_kill_log_zone_filter():
    from harness import Guild
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    t = int(guild.clock)
    for i, zone in enumerate(["Hillsbrad Foothills", "Duskwood", "Hillsbrad Foothills"]):
        bob.ns.MergeKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc%d", zone = "%s", killers = { "Bob" } }'
                                      % (t - 500 + i * 100, i, zone)))
    bob.ns.OpenPanel("kills")
    opts = bob.ns.KillZoneOptions()
    assert [opts[i][1] for i in range(1, len(opts) + 1)] == ["", "Hillsbrad Foothills", "Duskwood"]
    assert opts[2][2] == "Hillsbrad Foothills (2)"
    assert bob.ns.ShownKillCount() == 3
    bob.ns.SetKillZone("Hillsbrad Foothills")
    assert bob.ns.ShownKillCount() == 2
    bob.ns.SetKillZone("")
    assert bob.ns.ShownKillCount() == 3
    assert not bob.errors()


def test_kill_alert_near_you_and_spotted_badge():
    from harness import Guild
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    t = int(guild.clock)
    bob.said()
    bob.ns.ShowKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc", zone = "Stranglethorn Vale", killers = { "Alice" } }' % t), True)
    assert bob.said("(near you)")
    bob.ns.ShowKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc2", zone = "Duskwood", killers = { "Alice" } }' % t), True)
    assert bob.said("near you") == []
    bob.lua.eval('function(ns, t) table.insert(ns.db.spotted, 1, { name = "Ganker", zone = "Duskwood", by = "Alice", t = t }) end')(bob.ns, t)
    bob.ns.OpenPanel("kills")
    assert not bob.errors()


def test_kill_milestones_once_a_month():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    a = guild["Alice"]
    start = int(a.ns.MonthRange(0)[0])
    now = int(guild.clock)
    # 98 older kills this month, caught up quietly; then fresh ones.
    for i in range(98):
        add(a, max(start + 60, now - 7200) - i, "Foe%d" % i, ["Bob"])
    add(a, now - 30, "Foe98", ["Bob"])
    assert not a.said("kill this month")
    add(a, now - 10, "Grak", ["Alice", "Bob"])          # the 100th
    said = a.said("kill this month")
    assert said and "The guild's 100th kill this month! Alice made it, on Grak in STV." in said[0]
    add(a, now - 5, "Zug", ["Alice"])                    # no second banner
    assert not a.said("kill this month")
    assert a.ns.db.killMilestones[a.ns.MonthRange(0)[3]] == 100
    assert not a.errors()


def test_pvp_partner_on_the_player_profile():
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    a = guild["Alice"]
    now = int(guild.clock)
    add(a, now - 300, "Grak", ["Alice", "Bob"])
    add(a, now - 200, "Zug", ["Bob", "Alice"])
    add(a, now - 100, "Vex", ["Alice", "Cara"])
    p = a.ns.PlayerProfile("Alice")
    assert (p.partner, p.partnerCount) == ("Bob", 2)
    # Alice landed every killing blow here: her first was Grak; Bob has none.
    assert a.ns.PlayerProfile("Alice").firstKill.victim == "Grak"
    assert a.ns.PlayerProfile("Bob").firstKill is None
    assert a.ns.PlayerProfile("Cara").partner == "Alice"
    a.ns.ShowPlayerCard("Alice")
    card = a.lua.eval("WarcrestPlayerCard")
    text = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", card.pvpLines.GetText(card.pvpLines))
    assert "Fights alongside: Bob, 2 kills together" in text
    assert not a.errors()


def test_kill_feed_window():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    a = guild["Alice"]
    now = int(guild.clock)
    for i in range(12):
        add(a, now - 1000 + i * 60, "Foe%d" % i, ["Bob"])
    lines = [re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", x) for x in a.ns.KillFeedLines(10).values()]
    assert len(lines) == 10 and lines[0].endswith("Bob killed Foe11")
    a.run('SlashCmdList.WARCREST("feed")')
    win = a.lua.eval("WarcrestKillFeed")
    assert win.IsShown(win) and a.ns.db.killFeed
    assert "Foe11" in win.rows[1].GetText(win.rows[1])
    add(a, now + 5, "Grak", ["Alice"])
    guild.run(3)
    assert "Grak" in win.rows[1].GetText(win.rows[1])
    a.run('SlashCmdList.WARCREST("feed")')
    assert not win.IsShown(win) and not a.ns.db.killFeed
    assert not a.errors()


def test_title_preview_for_kill_alerts():
    guild = Guild([("Alice", 1)])
    a = guild["Alice"].ns
    assert a.KillPreview("Bob", "level", "Really Did") == "Bob Really Did kill Grak in Duskwood"
    assert a.KillPreview("Bob", "avenger", "the Avenger") == "Bob the Avenger killed Grak in Duskwood"
    assert a.KillPreview("Bob", None, None) == "Bob killed Grak in Duskwood"
    a.ShowTitleChooser()
    assert not guild["Alice"].errors()


def test_title_chooser_hover_says_how_rare():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    a = guild["Alice"]
    a.ns.ShowTitleChooser()
    got = a.lua.eval("""function(ns)
      local out = {}
      GameTooltip.AddLine = function(_, text) out[#out + 1] = text end
      local list = WarcrestTitles and WarcrestTitles.list
      for _, row in ipairs(list and list.rows or {}) do
        if row.item and row.item.id == "level" then row:GetScript("OnEnter")(row) end
      end
      return table.concat(out, "\\\\n")
    end""")(a.ns)
    assert "Really Did kill Grak" in got and "Earned by 2, worn by 0." in got
    assert not a.errors()


def test_death_alert_says_a_low_level_victims_level():
    guild = Guild([("Alice", 1)])
    a = guild["Alice"].ns
    low = guild["Alice"].lua.eval('{ who = "Bob", kind = "pvp", sub = "world", zone = "STV", killer = "Grak", level = 32 }')
    top = guild["Alice"].lua.eval('{ who = "Bob", kind = "pvp", sub = "world", zone = "STV", killer = "Grak", level = 60 }')
    assert a.DescribeDeath(low) == "Bob (32) was killed by Grak in STV"
    assert a.DescribeDeath(top) == "Bob was killed by Grak in STV"
