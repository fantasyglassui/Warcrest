"""Officers > To-do and Reliability."""
from harness import Guild

MEMBERS = [("Gm", 0), ("Off", 1), ("Bob", 4)]


def test_tasks_and_notes_reach_officers_only():
    guild = Guild(MEMBERS)
    gm, off, bob = guild["Gm"], guild["Off"], guild["Bob"]
    gm.ns.AddOfficerTask("Promote Bob after Friday")
    gm.ns.SetOfficerNote("Bob", "Great healer, often late")
    guild.run(3)
    tasks = off.ns.OfficerTasks()
    assert len(tasks) == 1 and tasks[1].text == "Promote Bob after Friday"
    assert off.ns.OfficerNote("Bob").text == "Great healer, often late"
    # The member never gets any of it.
    assert len(bob.ns.OfficerTasks()) == 0
    assert bob.ns.OfficerNote("Bob") is None
    # Members can't add to it.
    assert bob.ns.AddOfficerTask("sneaky") is None
    for c in guild.clients.values():
        assert c.errors() == []


def test_done_and_removed_spread_and_latest_wins():
    guild = Guild(MEMBERS)
    gm, off = guild["Gm"], guild["Off"]
    t = gm.ns.AddOfficerTask("Set up BWL")
    guild.run(3)
    off.ns.SetOfficerTaskDone(t.id, True)
    guild.run(3)
    assert gm.ns.OfficerTasks()[1].done
    gm.ns.RemoveOfficerItem(t.id)
    guild.run(3)
    assert len(off.ns.OfficerTasks()) == 0


def test_an_officer_logging_in_catches_up():
    guild = Guild(MEMBERS)
    gm, off = guild["Gm"], guild["Off"]
    guild.set_online("Off", False)
    gm.ns.AddOfficerTask("Book the Onyxia run")
    guild.run(3)
    guild.set_online("Off", True)
    off.ns.AskOfficerDesk()
    guild.run(8)
    assert off.ns.OfficerTasks()[1].text == "Book the Onyxia run"


def test_reliability_counts_no_shows():
    guild = Guild([("Gm", 0), ("Alice", 1), ("Bob", 3)], raid=["Gm", "Alice"])
    gm, alice, bob = guild["Gm"], guild["Alice"], guild["Bob"]
    gm.ns.CreateRaid("Molten Core", gm.lua.eval("time()") + 3600, "")
    guild.run(3)
    ev = gm.ns.RaidEvents()[1].id
    alice.ns.SignUp(ev, "accept", "dps")
    bob.ns.SignUp(ev, "accept", "tank")       # says yes, never comes
    guild.run(3)
    gm.ns.StartRaidSession(ev, "Molten Core", 10, 10, 15)
    guild.run(5)
    rel = {r.name: r for r in gm.ns.Reliability().values()}
    assert rel["Bob"].noShows == 1 and rel["Bob"].rate == 0
    assert rel["Alice"].came == 1 and rel["Alice"].rate == 100
    assert gm.errors() == []
