"""Level-up alerts: quieter for alts of guildmates already at max level."""
from harness import Guild

M = [("Alice", 1, "WARRIOR", 60), ("Bob", 3, "MAGE", 60), ("Bobalt", 3, "ROGUE", 25), ("Newbie", 3, "PRIEST", 29)]


def test_alts_of_max_level_mains_level_quietly():
    guild = Guild(M)
    alice = guild["Alice"]
    guild["Bobalt"].ns.RequestAltLink("Bob")
    guild.run(3)
    guild["Bob"].ns.ConfirmAlt("Bobalt")
    guild.run(3)
    assert alice.ns.IsAltOfMaxLevel("Bobalt") and not alice.ns.IsAltOfMaxLevel("Newbie")
    alice.ns.cfg.types.level_all = True
    alice.ns.db.show.level_all = True
    alice.said()
    alice.ns.ShowLevel("Newbie", 30)
    assert alice.said("Newbie reached level 30")
    alice.ns.ShowLevel("Bobalt", 26)
    assert not alice.said("Bobalt")
    alice.ns.ShowLevel("Bobalt", 60)                  # max level is still news
    assert alice.said("Bobalt Really Did it")
