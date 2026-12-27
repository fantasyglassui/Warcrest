"""The Annals: a lasting summary of each month, that only goes up."""
from harness import Guild
from test_war import kill, died_to
from test_bosses import in_raid_instance, kill as boss_kill

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]
BIG = M + [("Dan", 3), ("Eve", 3), ("Finn", 3)]


def this_key(c):
    return c.ns.MonthRange(0)[3]


def test_a_month_counts_kills_deaths_and_bosses():
    guild = Guild(BIG, raid=[n for n, _ in BIG])
    bob = guild["Bob"]
    kill(bob, "Grim", "Bloodfang")
    kill(bob, "Thrak", "Bloodfang")
    died_to(guild, "Cara", "Grim", "Bloodfang")
    in_raid_instance(guild)
    boss_kill(guild, 2001, "Rage Winterchill")
    bob.ns.RefreshAnnals()
    key = this_key(bob)
    m = bob.ns.Annal(key)
    assert m.guild.kills == 2 and m.guild.deaths == 1 and m.guild.bosses == 1
    assert list(m.guild.firsts.values()) == ["Rage Winterchill"]
    assert m.p["Bob"].k == 2 and m.p["Cara"].d == 1 and m.p["Alice"].b == 1
    assert bob.errors() == []


def test_a_month_only_goes_up_when_records_age_out():
    guild = Guild(M)
    bob = guild["Bob"]
    kill(bob, "Grim", "Bloodfang")
    kill(bob, "Thrak", "Bloodfang")
    bob.ns.RefreshAnnals()
    key = this_key(bob)
    bob.lua.eval('wipe')(bob.ns.db.killLog)          # the kills age out of the log
    bob.ns.RefreshAnnals()
    m = bob.ns.Annal(key)
    assert m.guild.kills == 2 and m.p["Bob"].k == 2


def test_months_add_up_and_rank():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.lua.eval('''function(ns) ns.db.annals = {
      ["2027-01"] = { guild = { kills = 5, firsts = { "Lucifron" } }, p = { Bob = { k = 4 }, Cara = { k = 1 } } },
      ["2027-02"] = { guild = { kills = 3, firsts = {} }, p = { Cara = { k = 3, n = 2 } } },
      ["2026-12"] = { guild = { kills = 9, firsts = {} }, p = { Alice = { k = 9 } } } } end''')(bob.ns)
    players, g = bob.ns.AnnalsBetween("2027-01", "2027-03")
    assert g.kills == 8 and list(g.firsts.values()) == ["Lucifron"]
    assert players["Cara"].k == 4 and players["Cara"].months == 2
    top = bob.ns.AnnalRanking(players, "k")
    assert [top[1].name, top[2].name] == ["Bob", "Cara"] or [top[1].name, top[2].name] == ["Cara", "Bob"]
    assert bob.ns.MonthName("2027-01") == "January 2027"


def test_the_background_refresh_runs_a_month_at_a_time():
    guild = Guild(M)
    bob = guild["Bob"]
    kill(bob, "Grim", "Bloodfang")
    bob.login()
    guild.run(45)          # 8 + 20 s after login, then a few seconds a month
    m = bob.ns.Annal(this_key(bob))
    assert m and m.guild.kills == 1
    assert bob.errors() == []
