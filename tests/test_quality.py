"""Keybindings, the status-bar feed and resting the PvP scans in dungeons."""
from harness import Guild


def test_signup_key_signs_up_for_the_next_raid():
    guild = Guild([("Gm", 0), ("Alice", 1)])
    gm, alice = guild["Gm"], guild["Alice"]
    gm.ns.CreateRaid("Molten Core", gm.lua.eval("time()") + 86400, "")
    guild.run(3)
    raid = alice.ns.RaidEvents()[1]
    assert alice.lua.eval("Warcrest_SignUpNext()")
    assert alice.ns.MySignup(raid.id).status == "accept"
    assert not alice.lua.eval("Warcrest_SignUpNext()")   # nothing left to sign up for
    assert alice.errors() == []


def test_bid_key_without_an_auction_just_says_so():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.lua.eval("Warcrest_Bid()")
    alice.lua.eval("Warcrest_RaidCheck()")
    assert alice.errors() == []


def test_status_bar_feed_shows_next_raid_and_dkp():
    guild = Guild([("Gm", 0), ("Alice", 1)])
    gm, alice = guild["Gm"], guild["Alice"]
    gm.ns.CreateRaid("Onyxia", gm.lua.eval("time()") + 86400, "")
    guild.run(3)
    assert "Onyxia" in alice.ns.BrokerText()
    assert "DKP" in alice.ns.BrokerText()


def test_pvp_scans_rest_in_dungeons():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.run('inInstance, instanceType = true, "raid"')
    guild.run(2)
    assert alice.ns.InPvEInstance()
    alice.run('inInstance, instanceType = false, "none"')
    guild.run(2)
    assert not alice.ns.InPvEInstance()
