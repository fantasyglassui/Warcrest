"""The shopping list: what you're short of for the next raid, counted in your
bags, and which guild crafter makes it."""
from harness import Guild
from render import Renderer
from test_crafters import open_window
from test_render import walk_text

M = [("Alice", 1, "PRIEST"), ("Bob", 3, "WARRIOR"), ("Cara", 3, "MAGE")]

ALCHEMY = ('{ name = "Alchemy", rank = 300, max = 300, recipes = {'
           '{ "Major Mana Potion", "optimal", "|cffffffff|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r" },'
           '{ "Greater Fire Protection Potion", "optimal", "|cffffffff|Hitem:13457::::::::60:::::|h[Greater Fire Protection Potion]|h|r" } } }')


def names(lst):
    return [it.name for it in lst.values()]


def test_short_of_by_role_raid_and_bags():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    open_window(bob, "tradeSkill = " + ALCHEMY, "TRADE_SKILL_SHOW")
    guild.run(35)
    alice.run("playerClass = 'PRIEST'; itemCounts[13444] = 2")
    healer = alice.ns.ShoppingList("Molten Core", "healer")
    assert names(healer) == ["Greater Fire Protection Potion", "Major Mana Potion", "Mageblood Potion"]
    mana = healer[2]
    assert mana.have == 2 and mana.want == 5 and list(mana.crafters.values()) == ["Bob"]
    assert alice.ns.ShoppingLine(mana) == "Major Mana Potion: 2 of 5  ·  Bob makes it"
    # Enough in the bags: off the list. Fire protection is for Molten Core only.
    alice.run("itemCounts[13444] = 5")
    assert names(alice.ns.ShoppingList("Zul'Gurub", "healer")) == ["Mageblood Potion"]
    # DPS: casters and melee are told different things; tanks get the raid's tank needs.
    assert "Greater Arcane Elixir" in names(cara.ns.ShoppingList("Some raid", "dps", "MAGE"))
    assert "Elixir of the Mongoose" in names(cara.ns.ShoppingList("Some raid", "dps", "ROGUE"))
    assert names(bob.ns.ShoppingList("Onyxia", "tank"))[0] == "Greater Fire Protection Potion"
    assert "Greater Fire Protection Potion" not in names(bob.ns.ShoppingList("Onyxia", "dps", "ROGUE"))


def test_home_and_slash_command():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.db.welcomed = True
    alice.run('SlashCmdList.WARCREST("bring")')
    assert alice.said("No raid is scheduled")
    ev = alice.ns.CreateRaid("Molten Core", int(guild.clock) + 3600, "")
    guild.run(2)
    alice.ns.SignUp(ev.id, "accept", "healer")
    guild.run(2)
    alice.ns.OpenPanel("home")
    alice.ns.RefreshPanel()
    rd = Renderer(alice)
    texts = "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, alice.lua.eval("WarcrestPanel")))
    assert "3 missing" in texts and "Bring:" in texts
    alice.run("resistances[2] = 87")
    alice.run('SlashCmdList.WARCREST("bring")')
    lines = alice.said()
    assert any("Your fire resistance: 87" in x for x in lines)
    assert any("short of for Molten Core" in x for x in lines)
    assert any("Major Mana Potion: 0 of 5" in x for x in lines)
    for n in (13457, 13444, 20007):
        alice.run("itemCounts[%d] = 9" % n)
    alice.run('SlashCmdList.WARCREST("bring")')
    assert alice.said("You have everything on the list for Molten Core")
    assert not alice.errors()


def test_own_resistance_for_raids_that_need_it():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.run("resistances[4] = 120")
    assert tuple(alice.ns.MyRaidResistance("Naxxramas")) == (120, "frost")
    assert alice.ns.MyRaidResistance("Zul'Gurub") is None


def test_profession_gaps_on_crafters():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    assert len(list(alice.ns.ProfessionGaps().values())) == 0      # nothing shared yet: nothing to say
    open_window(bob, "tradeSkill = " + ALCHEMY, "TRADE_SKILL_SHOW")
    guild.run(35)
    gaps = [g.name for g in alice.ns.ProfessionGaps().values()]
    assert "Flask of the Titans" in gaps and "Major Mana Potion" not in gaps
    assert "Greater Fire Protection Potion" not in gaps
    alice.ns.ShowCrafters()
    assert not alice.errors()


def test_home_says_when_youre_not_attuned():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.db.welcomed = True
    alice.ns.CreateRaid("Molten Core", int(guild.clock) + 3600, "")
    guild.run(2)
    assert alice.ns.HaveAttunement("mc") is False
    alice.ns.OpenPanel("home")
    alice.ns.RefreshPanel()
    rd = Renderer(alice)
    texts = "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, alice.lua.eval("WarcrestPanel")))
    assert "you're not attuned for MC" in texts
    alice.run("questsDone[7848] = true")
    assert alice.ns.HaveAttunement("mc") is True
    alice.ns.RefreshPanel()
    texts = "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, alice.lua.eval("WarcrestPanel")))
    assert "not attuned" not in texts
    assert not alice.errors()
