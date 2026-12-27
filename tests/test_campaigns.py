"""Guild wars as campaigns: declared by officers, scored from the logs, with
weekly reports, a result, and titles for the winning side."""
from harness import Guild
from test_war import kill, died_to

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]
WEEK = 7 * 86400


def test_officers_declare_war_and_it_is_scored_from_the_logs():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    assert not bob.ns.DeclareWar("Bloodfang", 7)          # officers only
    assert alice.ns.DeclareWar("Bloodfang", 7)
    guild.run(3)
    assert not alice.ns.DeclareWar("Bloodfang", 14)       # one war with a guild at a time
    live = cara.ns.LiveCampaigns()
    assert len(live) == 1 and live[1].guild == "Bloodfang" and live[1].days == 7
    assert cara.ns.IsRival("Bloodfang")                   # declaring war marks a rival
    assert any("War on <Bloodfang>" in l for l in cara.said())
    kill(bob, "Grim", "Bloodfang")
    kill(bob, "Thrak", "Bloodfang")
    kill(cara, "Zul", "Shadow Pact")                      # another guild doesn't count
    died_to(guild, "Cara", "Grim", "Bloodfang")
    sc = cara.ns.CampaignScore(live[1])
    assert sc.us == 2 and sc.them == 1 and sc.result is None
    assert sc.top[1].name == "Bob" and sc.top[1].n == 2
    assert sc.theirTop[1].name == "Grim"
    assert all(c.errors() == [] for c in guild.clients.values())


def test_a_weekly_report_then_the_result_and_the_titles():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    alice.ns.DeclareWar("Bloodfang", 14)
    guild.run(3)
    kill(bob, "Grim", "Bloodfang")
    guild.jump(WEEK)
    guild.run(65)
    assert any("week 1: we killed 1, they killed 0" in l for l in cara.said())
    kill(bob, "Thrak", "Bloodfang")
    guild.jump(WEEK)
    guild.run(65)
    assert any("We won the war on <Bloodfang>, 2 to 0" in l for l in cara.said())
    c = cara.ns.Campaigns()[1]
    assert cara.ns.CampaignScore(c).result == "won"
    # Bob fought on the winning side and was its top fighter.
    assert len(list(cara.ns.StatTimes("Bob", "warWins").values())) == 1
    assert len(list(cara.ns.StatTimes("Bob", "warTop").values())) == 1
    assert len(list(cara.ns.StatTimes("Cara", "warWins").values())) == 0


def test_the_result_lasts_after_the_logs_age_out():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    alice.ns.DeclareWar("Bloodfang", 7)
    guild.run(3)
    kill(bob, "Grim", "Bloodfang")
    c = bob.ns.Campaigns()[1]
    assert bob.ns.CampaignScore(c).us == 1
    bob.lua.eval('wipe')(bob.ns.db.killLog)
    assert bob.ns.CampaignScore(c).us == 1


def test_officers_end_a_war_early():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.DeclareWar("Bloodfang", 30)
    guild.run(3)
    c = alice.ns.Campaigns()[1]
    assert alice.ns.EndWar(c.id)
    guild.run(3)
    assert len(guild["Cara"].ns.LiveCampaigns()) == 0
    assert guild["Cara"].ns.Campaigns()[1].ended


def test_the_page_draws_for_officers_and_members():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    alice.ns.DeclareWar("Bloodfang", 7)
    guild.run(3)
    kill(bob, "Grim", "Bloodfang")
    for c in (alice, bob):
        c.ns.OpenPanel("campaigns")
        c.ns.RefreshPanel()
        assert c.errors() == []
