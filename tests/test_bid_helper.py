"""The bidding helper: past prices, a suggested bid, and keep outbidding up to a maximum."""
from test_dkp import raid_night, names, bal, LEGS, CHEST


def test_keep_outbidding_up_to_a_maximum():
    guild = raid_night()
    a = guild["Alice"].ns
    a.AwardDKP(names(guild["Alice"], "Bob", "Cara"), 40, "Bonus")
    guild.run(3)
    a.StartAuction(LEGS, 5, 30)
    guild.run(2)
    bob, cara = guild["Bob"], guild["Cara"]
    assert bob.ns.BidUpTo(20)
    guild.run(2)
    assert bob.ns.auction.high == 5 and bob.ns.auction.leader == "Bob"   # only what it takes
    cara.ns.PlaceBid(12)
    guild.run(3)
    assert bob.ns.auction.high == 13 and bob.ns.auction.leader == "Bob"
    cara.ns.PlaceBid(20)
    guild.run(3)
    assert bob.ns.auction.leader == "Cara" and bob.ns.auction.high == 20   # never past 20
    assert any("outbid past 20" in l for l in bob.said())
    bob.ns.ShowAuctionWindow()
    assert bob.errors() == [] and cara.errors() == []


def test_past_prices_and_suggestion():
    guild = raid_night()
    a = guild["Alice"].ns
    a.AwardDKP(names(guild["Alice"], "Bob", "Cara"), 40, "Bonus")
    guild.run(3)
    a.StartAuction(CHEST, 5, 15)
    guild.run(2)
    guild["Cara"].ns.PlaceBid(18)
    guild.run(20)
    a.StartAuction(CHEST, 5, 15)
    guild.run(2)
    bob = guild["Bob"]
    past = bob.ns.PastPrices(CHEST)
    assert past.last == 18 and past.count == 1
    assert bob.ns.SuggestedBid(bob.ns.auction) == 18
    assert "Went for 18" in bob.ns.BidHelpText(bob.ns.auction)
    bob.ns.ShowAuctionWindow()
    assert bob.errors() == []
