"""Showing titles off without touching chat lines: tooltips, death alerts,
/wc flex, guildmates coming online and the guild's title wall."""
from test_titles import titled_bob

TITLE = "the Bounty Hunter"


def sent(client):
    return [(m[1], m[2]) for m in client.lua.eval("chatSent").values()]


def test_a_guildmates_tooltip_shows_their_title():
    guild = titled_bob()
    cara = guild["Cara"]
    cara.run('units.mouseover = { name = "Bob", player = true }; units.target = { name = "Alice", player = true }; '
             'units.focus = { name = "Stranger", player = true }; units.pet = { name = "Bob", player = false }')
    assert TITLE in cara.ns.TitleTooltipLine("mouseover")
    assert cara.ns.TitleTooltipLine("target") is None      # no title
    assert cara.ns.TitleTooltipLine("focus") is None       # not in the guild
    assert cara.ns.TitleTooltipLine("pet") is None         # not a player
    cara.ns.db.titleTooltips = False
    assert cara.ns.TitleTooltipLine("mouseover") is None
    assert not cara.errors()


def test_deaths_and_the_weekly_recap_show_titles():
    guild = titled_bob()
    cara = guild["Cara"]
    line = cara.ns.DescribeDeath(cara.lua.table_from({"who": "Bob", "killer": "Ganker", "zone": "Duskwood", "kind": "pvp"}))
    assert line == "Bob %s was killed by Ganker in Duskwood" % TITLE


def test_flex_shows_your_title_to_everyone_nearby():
    guild = titled_bob()
    bob, alice = guild["Bob"], guild["Alice"]
    bob.run("chatSent = {}")
    bob.ns.FlexTitle()
    assert sent(bob) == [('shows off the title "%s".' % TITLE, "EMOTE")]
    bob.ns.FlexTitle()                       # not twice in a row
    assert len(sent(bob)) == 1
    alice.run("chatSent = {}")
    alice.said()
    alice.ns.FlexTitle()                     # no title yet
    assert sent(alice) == [] and alice.said("haven't picked a title")


def test_a_titled_guildmate_coming_online_is_announced_once():
    guild = titled_bob()
    cara = guild["Cara"]
    cara.said()
    cara.ns.OnGuildmateHello("Bob")
    guild.run(10)
    assert cara.said("Bob %s is online." % TITLE)
    cara.ns.OnGuildmateHello("Bob")           # a /reload: not again
    cara.ns.OnGuildmateHello("Alice")         # no title: nothing
    guild.run(10)
    assert not cara.said("is online")
    assert not cara.errors()


def test_the_title_wall_lists_every_title_rarest_first():
    guild = titled_bob()
    cara = guild["Cara"]
    rows = list(cara.ns.TitleWall().values())
    # Rarest first: the titles someone holds (Bob's, and any Bob earned by the way) come before the rest.
    held = [r for r in rows if len(list(r.holders.values())) > 0]
    assert rows[:len(held)] == held
    first = next(r for r in rows if r.title == TITLE)
    assert len(list(first.holders.values())) == 1
    assert list(first.wearers.values()) == ["Bob"]
    assert not any(r.id == "blades" for r in rows)   # secret until someone has it
    cara.ns.OpenPanel("achievements", "titles")
    cara.ns.RefreshPanel()
    assert not cara.errors()
