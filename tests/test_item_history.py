"""Loot history per item, and what an item last went for (shown on the wishlist)."""
from harness import Guild
from test_dkp import LEGS, CHEST, MEMBERS


def won(guild, who, link, amount, extra=""):
    alice = guild["Alice"]
    if amount:
        alice.ns.AwardDKP(alice.table([who]), -amount, "Won " + link + extra)
    else:   # a free roll costs nothing (as the auction records it)
        alice.ns.LedgerAdd("DK", alice.lua.table_from({"amount": 0, "names": who, "reason": "Won " + link + extra}))
    guild.run(2)
    guild.jump(60)


def test_every_win_of_an_item_and_its_last_price():
    guild = Guild(MEMBERS)
    won(guild, "Bob", LEGS, 40)
    won(guild, "Cara", CHEST, 25)
    won(guild, "Dan", LEGS, 0, " (free roll)")
    won(guild, "Cara", LEGS, 55)
    dan = guild["Dan"].ns
    wins = dan.ItemLootHistory(LEGS)
    assert [wins[i].winner for i in range(1, len(wins) + 1)] == ["Cara", "Dan", "Bob"]   # newest first
    assert dan.ItemLootHistory("2")[1].winner == "Cara"                                   # by item ID too
    price, _, who = dan.LastPrice(LEGS)
    assert (price, who) == (55, "Cara")
    assert dan.LastPrice("|Hitem:99|h[Nothing]|h") is None


def test_free_rolls_are_not_a_price():
    guild = Guild(MEMBERS)
    won(guild, "Dan", CHEST, 0, " (free roll)")
    assert guild["Bob"].ns.LastPrice(CHEST) is None


def test_tooltip_lists_wins_and_wishers():
    guild = Guild(MEMBERS)
    won(guild, "Bob", LEGS, 40)
    guild["Cara"].ns.WishlistAdd(LEGS, "need")
    guild.run(3)
    me = guild["Dan"]
    lines = me.lua.eval("""function(ns, link)
      local out = {}
      local tip = { AddLine = function(_, t) out[#out + 1] = t end,
                    AddDoubleLine = function(_, a, b) out[#out + 1] = a .. " | " .. b end }
      ns.AddItemHistoryLines(tip, link)
      return table.concat(out, "\\n")
    end""")(me.ns, LEGS)
    assert "Won once this season:" in lines
    assert "Bob | 40 DKP" in lines
    assert "Still on the wishlist of:" in lines and "Cara (Need)" in lines


def test_loot_and_wishlist_pages_draw():
    guild = Guild(MEMBERS)
    won(guild, "Bob", LEGS, 40)
    guild["Cara"].ns.WishlistAdd(LEGS, "need")
    guild.run(3)
    me = guild["Dan"]
    me.ns.OpenPanel("dkp", "loot")
    me.ns.OpenPanel("wishlist")
    me.ns.RefreshPanel()
    assert me.errors() == []
