"""6.0 Home: answering a raid from its card, Needs you, Customize, raid night
mode, and the My Character overview."""
from harness import Guild
from render import Renderer
from test_render import walk_text

MEMBERS = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def ready():
    guild = Guild(MEMBERS, raid=["Alice", "Bob"])
    for c in guild.clients.values():
        c.ns.db.welcomed = True
        c.login()
    guild.run(15)
    return guild


def texts(c):
    rd = Renderer(c)
    return "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, c.lua.eval("WarcrestPanel")))


def raid_card(c):
    return c.ns.UI.HomeCards.raid


def test_answer_the_next_raid_from_home():
    guild = ready()
    alice, bob = guild["Alice"], guild["Bob"]
    ev = alice.ns.CreateRaid("Molten Core", alice.lua.eval("time()") + 86400, "")
    guild.run(3)
    bob.ns.OpenPanel("home")
    card = raid_card(bob)
    answers = list(card.answers.values())
    assert [b.status for b in answers] == ["accept", "tentative", "decline"]
    assert all(b.IsShown(b) for b in answers) and not card.open.IsShown(card.open)
    answers[2].GetScript(answers[2], "OnClick")(answers[2])
    guild.run(3)
    assert bob.ns.MySignup(ev.id).status == "decline"
    by_key = alice.ns.Signups(ev.id)[1]
    assert by_key[alice.ns.Key("Bob")].status == "decline"   # the guild sees it
    assert answers[2].style == "primary"                     # your answer is the gold one
    assert bob.errors() == []


def test_needs_you_lists_what_is_waiting():
    guild = ready()
    alice, bob = guild["Alice"], guild["Bob"]
    t = alice.lua.eval("time()")
    alice.ns.CreateRaid("Onyxia", t + 2 * 86400, "")
    alice.ns.CreateRaid("Far away", t + 20 * 86400, "")      # more than a week away: not yet
    guild.run(3)
    kinds = [i.kind for i in bob.ns.NeedsYou().values()]
    titles = [i.title for i in bob.ns.NeedsYou().values()]
    assert kinds == ["raid"] and titles == ["Onyxia"]
    bob.ns.OpenPanel("home")
    assert "NEEDS YOU" in texts(bob).upper() and "Onyxia" in texts(bob)
    # Answering from the row takes it off the list.
    row = bob.ns.UI.HomeCards.poll.needs[1]
    row.go.GetScript(row.go, "OnClick")(row.go)
    guild.run(3)
    assert [i.kind for i in bob.ns.NeedsYou().values()] == []
    assert bob.ns.MySignup(bob.ns.RaidEvents()[1].id).status == "accept"
    assert bob.errors() == []


def test_customize_hides_cards_and_the_rest_fill_in():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("home")
    P = bob.ns.UI.HomeCards
    wide = P.raid.GetWidth(P.raid)
    bob.ns.db.homeHidden = bob.lua.table_from({"dkp": True, "pvp": True})
    bob.ns.RefreshPanel()
    assert not P.dkp.IsShown(P.dkp) and not P.pvp.IsShown(P.pvp)
    assert P.raid.GetWidth(P.raid) > wide                          # the raid card takes the whole row
    assert abs(P.poll.GetWidth(P.poll) - P.news.GetWidth(P.news)) <= 2
    assert bob.errors() == []


def test_raid_night_mode_shows_tonight():
    guild = ready()
    alice = guild["Alice"]
    alice.ns.StartRaidSession(None, "Molten Core")
    guild.run(3)
    alice.ns.OpenPanel("home")
    assert alice.ns.TonightSummary().title == "Molten Core"
    assert "TONIGHT" in texts(alice).upper() and "Bosses down" in texts(alice)
    alice.ns.EndRaidSession()
    guild.run(3)
    alice.ns.RefreshPanel()
    assert "PVP THIS WEEK" in texts(alice).upper()
    assert alice.errors() == []


def test_my_character_overview():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("me")
    assert bob.ns.PanelSection() == ("me", "me")
    t = texts(bob)
    assert "Your characters" in t and "Almost there" in t and "Bob" in t
    assert bob.errors() == []
