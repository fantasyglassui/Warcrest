"""Loot wishlists: shared between guildmates, Need before Want, won items drop off."""
from harness import Guild
from test_dkp import LEGS, CHEST, MEMBERS, RAID, raid_night


def ids(rows):
    return [r.id for r in rows.values()]


def test_wishes_are_shared_and_sorted():
    guild = Guild(MEMBERS)
    guild["Bob"].ns.WishlistAdd(LEGS, "want")
    guild["Cara"].ns.WishlistAdd(LEGS, "need")
    guild["Cara"].ns.WishlistAdd(CHEST, "want")
    guild.run(3)
    dan = guild["Dan"].ns
    rows = list(dan.GuildWishlist().values())
    assert [r.name for r in rows] == ["Stormrage Legguards", "Plate Chest"]
    legs = rows[0]
    assert (legs.need, legs.want) == (1, 1)
    assert [w.name for w in legs.wishers.values()] == ["Cara", "Bob"]   # Need first
    assert [w.name for w in dan.WishersFor(LEGS).values()] == ["Cara", "Bob"]


def test_change_and_remove():
    guild = Guild(MEMBERS)
    bob = guild["Bob"].ns
    bob.WishlistAdd(LEGS, "want")
    guild.run(1)
    guild.jump(5)
    bob.WishlistAdd(LEGS, "need")
    guild.run(2)
    assert [w.prio for w in guild["Dan"].ns.Wishes("Bob").values()] == ["need"]
    guild.jump(5)
    bob.WishlistRemove("2")
    guild.run(2)
    assert len(guild["Dan"].ns.Wishes("Bob")) == 0


def test_nobody_can_wish_in_someone_elses_name():
    guild = Guild(MEMBERS)
    bob = guild["Bob"]
    # Bob passes along a wish claiming to be Cara's.
    bob.lua.globals().fake = bob.ns
    bob.run('fake.Send("X", "Cara:1:9", tostring(GetServerTime()), "Cara", "WL", "2", "Stormrage Legguards", "need")')
    guild.run(2)
    assert len(guild["Dan"].ns.Wishes("Cara")) == 0


def test_won_items_leave_the_wishers_but_stay_on_your_list():
    guild = raid_night()
    guild["Bob"].ns.WishlistAdd(LEGS, "need")
    guild["Cara"].ns.WishlistAdd(LEGS, "want")
    guild.run(3)
    guild.jump(10)
    a = guild["Alice"].ns
    a.StartAuction(LEGS, 5, 20)
    guild.run(2)
    assert guild["Bob"].said("on your wishlist")
    assert guild["Alice"].said("On wishlists: Bob (Need")
    guild["Bob"].ns.PlaceBid(8)
    guild.run(25)
    dan = guild["Dan"].ns
    assert [w.name for w in dan.WishersFor(LEGS).values()] == ["Cara"]
    mine = list(guild["Bob"].ns.Wishes("Bob").values())
    assert mine[0].won
    # Bob can hide what he's won.
    guild["Bob"].ns.WishlistAdd(CHEST, "want")
    guild.run(2)
    assert len(list(guild["Bob"].ns.MyWishlistShown().values())) == 2
    guild["Bob"].ns.db.wishHideWon = True
    assert [w.name for w in guild["Bob"].ns.MyWishlistShown().values()] == ["Plate Chest"]
    guild["Bob"].ns.OpenPanel("wishlist")
    guild["Bob"].ns.RefreshPanel()
    assert not guild["Bob"].errors() and not guild["Alice"].errors()


def test_wishers_by_attendance():
    guild = raid_night()            # Alice, Bob and Cara attend
    guild["Dan"].ns.WishlistAdd(LEGS, "need")
    guild["Bob"].ns.WishlistAdd(LEGS, "need")
    guild["Cara"].ns.WishlistAdd(LEGS, "want")
    guild.run(3)
    gm = guild["Gm"].ns
    rows = list(gm.WishersByAttendance(gm.WishersFor(LEGS)).values())
    assert [(r.w.name, r.att) for r in rows] == [("Bob", 1), ("Dan", 0), ("Cara", 1)]


def test_wishlist_line_on_item_tooltips():
    guild = Guild(MEMBERS)
    guild["Bob"].ns.WishlistAdd(LEGS, "want")
    guild["Cara"].ns.WishlistAdd(LEGS, "need")
    guild.run(3)
    dan = guild["Dan"]
    line = dan.ns.WishTooltipLine(LEGS)
    assert "Guild wishlist: Cara (Need), Bob" in line
    assert dan.ns.WishTooltipLine(CHEST) is None
    dan.run('SlashCmdList.WARCREST("wishtips")')
    assert dan.ns.WishTooltipLine(LEGS) is None
    assert not dan.errors()
