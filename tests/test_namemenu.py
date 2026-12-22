"""6.0: the right-click name menu, pages built when first shown, and the compact menu."""
from harness import Guild

MEMBERS = [("Alice", 1), ("Bob", 3)]


def ready():
    guild = Guild(MEMBERS, raid=["Alice", "Bob"])
    for c in guild.clients.values():
        c.ns.db.welcomed = True
        c.login()
    guild.run(15)
    return guild


def labels(c, name, extras=None):
    return [l[1] for l in c.ns.NameMenuLines(name, extras).values()]


def test_name_menu_for_guildmates_and_enemies():
    guild = ready()
    alice = guild["Alice"]
    assert labels(alice, "Bob") == ["Whisper", "Invite to group", "Player card"]
    assert labels(alice, "Alice") == ["Player card"]                 # yourself
    assert labels(alice, "Ganker") == ["Add a note"]                 # an enemy
    alice.ns.SetEnemyNote("Ganker", "rogue, waits at the Crossroads")
    assert labels(alice, "Ganker") == ["Edit your note"]
    extra = alice.lua.table_from([alice.lua.table_from(["Remove kill", alice.lua.eval("function() end")])])
    assert labels(alice, "Bob", extra)[-1] == "Remove kill"
    # The roster opens it on right-click.
    alice.ns.OpenPanel("roster")
    assert alice.errors() == []


def test_pages_are_built_when_first_shown():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("home")
    tabs = {t.id: t for t in bob.ns.UI.tabs.values()}
    assert tabs["home"].built and tabs["settings"].built
    assert not tabs["kills"].built
    bob.ns.OpenPanel("kills")
    assert tabs["kills"].built
    bob.ns.UI.BuildAllPages()
    assert all(t.built for t in tabs.values())
    assert bob.errors() == []


def test_compact_menu_is_narrower():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.db.compact = True
    bob.ns.OpenPanel("home")
    panel = bob.lua.eval("WarcrestPanel")
    b = panel.navButtons[1]
    assert b.GetWidth(b) == 160 - 24 and b.GetHeight(b) == 34
    assert bob.errors() == []
