"""The guild's setup reaches the Guild Master (and anyone) who doesn't have it
yet, and isn't lost when one of your characters is in another guild."""
from harness import Guild

M = [("Gwen", 0), ("Alice", 1), ("Cara", 2), ("Dan", 3)]


def push(c, **changes):
    types = c.lua.table_from({})
    for k, v in c.ns.cfg.types.items():
        types[k] = v
    cfg = {"enabled": True, "types": types, "officerRank": c.ns.cfg.officerRank}
    cfg.update(changes)
    return c.ns.PushConfig(c.lua.table_from(cfg))


def forget(c):
    """A fresh install (another computer, or the settings were lost)."""
    c.run("WarcrestDB.cfg, WarcrestDB.cfgGuild, WarcrestDB.cfgByGuild = nil, nil, nil")
    c.fire("PLAYER_GUILD_UPDATE", "player")


def test_guild_master_on_a_fresh_install_gets_the_setup_from_an_officer():
    guild = Guild(M)
    assert push(guild["Gwen"], officerRank=2)
    guild.run(3)
    assert guild["Alice"].ns.cfg.officerRank == 2
    gwen = guild["Gwen"]
    forget(gwen)
    assert gwen.ns.cfg.stamp == 0
    gwen.ns.Send("R")
    guild.run(8)
    assert gwen.ns.cfg.stamp > 0
    assert gwen.ns.cfg.officerRank == 2


def test_a_member_on_a_fresh_install_gets_it_while_the_guild_master_is_away():
    guild = Guild(M)
    assert push(guild["Gwen"], officerRank=2)
    guild.run(3)
    guild.set_online("Gwen", False)
    dan = guild["Dan"]
    forget(dan)
    dan.ns.Send("R")
    guild.run(8)
    assert dan.ns.cfg.officerRank == 2 and dan.ns.cfg.stamp > 0


def test_an_officer_still_cant_change_officer_ranks_for_those_who_have_the_setup():
    guild = Guild(M)
    assert push(guild["Gwen"], officerRank=1)
    guild.run(3)
    alice, dan = guild["Alice"], guild["Dan"]
    stamp = dan.ns.cfg.stamp
    alice.ns.cfg.officerRank = 3                 # a tampered client
    alice.ns.cfg.stamp = stamp + 100
    alice.ns.Send("C8", stamp + 100, "1", "", 3, "Alice", "")
    guild.run(3)
    assert dan.ns.cfg.officerRank == 1


def test_an_alt_in_another_guild_doesnt_wipe_the_setup():
    guild = Guild(M)
    assert push(guild["Gwen"], officerRank=2)
    guild.run(3)
    dan = guild["Dan"]
    stamp = dan.ns.cfg.stamp
    dan.run('GUILD_NAME = "Bank Alts"')
    dan.fire("PLAYER_GUILD_UPDATE", "player")
    assert dan.ns.cfg.stamp == 0                 # the other guild has its own settings
    dan.run('GUILD_NAME = nil')
    dan.fire("PLAYER_GUILD_UPDATE", "player")
    assert dan.ns.cfg.stamp == stamp and dan.ns.cfg.officerRank == 2
