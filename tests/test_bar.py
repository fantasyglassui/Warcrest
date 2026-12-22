"""6.0: the Warcrest bar (off until turned on), toasts with Undo, and the alert bell."""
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


def bar(c):
    return c.ns.BarFrame()


def test_the_bar_is_off_until_turned_on():
    guild = ready()
    bob = guild["Bob"]
    assert not bob.ns.BarOn() and bar(bob) is None
    bob.ns.SetBarShown(True)
    b = bar(bob)
    assert bob.ns.BarOn() and b.IsShown(b)
    assert bob.ns.db.barOffered                              # Home stops offering it
    bob.ns.SetBarShown(False)
    assert not b.IsShown(b) and not bob.ns.BarOn()
    assert bob.errors() == []


def test_the_bar_shows_the_next_raid_and_what_needs_you():
    guild = ready()
    alice, bob = guild["Alice"], guild["Bob"]
    alice.ns.CreateRaid("Molten Core", alice.lua.eval("time()") + 86400, "")
    guild.run(3)
    bob.ns.SetBarShown(True)
    b = bar(bob)
    assert "Molten Core" in b.raid.text.GetText(b.raid.text)
    assert "online" in b.online.text.GetText(b.online.text)
    assert b.needs.text.GetText(b.needs.text) == "Needs you: 1"
    bob.ns.SignUp(bob.ns.RaidEvents()[1].id, "accept", "healer")
    guild.run(3)
    bob.ns.RefreshBar()
    assert b.needs.text.GetText(b.needs.text) == "All done"
    assert bob.errors() == []


def test_the_bar_hides_in_combat_and_comes_back():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.SetBarShown(True)
    b = bar(bob)
    bob.fire("PLAYER_REGEN_DISABLED")
    assert not b.IsShown(b)
    bob.fire("PLAYER_REGEN_ENABLED")
    assert b.IsShown(b)
    bob.ns.db.barCombat = False                               # stay up in combat
    bob.fire("PLAYER_REGEN_DISABLED")
    assert b.IsShown(b)
    assert bob.errors() == []


def test_home_offers_the_bar_once():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.db.started.dismissed = True                        # Getting started out of the way
    bob.ns.OpenPanel("home")
    P = bob.ns.UI.HomeCards
    assert P.strip.IsShown(P.strip) and P.strip.label.GetText(P.strip.label) == "New in 6.0"
    P.strip.later.GetScript(P.strip.later, "OnClick")(P.strip.later)   # No thanks
    assert bob.ns.db.barOffered and not bob.ns.BarOn()
    bob.ns.RefreshPanel()
    assert not P.strip.IsShown(P.strip) or P.strip.label.GetText(P.strip.label) != "New in 6.0"
    assert bob.errors() == []


def test_toasts_and_undo():
    guild = ready()
    alice = guild["Alice"]
    item = alice.ns.AddOfficerTask("Set up Blackwing Lair sign-ups")
    guild.run(2)
    alice.ns.OpenPanel("officerdesk")
    assert len(alice.ns.OfficerTasks()) == 1
    # Remove it from the list: gone, with a toast offering Undo.
    alice.ns.RemoveOfficerItem(item.id)
    t = alice.ns.Toast("Removed.", alice.lua.eval("function(ns, id) return function() ns.RestoreOfficerItem(id) end end")(alice.ns, item.id))
    assert len(alice.ns.OfficerTasks()) == 0
    assert t.undo.IsShown(t.undo)
    t.undo.GetScript(t.undo, "OnClick")(t.undo)
    guild.run(2)
    assert len(alice.ns.OfficerTasks()) == 1
    assert len(guild["Bob"].ns.OfficerTasks()) in (0, 1)      # members don't see the officers' desk
    # Plain toasts go by themselves; three at most.
    for i in range(5):
        alice.ns.Toast("Toast %d" % i)
    assert len(alice.ns.Toasts()) == 3
    assert alice.errors() == []


def test_the_bell_shows_a_dot_for_new_alerts():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("home")
    panel = bob.lua.eval("WarcrestPanel")
    bob.ns.TestAlert()
    guild.run(2)
    bob.ns.RefreshPanel()
    assert panel.bell.dot.IsShown(panel.bell.dot)
    panel.bell.GetScript(panel.bell, "OnClick")(panel.bell)
    assert not panel.bell.dot.IsShown(panel.bell.dot)
    assert bob.errors() == []
