"""Giant Slayer: a killing blow on an enemy whose level shows as ?? to you.
Reports of the same kill from higher-level guildmates (who see the real
level) used to replace the ?? and lose it."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def report(guild, who, victim, level, gap):
    t = int(guild.clock)
    text = "K^kill_world^%s^Stranglethorn Vale^%d^%.1f^%s^1^Bloodfang^" % (victim, t, gap, level)
    for c in guild.clients.values():
        c.ns.HandleAddonMessage("TheImperium", text, "GUILD", who + "-Realm")


def skulls(c, name):
    return len(list(c.ns.StatTimes(name, "skull").values()))


def test_a_higher_level_helper_does_not_take_the_skull_away():
    guild = Guild(M)
    report(guild, "Bob", "Grim", -1, 0.5)     # Bob saw ?? and landed the killing blow
    report(guild, "Cara", "Grim", 60, 2.0)    # Cara, level 60, saw 60
    guild.run(10)
    alice = guild["Alice"]
    k = alice.ns.db.killLog[1]
    assert alice.ns.KillingBlow(k) == "Bob"
    assert skulls(alice, "Bob") == 1 and skulls(alice, "Cara") == 0
    assert k.level == 60                      # the real level is still kept (for grey kills)


def test_the_order_of_reports_does_not_matter():
    guild = Guild(M)
    report(guild, "Cara", "Grim", 60, 2.0)
    report(guild, "Bob", "Grim", -1, 0.5)
    guild.run(10)
    assert skulls(guild["Alice"], "Bob") == 1


def test_seeing_the_real_level_yourself_is_not_a_giant_slayer():
    guild = Guild(M)
    report(guild, "Cara", "Grim", 60, 0.5)    # Cara landed it and saw 60
    report(guild, "Bob", "Grim", -1, 2.0)     # Bob only helped
    guild.run(10)
    assert skulls(guild["Alice"], "Cara") == 0 and skulls(guild["Alice"], "Bob") == 0


def test_a_solo_kill_and_the_skull_survive_the_kill_log_sync():
    guild = Guild(M)
    report(guild, "Bob", "Grim", -1, 0.5)
    report(guild, "Cara", "Grim", 60, 2.0)
    guild.run(10)
    alice, bob = guild["Alice"], guild["Bob"]
    # A guildmate who missed it gets the kill from Bob's log.
    alice.lua.eval("wipe")(alice.ns.db.killLog)
    bob.ns.SyncKills()
    guild.run(60)
    alice.ns.SyncKills()
    guild.run(60)
    assert len(list(alice.ns.db.killLog.values())) == 1
    assert skulls(alice, "Bob") == 1
