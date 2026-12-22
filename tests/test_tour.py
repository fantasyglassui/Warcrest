"""6.0: the tour over the real window, the "?" on each page, and Help's new buttons."""
from harness import Guild

MEMBERS = [("Alice", 1), ("Bob", 3)]


def ready():
    guild = Guild(MEMBERS, raid=["Alice", "Bob"])
    for c in guild.clients.values():
        c.ns.db.welcomed = True
        c.login()
    guild.run(15)
    return guild


def test_new_installs_do_not_get_the_tour_but_5x_players_do_once():
    guild = ready()
    bob = guild["Bob"]
    assert not bob.ns.TourDue()                 # a brand-new install gets Getting started instead
    bob.ns.db.tour60 = None                     # someone coming from 5.x
    bob.ns.OpenPanel("kills")
    panel = bob.lua.eval("WarcrestPanel")
    panel.GetScript(panel, "OnShow")(panel)     # (the stand-in game doesn't run OnShow by itself)
    guild.run(1)
    assert bob.ns.TourStepShowing() == 1
    assert bob.ns.PanelSection() == ("home", "home")
    bob.ns.TourNext()
    assert bob.ns.TourStepShowing() == 2 and bob.ns.PanelSection()[0] == "raids"
    bob.ns.EndTour()
    assert bob.ns.TourStepShowing() is None and not bob.ns.TourDue()
    panel.Hide(panel)
    bob.ns.OpenPanel("kills")
    panel.GetScript(panel, "OnShow")(panel)
    guild.run(1)
    assert bob.ns.TourStepShowing() is None     # once only
    assert bob.errors() == []


def test_the_tour_skips_officers_for_members_and_ends_on_search():
    guild = ready()
    bob, alice = guild["Bob"], guild["Alice"]
    bob.ns.StartTour()
    steps = 0
    while bob.ns.TourStepShowing():
        steps += 1
        bob.ns.TourNext()
    assert steps == 6                            # Home, Raids, Guild, PvP, My Character, Search
    alice.ns.StartTour()
    steps = 0
    while alice.ns.TourStepShowing():
        steps += 1
        alice.ns.TourNext()
    assert steps == 7                            # and Officers
    bob.run('SlashCmdList.WARCREST("tour")')
    assert bob.ns.TourStepShowing() == 1
    assert bob.errors() == [] and alice.errors() == []


def test_the_question_mark_opens_help_on_this_page():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("wishlist")
    panel = bob.lua.eval("WarcrestPanel")
    panel.pageHelp.GetScript(panel.pageHelp, "OnClick")(panel.pageHelp)
    help_win = bob.lua.eval("WarcrestHelp")
    assert help_win.IsShown(help_win)
    assert help_win.heading.GetText(help_win.heading) == "Wishlists"
    assert bob.errors() == []
