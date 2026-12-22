"""6.0 Search: pages by new and old names, settings, members, raids, enemies,
tactic cards and achievements; Ctrl+K and /wc find; pinned pages."""
from harness import Guild

MEMBERS = [("Alice", 1), ("Bob", 3), ("Onyxa", 3)]


def ready():
    guild = Guild(MEMBERS, raid=["Alice", "Bob"])
    for c in guild.clients.values():
        c.ns.db.welcomed = True
        c.login()
    guild.run(15)
    return guild


def found(c, text):
    return [(r.kind, r.title) for r in c.ns.Search(text).values()]


def test_finds_pages_by_new_and_old_names():
    guild = ready()
    bob = guild["Bob"]
    assert ("page", "Loot") in found(bob, "loot")                  # 5.x's Loot is Raids > Loot now
    assert ("page", "Loot") in found(bob, "dkp")                   # and its old tab name still finds it
    assert ("page", "Events") in found(bob, "events")
    assert ("page", "Achievements") in found(bob, "achiev")
    # Officer pages only for officers.
    assert not any(k == "page" and t == "To-do" for k, t in found(bob, "to-do"))
    assert ("page", "To-do") in found(guild["Alice"], "to-do")


def test_finds_members_raids_settings_and_achievements():
    guild = ready()
    alice, bob = guild["Alice"], guild["Bob"]
    alice.ns.CreateRaid("Onyxia", alice.lua.eval("time()") + 86400, "")
    alice.ns.SetTactic("Onyxia", "all", "Move out of the breath.")
    guild.run(3)
    res = found(bob, "ony")
    assert ("raid", "Onyxia") in res and ("member", "Onyxa") in res
    assert ("tactic", "Onyxia's tactic card") in res
    assert any(k == "setting" for k, _ in found(bob, "quiet hours"))
    assert any(k == "achievement" for k, _ in found(bob, "killing spree"))
    assert found(bob, "zzzz") == []
    assert bob.errors() == []


def test_ctrl_k_and_slash_find_open_search_and_enter_opens_a_result():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("home")
    panel = bob.lua.eval("WarcrestPanel")
    bob.run("IsControlKeyDown = function() return true end")
    panel.GetScript(panel, "OnKeyDown")(panel, "K")
    win = bob.lua.eval("WarcrestSearch")
    assert win.IsShown(win)
    win.Hide(win)
    bob.run('SlashCmdList.WARCREST("find wanted")')
    assert win.IsShown(win)
    titles = [r.title for r in bob.ns.SearchShown().values()]
    assert titles[0] == "Wanted"
    bob.ns.SearchKey("ENTER")
    assert not win.IsShown(win)
    assert bob.ns.PanelSection() == ("pvp", "wanted")
    assert bob.errors() == []


def test_pinned_pages_come_first():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel("kills")
    panel = bob.lua.eval("WarcrestPanel")
    panel.pin.GetScript(panel.pin, "OnClick")(panel.pin)
    assert bob.ns.IsPinned("pvp", 1)
    assert found(bob, "") == [("pinned", "Kills")]
    panel.pin.GetScript(panel.pin, "OnClick")(panel.pin)       # unpin
    assert found(bob, "") == []
    assert bob.errors() == []
