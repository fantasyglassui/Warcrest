"""Boss tactic cards and the raid night timeline."""
from harness import Guild
from test_bosses import MEMBERS, RAID, in_raid_instance
from test_pulls_inactive import pull


def test_tactic_card_pops_up_once_when_you_target_the_boss():
    guild = Guild(MEMBERS, raid=RAID)
    alice, bob = guild["Alice"], guild["Bob"]
    assert alice.ns.SetTactic("Lucifron", "all", "Kill the adds first. Decurse!")
    assert alice.ns.SetTactic("Lucifron", "healer", "Dispel Impending Doom fast.")
    assert not bob.ns.SetTactic("Lucifron", "all", "Bob's way")      # officers only
    guild.run(3)
    lines = bob.ns.TacticLinesFor("lucifron", "healer")
    assert [l.text for l in lines.values()] == ["Kill the adds first. Decurse!", "Dispel Impending Doom fast."]
    assert len(bob.ns.TacticLinesFor("Lucifron", "tank")) == 1
    in_raid_instance(guild, "Molten Core")
    bob.run('inInstance, instanceType = true, "raid"')
    guild.run(2)
    shown = []
    bob.ns.ShowTacticCard = lambda boss: shown.append(boss)
    bob.run('units.target = { name = "Lucifron", player = false, hostile = true }')
    bob.fire("PLAYER_TARGET_CHANGED")
    bob.fire("PLAYER_TARGET_CHANGED")
    assert shown == ["Lucifron"]
    alice.ns.ShowTacticCard("Lucifron")
    alice.ns.OpenPanel("tactics")
    assert alice.errors() == [] and bob.errors() == []


def test_timeline_of_a_raid_night():
    guild = Guild(MEMBERS, raid=RAID)
    in_raid_instance(guild, "Molten Core")
    alice = guild["Alice"]
    alice.ns.StartRaidSession("", "Molten Core", 10, 10, 15)
    guild.run(5)
    pull(guild, "Lucifron", 40, False)
    guild.run(20 * 60)
    pull(guild, "Lucifron", 95, True)
    alice.ns.EndRaidSession()
    guild.run(5)
    night = guild["Cara"].ns.RaidNights()[1]
    ev = [(e.kind, e.text) for e in guild["Cara"].ns.RaidNightTimeline(night).values()]
    kinds = [k for k, _ in ev]
    assert kinds[0] == "start" and kinds[-1] == "end"
    assert "wipe" in kinds and "kill" in kinds and "break" in kinds
    assert any("Lucifron killed in" in t and "pull 2" in t for _, t in ev)
    guild["Cara"].ns.OpenPanel("timeline")
    assert guild["Cara"].errors() == []
