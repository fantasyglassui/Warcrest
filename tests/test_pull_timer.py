"""Pull timer: the raid leader counts down to the pull for everyone in the raid."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def text(c):
    f = c.lua.eval("WarcrestPullTimer")
    return f.text.GetText(f.text) if f and f.IsShown(f) else None


def test_a_countdown_for_the_raid():
    guild = Guild(M, raid=["Alice", "Bob"])
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    alice.run('SlashCmdList.WARCREST("pull 5")')
    guild.run(1)
    assert text(alice).startswith("Pull in ") and text(bob).startswith("Pull in ")
    assert cara.lua.eval("WarcrestPullTimer") is None          # not in the raid
    sent = alice.lua.eval("chatSent")
    assert sent[1][1] == "Pull in 5 seconds" and sent[1][2] == "RAID_WARNING"
    guild.run(5)
    assert text(bob) == "Pull!"
    guild.run(3)
    assert text(bob) is None
    # Cancelling.
    alice.ns.StartPullTimer(10)
    guild.run(2)
    assert text(bob)
    alice.ns.StartPullTimer(0)
    guild.run(1)
    assert text(bob) is None
    for c in (alice, bob, cara):
        assert not c.errors()


def test_only_in_a_raid_and_sane_numbers():
    guild = Guild(M)
    alice = guild["Alice"]
    assert not alice.ns.StartPullTimer(10)
    assert alice.said("for raids")
    guild.set_raid(["Alice", "Bob"])
    assert not alice.ns.StartPullTimer(500)


def test_ready_check_summary_for_the_leader():
    guild = Guild(M, raid=["Alice", "Bob", "Cara"])
    alice = guild["Alice"]
    alice.run('units.raid2 = { name = "Bob" }; units.raid3 = { name = "Cara" }')
    alice.fire("READY_CHECK", "Alice", 30)
    alice.fire("READY_CHECK_CONFIRM", "raid2", False)
    alice.said()
    alice.fire("READY_CHECK_FINISHED")
    assert alice.said("Ready check: not ready: Bob; no answer (away?): Cara.")
    alice.fire("READY_CHECK", "Alice", 30)
    alice.fire("READY_CHECK_CONFIRM", "raid2", True)
    alice.fire("READY_CHECK_CONFIRM", "raid3", True)
    alice.fire("READY_CHECK_FINISHED")
    assert alice.said("everyone is ready")
    assert not alice.errors()
