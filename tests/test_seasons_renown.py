"""Seasons (numbered from Jan 1, 2027) and Guild Renown, both from the Annals."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]
JAN_15_2027 = 1800000000
DEC_20_2026 = JAN_15_2027 - 26 * 86400
MAY_10_2027 = JAN_15_2027 + 115 * 86400
APR_5_2027 = JAN_15_2027 + 80 * 86400


def annals(c, lua):
    c.lua.eval("function(ns) ns.db.annals = " + lua + "; ns.AnnalsChanged() end")(c.ns)


def test_season_one_starts_on_january_first_2027():
    s = Guild(M, start=JAN_15_2027)["Bob"].ns.SeasonInfo(0)
    assert s.n == 1 and s.name == "Season 1" and s.firstKey == "2027-01" and s.lastKey == "2027-03"
    pre = Guild(M, start=DEC_20_2026)["Bob"].ns.SeasonInfo(0)
    assert pre.n == 0 and pre.name == "Preseason"
    s2 = Guild(M, start=MAY_10_2027)["Bob"].ns.SeasonInfo(0)
    assert s2.n == 2 and s2.firstKey == "2027-04"
    assert Guild(M, start=MAY_10_2027)["Bob"].ns.SeasonInfo(-1).n == 1


def test_boards_titles_and_the_new_season_news():
    guild = Guild(M, start=APR_5_2027)
    bob = guild["Bob"]
    annals(bob, '''{
      ["2027-01"] = { guild = { kills = 9, firsts = {} }, p = { Bob = { k = 6, n = 1 }, Cara = { k = 3, n = 4 } } },
      ["2027-03"] = { guild = { kills = 2, firsts = {} }, p = { Alice = { k = 2, r = 900 } } },
      ["2027-04"] = { guild = { kills = 1, firsts = {} }, p = { Cara = { k = 1 } } } }''')
    boards = bob.ns.SeasonBoards(-1)[0]
    head = boards[1]
    assert head.board.key == "k" and head.rows[1].name == "Bob" and head.rows[1].n == 6
    assert boards[2].rows[1].name == "Cara"
    assert len(list(bob.ns.StatTimes("Bob", "seasonWins").values())) == 1
    assert len(list(bob.ns.StatTimes("Cara", "seasonPodium").values())) == 2   # raider winner, head hunter second
    assert len(list(bob.ns.StatTimes("Cara", "seasonsPlayed").values())) == 2
    bob.ns.CheckNewSeason()
    said = " ".join(bob.said())
    assert "Season 2 has begun" in said and "Head Hunter: Bob" in said
    assert bob.errors() == []


def test_renown_levels_and_unlocks():
    guild = Guild(M)
    bob = guild["Bob"]
    assert bob.ns.Renown().level == 1
    # 2 raid nights (200) + 30 bosses (1,500) + 5,000 rep (500) = 2,200: level 2 (1,500 + 500 = 2,000 to get there).
    annals(bob, '{ ["2026-11"] = { guild = { nights = 2, bosses = 30, rep = 5000, firsts = {} }, p = {} } }')
    r = bob.ns.Renown()
    assert r.points == 2200 and r.level == 2 and r.into == 200 and r.need == 2500
    assert not bob.ns.RenownHas("frame")
    annals(bob, '{ ["2026-11"] = { guild = { nights = 320, firsts = {} }, p = {} } }')
    r = bob.ns.Renown()
    assert r.level >= 9 and bob.ns.RenownHas("frame", "silver") and bob.ns.RenownBest("frame").key == "silver"
    assert any("Renown level" in l for l in bob.said())
    # It only goes up, even if the months shrink.
    annals(bob, '{}')
    assert bob.ns.Renown().level == r.level
