"""The bank needs, material requests, and who makes it: on lists and tooltips."""
from harness import Guild
from test_bank import M, setup_bank, open_bank, lst

RUNECLOTH = "|cffffffff|Hitem:14047::::::::60:::::::|h[Runecloth]|h|r"
ARCANITE = "|cffffffff|Hitem:12360::::::::60:::::::|h[Arcanite Bar]|h|r"


def test_bank_needs_count_what_the_bank_holds():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    setup_bank(alice)
    setup_bank(bob)
    open_bank(guild, alice)
    open_bank(guild, bob)                     # Mats is for everyone now
    assert alice.ns.SetBankNeed(RUNECLOTH, 100)
    assert not bob.ns.SetBankNeed(RUNECLOTH, 5)   # members can't
    guild.run(3)
    need = lst(cara.ns.BankNeeds())[0]
    assert need["want"] == 100 and need["have"] == 40 and need["missing"] == 60
    lines = lst(cara.ns.ItemAskLines(RUNECLOTH))
    assert any("Guild bank wants this: 60 more" in l for l in lines)
    alice.ns.SetBankNeed(RUNECLOTH, 0)
    guild.run(3)
    assert lst(cara.ns.BankNeeds()) == []
    for c in guild.clients.values():
        assert c.errors() == []


def test_material_requests_and_offers():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    assert bob.ns.AskForMaterials(ARCANITE, 5, "for my Arcanite Reaper")
    guild.run(3)
    asks = lst(cara.ns.MaterialAsks())
    assert asks[0]["by"] == "Bob" and asks[0]["n"] == 5 and asks[0]["note"] == "for my Arcanite Reaper"
    assert any("Bob is asking for 5 of these" in l for l in lst(cara.ns.ItemAskLines(ARCANITE)))
    assert not any("asking" in l for l in lst(bob.ns.ItemAskLines(ARCANITE)))   # not on your own
    cara.ns.OfferMaterials(asks[0]["ref"], 5)
    guild.run(3)
    mine = lst(bob.ns.MaterialAsks())[0]
    assert mine["offered"] == 5 and lst(mine["offers"])[0]["name"] == "Cara"
    bob.ns.CloseMaterialAsk(mine["ref"])
    guild.run(3)
    assert lst(cara.ns.MaterialAsks()) == []


def test_who_makes_it_on_the_tooltip():
    guild = Guild(M)
    cara = guild["Cara"]
    cara.run('WarcrestDB.crafters["bob"] = { name = "Bob", profs = { Blacksmithing = { rank = 300, max = 300, v = time(), ids = { "12360" } } } }')
    lines = lst(cara.ns.ItemAskLines(ARCANITE))
    assert any("Guild crafters: " in l and "Bob" in l for l in lines)


def test_views_open():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.OpenPanel("bank", "needs")
    alice.ns.OpenPanel("crafters", "materials")
    alice.ns.RefreshPanel()
    assert alice.errors() == []
