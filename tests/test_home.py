"""The new layout: Home, the side menu's sections and the views along the top."""
from harness import Guild
from render import Renderer
from test_render import walk_text

MEMBERS = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def ready(**kw):
    guild = Guild(MEMBERS, raid=["Alice", "Bob"], **kw)
    for c in guild.clients.values():
        c.ns.db.welcomed = True
        c.login()
    guild.run(15)
    return guild


def shown(c, expr):
    return c.lua.eval("function(ns) local f = %s; return f ~= nil and f:IsShown() end" % expr)(c.ns)


def nav(c):
    return list(c.lua.eval("""function(ns)
      local out = {}
      for _, b in ipairs(WarcrestPanel.navButtons) do if b:IsShown() then out[#out + 1] = b.section.id end end
      return out end""")(c.ns).values())


def test_opens_on_home_for_new_players():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.OpenPanel()
    assert bob.ns.PanelSection() == ("home", "home")
    panel = bob.lua.eval("WarcrestPanel")
    assert "Bob" in panel.heading.GetText(panel.heading)
    assert not bob.errors()


def test_members_and_officers_see_their_sections():
    guild = ready()
    guild["Bob"].ns.OpenPanel("home")
    guild["Alice"].ns.OpenPanel("home")
    assert nav(guild["Bob"]) == ["home", "raids", "guild", "pvp", "legacy", "me"]
    assert nav(guild["Alice"])[-1] == "officers"


def test_old_tab_names_open_the_right_section_and_view():
    guild = ready()
    a = guild["Alice"].ns
    for tab, view, want in [("dkp", "loot", ("raids", "dkp")), ("wishlist", None, ("raids", "wishlist")),
                            ("kills", None, ("pvp", "kills")), ("wanted", "guilds", ("pvp", "wanted")),
                            ("calendar", None, ("raids", "calendar")), ("events", "polls", ("guild", "events")),
                            ("achievements", None, ("me", "achievements")), ("tactics", None, ("raids", "tactics")),
                            ("recruit", None, ("officers", "recruit")), ("addon", None, ("guild", "addon")),
                            ("raids", "progress", ("raids", "raids")), ("settings", "access", ("settings", "settings"))]:
        a.OpenPanel(tab, view)
        assert a.PanelSection() == want, (tab, view)
    a.OpenPanel("wanted", "guilds")
    tab = guild["Alice"].lua.eval('function(UI) for _, t in ipairs(UI.tabs) do if t.id == "wanted" then return t end end end')(a.UI)
    assert tab.view.value == "guilds" and not tab.view.IsShown(tab.view)   # the section's switch replaces it
    assert guild["Alice"].ns.db.lastSection == "pvp"


def test_reopens_where_you_left_off():
    guild = ready()
    a = guild["Alice"]
    a.ns.OpenPanel("dkp", "changes")
    assert a.ns.db.lastSection == "raids" and a.ns.db.lastItem == 5
    tab = a.lua.eval('function(UI) for _, t in ipairs(UI.tabs) do if t.id == "dkp" then return t end end end')(a.ns.UI)
    assert tab.view.value == "changes"


def test_a_place_from_5x_reopens_in_its_new_home():
    # 5.x kept the section ("loot") and the tab ("dkp"); "loot" is gone, the tab finds Raids.
    guild = ready()
    a = guild["Alice"]
    a.ns.db.lastSection, a.ns.db.lastTab, a.ns.db.lastItem = "loot", "dkp", 3
    a.ns.TogglePanel()
    assert a.ns.PanelSection() == ("raids", "dkp")
    assert a.errors() == []


def test_back_and_forward():
    guild = ready()
    a = guild["Alice"].ns
    a.OpenPanel("home")
    a.OpenPanel("kills")
    a.OpenPanel("roster")
    assert a.PanelBack() and a.PanelSection() == ("pvp", "kills")
    assert a.PanelBack() and a.PanelSection() == ("home", "home")
    assert a.PanelForward() and a.PanelSection() == ("pvp", "kills")
    a.OpenPanel("dkp")                      # a new page drops the way forward
    assert not a.PanelCanGo(1)


