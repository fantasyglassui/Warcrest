"""Guild contests: most kills, and a fishing derby."""
from harness import Guild

MEMBERS = [("Gm", 0), ("Alice", 1), ("Bob", 3)]


def test_fishing_derby_counts_fish_and_announces_the_winner():
    guild = Guild(MEMBERS)
    gm, alice, bob = guild["Gm"], guild["Alice"], guild["Bob"]
    assert gm.ns.StartContest("fish", 15, "Sunday derby")
    assert not bob.ns.StartContest("fish", 15)     # officers only
    guild.run(3)
    live = bob.ns.LiveContest()
    assert live and live.title == "Sunday derby"
    for who, catches in (("Alice", 2), ("Bob", 3)):
        c = guild[who]
        c.run('fishingLoot = true; lootSlots = { { name = "Raw Brilliant Smallfish", count = 1 } }')
        for _ in range(catches):
            c.fire("LOOT_OPENED")
    guild.run(15)
    top = gm.ns.ContestStandings(gm.ns.LiveContest())
    assert top[1].name == "Bob" and top[1].n == 3 and top[2].n == 2
    guild.run(16 * 60)
    assert gm.ns.LiveContest() is None
    assert any("Bob wins with 3" in l for l in alice.said())
    for c in guild.clients.values():
        assert c.errors() == []


def test_only_fishing_loot_counts():
    guild = Guild(MEMBERS)
    gm, bob = guild["Gm"], guild["Bob"]
    gm.ns.StartContest("fish", 30)
    guild.run(3)
    bob.run('fishingLoot = false; lootSlots = { { name = "Linen Cloth", count = 2 } }')
    bob.fire("LOOT_OPENED")
    guild.run(15)
    assert len(gm.ns.ContestStandings(gm.ns.LiveContest())) == 0


def test_contests_page_draws():
    guild = Guild(MEMBERS)
    gm = guild["Gm"]
    gm.ns.StartContest("kills", 60)
    guild.run(3)
    gm.ns.OpenPanel("contests")
    gm.ns.RefreshPanel()
    assert gm.errors() == []
