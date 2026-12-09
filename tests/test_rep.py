"""Guild rep: earned only by playing together, at most 1,000 a day, and it only goes up."""
from harness import Guild
from test_crafters import TAILOR, open_window

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]
DAY = 86400


def rep(client, name):
    total, today, rank, rank_name = client.ns.Rep(name)[:4]
    return total, today, rank, rank_name


def fake_raid_nights(client, times):
    """Raid nights for Alice at these times (instead of real raid sessions)."""
    client.lua.eval("""function(ns, times)
      local list = {}
      for i = 1, #times do list[i] = times[i] end
      ns.RaidNightsAttended = function(name) if ns.Key(name) == ns.Key("Alice") then return list end return {} end
      ns.ReindexLedger()
    end""")(client.ns, client.lua.table(*times))


def test_nothing_yet_is_neutral():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    assert rep(a, "Alice")[:4] == (0, 0, 1, "Neutral")
    assert not a.errors()


def test_grouped_time_counts_when_both_of_you_report_it():
    guild = Guild(M, raid=["Alice", "Bob"])
    for n in ("Alice", "Bob"):
        guild[n].login()
    guild.run(35 * 60, step=1)
    guild.set_raid([])            # the group ends: the rest is noted too
    guild.run(120, step=1)
    a, b = guild["Alice"], guild["Bob"]
    total = rep(a, "Alice")[0]
    assert 20 <= total <= 40      # about 35 minutes together: 10 rep per 10 minutes
    assert rep(b, "Alice")[0] == total          # everyone works out the same number
    assert rep(a, "Bob")[0] == rep(b, "Bob")[0] > 0
    assert rep(a, "Cara")[0] == 0               # not in the group
    assert not a.errors() and not b.errors()


def test_grouped_time_alone_doesnt_count():
    # Bob is in the group but has no Warcrest, so nobody confirms Alice's time.
    guild = Guild(M, raid=["Alice", "Bob"])
    guild["Alice"].login()
    guild["Bob"].online = False
    guild.run(40 * 60, step=1)
    a = guild["Alice"]
    assert len(list(a.ns.LedgerEntries("GR").values())) >= 1   # her time was noted
    assert rep(a, "Alice")[0] == 0


def test_at_most_1000_a_day_and_the_ranks():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    now = int(guild.clock)
    # 15 raid nights today (1,500 rep, capped) and 25 spread over 25 earlier days.
    fake_raid_nights(a, [now - 60 * i for i in range(15)] + [now - DAY * (i + 1) for i in range(25)])
    total, today, rank, name = rep(a, "Alice")
    assert today == 1000
    assert total == 1000 + 25 * 100
    assert (rank, name) == (2, "Friendly")
    assert a.ns.RepRank(42000)[1] == "Exalted"
    assert a.ns.RepRank(20999)[1] == "Honored"


def test_it_only_goes_up():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    now = int(guild.clock)
    fake_raid_nights(a, [now - DAY * i for i in range(4)])
    assert rep(a, "Alice")[0] == 400
    fake_raid_nights(a, [])          # the old records age out
    assert rep(a, "Alice")[0] == 400


def test_ranking_up_shows_a_banner():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(10)
    a.said()
    now = int(guild.clock)
    fake_raid_nights(a, [now - DAY * i for i in range(30)])
    a.ns.OnHistoryChanged()
    guild.run(5)
    assert a.said("You're now Friendly with the guild")
    assert a.ns.db.repRank == 2
    assert not a.errors()


def test_a_finished_crafting_order_gives_the_crafter_rep():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    open_window(bob, "tradeSkill = " + TAILOR, "TRADE_SKILL_SHOW")
    guild.run(35)
    e = cara.ns.PlaceCraftOrder("Bob", "13858", True, "")
    guild.run(3)
    bob.ns.UpdateCraftOrder(e.id, "done")
    guild.run(3)
    assert rep(cara, "Bob")[0] == 25
    assert rep(bob, "Bob")[0] == 25
    assert rep(bob, "Cara")[0] == 0


def set_peak(client, name, total):
    client.lua.eval("""function(ns, name, total)
      ns.db.repPeak[ns.Key(name)] = total
      ns.ReindexLedger()
    end""")(client.ns, name, total)


def test_rank_rewards():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    assert a.ns.RepBadge("Bob") is None and a.ns.RepBorder("Bob") is None
    set_peak(a, "Bob", 3000)
    assert a.ns.RepBadge("Bob")[0] == "Friendly" and a.ns.RepBorder("Bob") is None
    set_peak(a, "Bob", 9000)
    silver = a.ns.RepBorder("Bob")
    set_peak(a, "Bob", 21000)
    gold = a.ns.RepBorder("Bob")
    assert silver[1] != gold[1]
    # Banners about Bob get his border.
    b = a.ns.ShowBanner("kill", "Bob killed Grak", None, "Bob")
    assert b.repEdge
    b2 = a.ns.ShowBanner("death", "Cara died", None, "Cara")
    assert not b2.repEdge
    # Exalted: the title in Exalted orange (in the window; chat keeps the plain name).
    a.lua.eval('function(ns) ns.TitleOf = function(n) if n == "Bob" then return "the Bold", "x" end end end')(a.ns)
    assert a.ns.TitledNameShown("Bob") == "Bob the Bold"
    set_peak(a, "Bob", 42000)
    assert a.ns.TitledNameShown("Bob") == "Bob |cff%sthe Bold|r" % a.ns.EXALTED_TITLE_COLOR
    assert a.ns.TitledName("Bob") == "Bob the Bold"
    a.ns.ShowPlayerCard("Bob")
    assert not a.errors()