def test_home_cards():
    guild = ready()
    alice, bob = guild["Alice"], guild["Bob"]
    ev = alice.ns.CreateRaid("Molten Core", alice.lua.eval("time()") + 3600, "")
    guild.run(3)
    bob.ns.SignUp(ev.id, "accept", "healer")
    alice.ns.StartPoll("Which night?", alice.lua.table_from(["Wed", "Sat"]), 3)
    guild.run(3)
    bob.ns.OpenPanel("home")
    rd = Renderer(bob)
    texts = "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, bob.lua.eval("WarcrestPanel")))
    assert "Molten Core" in texts and "Healer" in texts
    assert "Which night?" in texts
    assert "Next step" in texts                       # Getting started isn't finished
    assert not bob.errors()


def test_reset_countdown_and_your_pvp_week():
    guild = ready()
    alice = guild["Alice"]
    _, to_t, _ = alice.ns.WeekRange(0)
    now = alice.lua.eval("GetServerTime()")
    # Without the game's count, the end of the week.
    assert alice.ns.SecondsToReset() == to_t - now
    alice.run("C_DateAndTime.GetSecondsUntilWeeklyReset = function() return 2 * 86400 + 5 * 3600 + 30 end")
    assert alice.ns.SecondsToReset() == 2 * 86400 + 5 * 3600 + 30
    assert alice.ns.ResetText(alice.ns.SecondsToReset()) == "2 d 5 h"
    assert alice.ns.ResetText(3 * 3600 + 20 * 60) == "3 h 20 min"
    from_t = to_t - 7 * 86400
    for i, killers in enumerate(('"Alice"', '"Alice"', '"Cara"')):
        alice.ns.MergeKill(alice.lua.eval('{ t = %d, kind = "kill_world", victim = "Orc%d", zone = "Duskwood", killers = { %s } }'
                                          % (now - 60 * (i + 1), i, killers)))
    alice.lua.eval('function(ns, t) table.insert(ns.db.deathLog, { t = t, kind = "pvp", who = "Alice", killer = "Grak" }) end')(alice.ns, now - 30)
    mine = alice.ns.MyPvPWeek(from_t, to_t)
    assert (mine.kills, mine.deaths) == (2, 1)
    alice.ns.OpenPanel("home")
    panel = alice.lua.eval("WarcrestPanel")
    assert "reset in 2 d 5 h" in panel.subheading.GetText(panel.subheading)
    assert not alice.errors()


def test_bring_list_for_the_next_raid():
    guild = ready()
    alice = guild["Alice"]
    mc = list(alice.ns.BringList("Molten Core", "tank").values())
    assert mc[0] == "fire resistance gear" and "fire protection potions" in mc and "stoneshield potions" in mc
    assert list(alice.ns.BringList("Naxx 25 alt run", "healer").values())[0] == "frost resistance gear for Sapphiron"
    assert list(alice.ns.BringList("Some other raid", "nonsense").values()) == ["your elixirs", "healing potions"]
    ev = alice.ns.CreateRaid("Molten Core", int(guild.clock) + 3600, "")
    guild.run(2)
    alice.ns.SignUp(ev.id, "accept", "healer")
    guild.run(2)
    assert alice.ns.MyRaidRole(ev.id) == "healer"
    alice.ns.OpenPanel("home")
    assert not alice.errors()


def test_guild_section_hover_splits_online_by_level():
    guild = Guild([("Alice", 1, "WARRIOR", 60), ("Bob", 3, "MAGE", 32), ("Cara", 3, "PRIEST", 60)])
    alice = guild["Alice"]
    top, levelling = alice.ns.OnlineByLevel()
    assert (top, levelling) == (2, 1)
    alice.ns.OpenPanel("home")
    got = alice.lua.eval("""function()
      local out = {}
      GameTooltip.AddLine = function(_, text) out[#out + 1] = text end
      for _, b in ipairs(WarcrestPanel.navButtons) do
        if b.section.id == "guild" then b:GetScript("OnEnter")(b) end
      end
      return table.concat(out, "\\\\n")
    end""")()
    assert "Online: 2 at max level, 1 levelling." in got


def test_homes_big_number_explains_itself():
    guild = ready()
    alice = guild["Alice"]
    alice.ns.OpenPanel("home")
    got = alice.lua.eval("""function(ns_ref)
      local out = {}
      GameTooltip.AddLine = function(_, text) out[#out + 1] = text end
      local h
      h = ns_ref.UI.HomeCards.dkp.bigHover
      h:GetScript("OnEnter")(h)
      return table.concat(out, "\\\\n")
    end""")(alice.ns)
    assert "Achievements you've earned" in got or "DKP earned on raid nights" in got
