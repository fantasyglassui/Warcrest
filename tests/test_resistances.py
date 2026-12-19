"""Resistances in the raid check: each raid member's Warcrest shares theirs."""
from harness import Guild

MEMBERS = [("Gm", 0), ("Alice", 1), ("Bob", 3), ("Cara", 3)]
RAID = ["Alice", "Bob", "Cara"]


def test_raid_members_share_resistances():
    guild = Guild(MEMBERS, raid=RAID)
    guild["Bob"].run("resistances = { [2] = 120, [3] = 10, [4] = 10, [5] = 10, [6] = 10 }")
    guild["Cara"].run("resistances = { [2] = 15, [3] = 15, [4] = 15, [5] = 15, [6] = 15 }")
    guild["Alice"].ns.AskResistances()
    guild.run(6)
    alice = guild["Alice"].ns
    assert alice.ResistanceOf("Bob", "fire") == 120
    assert alice.ResistanceOf("Bob", "frost") == 10
    assert alice.ResistanceOf("Cara", "fire") == 15
    assert alice.ResistanceOf("Gm", "fire") is None      # not in the raid
    for c in guild.clients.values():
        assert c.errors() == []


def test_raid_check_shows_the_school_the_raid_needs():
    guild = Guild(MEMBERS, raid=RAID)
    ns = guild["Alice"].ns
    assert ns.RaidResistSchool("Molten Core") == "fire"
    assert ns.RaidResistSchool("Temple of Ahn'Qiraj") == "nature"
    assert ns.RaidResistSchool("Naxxramas") == "frost"
    assert ns.RaidResistSchool("Zul'Gurub") is None
    guild["Bob"].run("resistances = { [2] = 40 }")
    ns.db.resistAim = 100
    ns.ShowRaidCheck()
    guild.run(6)
    win = ns.RaidCheckWindow()
    assert "under the resistance target" in win.summary.GetText(win.summary)
    assert guild["Alice"].errors() == []
