"""Wipe tracking (pulls, wipes, best kill times) and the officers' list of
inactive members."""
from harness import Guild
from test_bosses import MEMBERS, RAID, in_raid_instance


def pull(guild, boss, secs, ok, who=("Alice", "Bob")):
    for n in who:
        guild[n].fire("ENCOUNTER_START", 663, boss, 9, 20)
    guild.run(secs)
    for n in who:
        guild[n].fire("ENCOUNTER_END", 663, boss, 9, 20, 1 if ok else 0)
    guild.run(8)


def test_pulls_wipes_and_best_kill_time():
    guild = Guild(MEMBERS, raid=RAID)
    in_raid_instance(guild, "Molten Core")
    pull(guild, "Lucifron", 40, False)
    pull(guild, "Lucifron", 3, False)            # a reset, not an attempt
    pull(guild, "Lucifron", 95, True)
    cara = guild["Cara"]
    p = cara.ns.BossPulls("Molten Core", "Lucifron")
    assert p.pulls == 2 and p.wipes == 1 and p.kills == 1 and 94 <= p.best <= 97
    assert p.wipesBeforeFirst == 1
    pull(guild, "Lucifron", 70, True)
    assert 69 <= cara.ns.BossPulls("Molten Core", "Lucifron").best <= 72
    assert cara.said("New best kill time on")
    assert cara.ns.FightTime(272) == "4:32"
    # Only wiped so far: the boss and raid still show on Progress.
    pull(guild, "Magmadar", 60, False)
    cara.ns.OpenPanel("raids", "progress")
    guild.run(1)
    assert not cara.errors()


def test_pulls_outside_a_guild_raid_dont_count():
    guild = Guild(MEMBERS, raid=["Alice", "Bob", "Cara"])        # too few guild members
    in_raid_instance(guild, "Molten Core")
    pull(guild, "Lucifron", 40, False)
    assert guild["Alice"].ns.BossPulls("Molten Core", "Lucifron") is None


def test_inactive_members():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    guild.set_online("Dan", False)
    guild.set_online("Eve", False)
    alice.run("""GetGuildRosterLastOnline = function(i)
      local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
      if online then return nil end
      if name:find("^Dan") then return 0, 2, 5, 0 end           -- 65 days
      return 0, 0, 3, 0                                          -- 3 days
    end""")
    alice.ns.RosterChanged()
    away = list(alice.ns.InactiveMembers(30).values())
    assert [m.name for m in away] == ["Dan"]
    assert len(list(alice.ns.InactiveMembers(1).values())) == 2
    text = alice.ns.InactiveText(30)
    assert text.splitlines()[0] == "Away for 30 days or more (1):"
    assert text.splitlines()[1].startswith("- Dan (") and "away 2 months" in text
    # The roster as text: a header row and one row per member, tab-separated.
    rows = alice.ns.RosterText(alice.ns.GetRoster()).splitlines()
    assert rows[0] == ("Name\tLevel\tClass\tRank\tGuild rep\tLast online\tRaid nights (30 days)"
                       "\tGuild events (30 days)\tLast raid")
    dan = [r for r in rows if r.startswith("Dan\t")][0].split("\t")
    assert dan[1] == "60" and dan[5] == "2 months" and dan[6:] == ["0", "0", "-"]
    # Attendance: raid nights in 30 days and the last one, in the copy and the hover.
    alice.lua.eval("""function(ns)
      local now = GetServerTime()
      ns.RaidNightsAttended = function(name)
        if ns.Key(name) == ns.Key("Eve") then return { now - 40 * 86400, now - 5 * 86400, now - 2 * 86400 } end
        return {}
      end
    end""")(alice.ns)
    nights, events, last = alice.ns.MemberAttendance("Eve")
    assert (nights, events) == (2, 0) and last is not None
    rows = alice.ns.RosterText(alice.ns.GetRoster()).splitlines()
    eve = [r for r in rows if r.startswith("Eve\t")][0].split("\t")
    assert eve[6] == "2" and eve[8] != "-"
    m = [x for x in alice.ns.GetRoster().values() if x.name.startswith("Eve")][0]
    assert "Last 30 days: 2 raid nights, 0 guild events" in alice.ns.RosterTooltip(m)
    alice.ns.OpenPanel("officers", "inactive")
    # Only one rank: Dan's rank lists him, any other rank nobody.
    dan_rank = away[0].rankIndex
    assert sorted(m.name for m in alice.ns.InactiveMembers(1, dan_rank).values()) == ["Dan", "Eve"]
    assert alice.ns.InactiveText(30, dan_rank + 1).splitlines() == ["Away for 30 days or more (0):"]
    assert len(list(alice.ns.InactiveMembers(30, dan_rank + 1).values())) == 0
    alice.ns.SetInactiveRank(dan_rank)
    alice.ns.SetInactiveRank(None)
    alice.ns.OpenPanel("roster")
    guild.run(1)
    assert not alice.errors()


def test_guild_health_card():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    guild.set_online("Dan", False)
    alice.run("""GetGuildRosterLastOnline = function(i)
      local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
      if online then return nil end
      return 0, 0, 10, 0                                         -- 10 days
    end""")
    alice.ns.RosterChanged()
    h = alice.ns.GuildHealth()
    assert h.members == len(MEMBERS) and h.loggedIn == len(MEMBERS) - 1
    assert h.playing == 0 and h.rep == 0
    alice.ns.OpenPanel("officers")
    assert not alice.errors()


def test_wipes_tonight_in_the_raid_night_recap():
    guild = Guild(MEMBERS, raid=RAID)
    in_raid_instance(guild, "Molten Core")
    alice = guild["Alice"]
    alice.ns.StartRaidSession("", "Molten Core", 10, 0, 15)
    guild.run(3)
    pull(guild, "Lucifron", 40, False)
    pull(guild, "Lucifron", 70, False)
    pull(guild, "Lucifron", 95, True)
    wipes = guild["Cara"].ns.WipesBetween(0, 2 ** 31)
    assert [(w.boss, w.wipes) for w in wipes.values()] == [("Lucifron", 2)]
    s = alice.ns.LedgerEntries("RS")[1]
    r = alice.ns.RaidNightRecap(s)
    lines = alice.ns.RaidNightRecapLines(r)
    assert any("Wipes: Lucifron 2." in lines[i] for i in range(1, len(lines) + 1))
