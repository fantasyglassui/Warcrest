"""The Chronicle, Wrapped, and the Legacy pages."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]
JAN_15_2027 = 1800000000
YEAR = '''{
  ["2026-03"] = { guild = { kills = 60, deaths = 12, nights = 4, bosses = 18, firsts = { "Lucifron", "Ragnaros" },
                            rivals = { Bloodfang = { k = 9, d = 3 } }, joined = 2, events = 1, ach = 7, rep = 12000, active = 3,
                            bwon = 2, blost = 1 },
                  p = { Bob = { k = 40, d = 3, n = 4, b = 18, r = 6000, a = 3, l = 2, w = 1 }, Cara = { k = 20, n = 3, r = 4000, a = 4 } } },
  ["2026-07"] = { guild = { kills = 5, firsts = {}, rivals = {}, rep = 900, active = 1 }, p = { Cara = { k = 5, r = 900 } } },
  ["2027-01"] = { guild = { kills = 1, firsts = {}, rivals = {}, active = 1 }, p = { Alice = { k = 1 } } } }'''


def setup(c):
    c.lua.eval("function(ns) ns.db.annals = " + YEAR + "; ns.AnnalsChanged() end")(c.ns)


def test_a_chapter_is_written_from_the_month():
    guild = Guild(M, start=JAN_15_2027)
    bob = guild["Bob"]
    setup(bob)
    c = bob.ns.ChronicleChapter("2026-03")
    assert c.title == "The Month Ragnaros Fell" and c.number == 1
    text = " ".join(c.paragraphs.values())
    assert "4 raid nights" in text and "18 bosses" in text and "Lucifron and Ragnaros fell" in text
    assert "killed 60 enemy players and lost 12" in text and "Bob led the hunt with 40" in text and "won 2 battles and lost 1" in text
    assert "<Bloodfang> was beaten, 9 kills to 3" in text and "2 new members joined" in text
    heroes = {h.field: h.name for h in c.heroes.values()}
    assert heroes["k"] == "Bob" and heroes["a"] == "Cara"
    assert bob.ns.ChronicleChapter("2026-07").title == "A Quiet Month"
    keys = list(bob.ns.ChronicleKeys().values())
    assert keys[0] == "2027-01"
    # Heroes of months that are over earn In the Chronicle.
    assert len(list(bob.ns.StatTimes("Bob", "chronicleHero").values())) == 1


def test_wrapped_shows_last_year_in_january():
    guild = Guild(M, start=JAN_15_2027)
    bob = guild["Bob"]
    setup(bob)
    assert bob.ns.WrappedYear() == 2026 and bob.ns.WrappedTime()
    cards = [c.big for c in bob.ns.WrappedGuildCards(2026).values()]
    assert "65" in cards and "March" in cards      # the year's kills, the busiest month
    mine = bob.ns.WrappedPlayerCards(2026, "Bob")
    assert [c.big for c in mine.values()][1] == "40"
    assert len(list(bob.ns.WrappedPlayerCards(2026, "Alice").values())) == 0
    item = bob.ns.WrappedNeedsYou()
    assert item and item.title == "Guild Wrapped 2026"
    bob.ns.ShowWrapped()
    assert bob.ns.CardsShown() == 1
    bob.ns.CardsGo(1)
    assert bob.ns.CardsShown() == 2
    assert bob.ns.WrappedNeedsYou() is None             # seen
    assert bob.errors() == []


def test_the_legacy_pages_draw():
    guild = Guild(M, start=JAN_15_2027)
    bob = guild["Bob"]
    setup(bob)
    for tab in ("chronicle", "wrapped", "seasons", "renown", "campaigns"):
        bob.ns.OpenPanel(tab)
        bob.ns.RefreshPanel()
    bob.ns.ShowSeasonRecap(-1)
    assert bob.errors() == []
    # And with nothing kept at all.
    cara = guild["Cara"]
    for tab in ("chronicle", "wrapped", "seasons", "renown"):
        cara.ns.OpenPanel(tab)
        cara.ns.RefreshPanel()
    assert cara.errors() == []