def test_most_rep_this_month():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    now = int(guild.clock)
    fake_raid_nights(a, [now - 60 * i for i in range(3)])
    start, end = a.ns.MonthRange(0)[:2]
    top = a.ns.RepLeaders(start, end, 4)
    assert top[1].name == "Alice" and top[1].rep == 300
    assert a.ns.RepEarned("Alice", now - DAY, now + 60) == 300
    totals = list(a.ns.RepTotals(5).values())
    assert totals[0].name == "Alice" and totals[0].rep == 300 and totals[0].rankName == "Neutral"
    weeks = list(a.ns.RepWeeks("Alice", 8).values())
    assert len(weeks) == 8 and weeks[-1] + weeks[-2] >= 300 and sum(weeks) == 300
    assert "The last 8 weeks, oldest first: " in a.ns.RepRewardsText("Alice")
    src = list(a.ns.RepSourcesBetween("Alice", start, end).values())
    assert (src[0].source, src[0].rep) == ("raids", 300)
    a.ns.OpenPanel("achievements", "guild")
    a.ns.RefreshPanel()
    assert not a.errors()


def test_what_each_rank_gives_and_buddies_on_the_card():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    set_peak(a, "Alice", 3500)
    text = a.ns.RepRewardsText("Alice")
    assert "Yours: Friendly" in text and "Next: Honored" in text
    a.ns.BecomeBuddy("Bob")
    a.ns.ShowPlayerCard("Bob")
    card = a.lua.eval("WarcrestPlayerCard")
    assert "Buddy: Alice, 14 days left" in card.status.GetText(card.status)
    assert not a.errors()


def test_where_todays_rep_came_from_and_the_pace():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    now = int(guild.clock)
    # Two raid nights today, one a day for the 13 days before.
    fake_raid_nights(a, [now - 60, now - 120] + [now - DAY * (i + 1) for i in range(13)])
    src = a.ns.RepSources("Alice")
    assert [(src[i].source, src[i].label, src[i].rep) for i in range(1, len(src) + 1)] == [("raids", "Raid nights", 200)]
    # 1,500 rep in the last two weeks: about 107 a day, so 1,500 more to Friendly takes about 14 days.
    assert a.ns.RepDaysToNext("Alice") == 14
    text = a.ns.RepTodayText("Alice")
    assert "Today: 200 of 1,000" in text and "Raid nights: +200" in text
    assert "About 14 days to Friendly at the pace of the last two weeks." in text
    assert "No rep earned today yet." in a.ns.RepTodayText("Bob")
    assert a.ns.RepDaysToNext("Bob") is None
    assert "Rep is earned only by playing together" in a.ns.RepRewardsText("Alice")


def test_played_together_on_the_card():
    guild = Guild(M, raid=["Alice", "Bob"])
    for n in ("Alice", "Bob"):
        guild[n].login()
    guild.run(35 * 60, step=1)
    guild.set_raid([])
    guild.run(120, step=1)
    a = guild["Alice"]
    month, total = a.ns.PlayedTogether("Bob")
    assert 30 * 60 <= total <= 40 * 60 and month == total
    assert a.ns.PlayedTogether("Cara") == (0, 0)
    assert a.ns.DurationText(45 * 60) == "45 min"
    assert a.ns.DurationText(3 * 3600 + 120) == "3 h"
    assert a.ns.DurationText(3 * 3600 + 30 * 60) == "3 h 30 min"
    a.ns.ShowPlayerCard("Bob")
    lines = [a.lua.eval("function(i) return WarcrestPlayerCard.profile[i]:GetText() end")(i) for i in (1, 2, 3)]
    assert any(l and "Grouped with you:" in l for l in lines), lines
    assert not a.errors()


def test_seasons_leaderboard_and_champion_badge():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(5)
    s_from, s_to, name = a.ns.SeasonRange(0)
    assert s_to - s_from >= 89 * DAY and s_to - s_from <= 92 * DAY
    assert s_from <= guild.clock < s_to
    p_from, p_to, p_name = a.ns.SeasonRange(-1)
    assert p_to == s_from and p_name != name and "-" in p_name
    # Alice topped last season's rep: a badge on her card.
    fake_raid_nights(a, [p_from + 43200 + 86400 * i for i in range(3)])  # midday: rep is kept by the computer's date
    assert list(a.ns.SeasonChampionships("Alice").values()) == [p_name]
    assert len(list(a.ns.SeasonChampionships("Bob").values())) == 0
    a.ns.ShowPlayerCard("Alice")
    card = a.lua.eval("WarcrestPlayerCard")
    lines = " ".join(card.profile[i].GetText(card.profile[i]) or "" for i in range(1, 6))
    assert "Season champion: " + p_name in lines
    # The leaderboard switches to this season.
    a.ns.OpenPanel("achievements", "guild")
    a.ns.RefreshPanel()
    assert not a.errors()


def test_close_to_the_next_rank_a_reminder_once_a_day():
    guild = Guild(M)
    a = guild["Alice"]
    a.login()
    guild.run(10)
    a.said()
    now = int(guild.clock)
    fake_raid_nights(a, [now - DAY * i for i in range(26)])     # 2,600: 400 to Friendly
    a.ns.OnHistoryChanged()
    guild.run(5)
    said = a.said("rep to Friendly")
    assert said and "400 rep to Friendly" in said[0]
    a.ns.OnHistoryChanged()
    guild.run(5)
    assert not a.said("rep to Friendly")                         # once a day
