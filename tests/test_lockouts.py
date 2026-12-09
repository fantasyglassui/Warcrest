"""Raid lockouts: each guildmate's saved raids are shared, kept until they reset,
and a raid's sign-ups who are already saved are pointed out."""
from harness import Guild

M = [("Alice", 1, "WARRIOR"), ("Bob", 3, "PRIEST"), ("Cara", 3, "MAGE")]
WEEK = 6 * 86400


def lst(t):
    return [t[i] for i in range(1, len(t) + 1)] if t else []


def saved(client, *raids):
    rows = ",".join('{ "%s", %d, %d, %d, %d, %s }' % r for r in raids)
    client.run("savedRaids = { %s }" % rows)
    client.fire("UPDATE_INSTANCE_INFO")


def test_lockouts_are_shared_with_the_guild():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    saved(bob, ("Molten Core", 4411, WEEK, 10, 6, 409), ("Barrow Deeps", 77, WEEK, 8, 2, 0))
    guild.run(3)
    mc = cara.ns.LockoutOf("Bob", "mc")
    assert (mc["id"], mc["done"], mc["total"]) == (4411, 6, 10)
    assert cara.ns.LockoutOf("Bob", "barrow")["done"] == 2   # known by name
    rows, raids = cara.ns.GuildLockouts()
    assert lst(raids)[:2] == ["mc", "barrow"]
    assert [r["name"] for r in lst(rows)] == ["Bob"]
    # Same raid, same ID: on the same lockout.
    saved(guild["Alice"], ("Molten Core", 4411, WEEK, 10, 6, 409))
    guild.run(3)
    assert lst(cara.ns.SameLockout("mc", 4411)) == ["Alice", "Bob"]


def test_forgotten_after_the_reset():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    saved(bob, ("Onyxia's Lair", 9, 3600, 1, 1, 249))
    guild.run(3)
    assert cara.ns.LockoutOf("Bob", "ony") is not None
    guild.jump(7200)
    assert cara.ns.LockoutOf("Bob", "ony") is None


def test_asking_when_you_log_in():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    guild.set_online("Cara", False)
    saved(bob, ("Molten Core", 4411, WEEK, 10, 3, 409))
    guild.run(3)
    guild.set_online("Cara", True)
    cara.login()
    cara.ns.AskLockouts()
    guild.run(15)
    assert cara.ns.LockoutOf("Bob", "mc")["done"] == 3


def test_signups_already_saved_are_pointed_out():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    ev = alice.ns.CreateRaid("MC Thursday", int(guild.clock) + 3600, "")
    guild.run(2)
    bob.ns.SignUp(ev.id, "accept", "healer")
    guild["Cara"].ns.SignUp(ev.id, "accept", "dps")
    saved(bob, ("Molten Core", 4411, WEEK, 10, 7, 409))
    guild.run(3)
    out, r = alice.ns.SavedSignups(ev.id)
    assert r["key"] == "mc"
    assert [(s["name"], s["done"]) for s in lst(out)] == [("Bob", 7)]
    assert alice.ns.SavedSignups(alice.ns.CreateRaid("Fishing night", int(guild.clock) + 3600, "").id) is None
