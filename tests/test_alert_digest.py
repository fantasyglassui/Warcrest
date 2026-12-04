"""Alert digest: quick kills share one banner that counts up."""
from harness import Guild


def banners(c):
    return list(c.ns.ShownBanners().values())


def test_quick_kills_count_up_in_one_banner():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    for i in range(5):
        bob.ns.Notify("Alice killed Grak%d in Duskwood" % i, None, None, False, "kill")
        guild.run(2)
    shown = banners(bob)
    assert len(shown) == 1
    assert shown[0].count == 5
    assert "×5" in shown[0].kicker.GetText(shown[0].kicker)
    assert "Grak4" in shown[0].text.GetText(shown[0].text)
    bob.ns.Notify("Bob was killed by Grak in Duskwood", None, None, False, "death")
    assert len(banners(bob)) == 2                  # another kind: its own banner
    assert len(bob.said()) >= 6                    # every alert still goes to chat


def test_a_lull_starts_a_new_banner_and_it_can_be_turned_off():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    bob.ns.Notify("Kill one", None, None, False, "kill")
    guild.run(25)
    bob.ns.Notify("Kill two", None, None, False, "kill")
    assert banners(bob)[0].count == 1
    bob.ns.db.alertDigest = False
    bob.ns.Notify("Kill three", None, None, False, "kill")
    assert len(banners(bob)) == 2
