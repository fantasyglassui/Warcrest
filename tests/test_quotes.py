"""The guild quotes wall: officers pin guild chat lines; Home shows one a day."""
from harness import Guild
from render import Renderer
from test_render import walk_text

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def texts(c):
    rd = Renderer(c)
    return "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, c.lua.eval("WarcrestPanel")))


def test_officers_pin_guild_chat_lines_and_everyone_sees_them():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    # Guild chat, as the game's chat event brings it (links and colours dropped).
    alice.fire("CHAT_MSG_GUILD", "I pulled |cffff0000|Hitem:1:|h[Onyxia]|h|r by accident", "Bob-Realm")
    alice.fire("CHAT_MSG_GUILD", "gg", "Cara-Realm")
    alice.run('SlashCmdList.WARCREST("quote")')
    lines = alice.said()
    assert any("1. Cara: gg" in x for x in lines) and any("2. Bob: I pulled Onyxia by accident" in x for x in lines)
    alice.run('SlashCmdList.WARCREST("quote 2")')
    guild.run(3)
    q = list(cara.ns.Quotes().values())
    assert len(q) == 1 and (q[0].who, q[0].text) == ("Bob", "I pulled Onyxia by accident")
    assert not alice.ns.PinQuote("Bob", "I pulled Onyxia by accident")    # once only
    # Members can't pin.
    assert not bob.ns.PinQuote("Alice", "hi")
    assert bob.said("Only officers")
    # Home shows it on the poll card while no poll is open.
    cara.ns.db.welcomed = True
    cara.ns.OpenPanel("home")
    cara.ns.RefreshPanel()
    t = texts(cara)
    assert "I pulled Onyxia by accident" in t and "- Bob" in t
    # A typed quote, then taking one down.
    alice.run('SlashCmdList.WARCREST("quote Cara: Never again.")')
    guild.run(3)
    assert len(list(cara.ns.Quotes().values())) == 2
    alice.run('SlashCmdList.WARCREST("unquote 2")')
    guild.run(3)
    q = list(cara.ns.Quotes().values())
    assert len(q) == 1 and q[0].who == "Cara"
    for c in (alice, bob, cara):
        assert not c.errors()


def test_quote_of_the_day_changes_daily():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.PinQuote("Bob", "one")
    guild.run(1)
    alice.ns.PinQuote("Cara", "two")
    guild.run(1)
    now = int(guild.clock)
    a = alice.ns.QuoteOfTheDay(now).text
    b = alice.ns.QuoteOfTheDay(now + 86400).text
    assert {a, b} == {"one", "two"}
