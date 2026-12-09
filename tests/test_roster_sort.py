"""Guild > Roster: sort by any column and show only some members."""
from harness import Guild

MEMBERS = [("Thorne", 1, "WARRIOR"), ("Lyra", 3, "MAGE"), ("Mira", 3, "PRIEST", 58), ("Brakk", 2, "ROGUE")]


def names(me, q="", offline=True):
    rows = me.ns.RosterRows(me.ns.GetRoster(), q, offline)
    return [rows[i].name.split("-")[0] for i in range(1, len(rows) + 1)]


def setup():
    guild = Guild(MEMBERS)
    me = guild["Thorne"]
    for c in guild.clients.values():
        c.login()
    guild.run(30)
    me.ns.OpenPanel("roster")
    return guild, me


def test_sorted_by_rank_then_name_at_first():
    _, me = setup()
    assert names(me) == ["Thorne", "Brakk", "Lyra", "Mira"]


def test_click_a_heading_to_sort_and_again_to_reverse():
    _, me = setup()
    me.ns.SortRoster("name")
    assert names(me) == ["Brakk", "Lyra", "Mira", "Thorne"]
    me.ns.SortRoster("name")
    assert names(me) == ["Thorne", "Mira", "Lyra", "Brakk"]
    me.ns.SortRoster("level")  # highest first
    assert names(me)[-1] == "Mira"
    assert me.ns.db.rosterView.sort == "level"
    assert not me.errors()


def test_show_only_some_members():
    _, me = setup()
    me.ns.ShowRoster("max")
    assert "Mira" not in names(me)
    me.ns.ShowRoster("officers")
    assert names(me)[0] == "Thorne"
    me.ns.ShowRoster("all")
    assert names(me, "priest") == ["Mira"]  # search finds classes too
    assert not me.errors()


def test_roster_row_tooltip_shows_rep():
    from harness import Guild
    guild = Guild([("Alice", 1), ("Bob", 3)])
    alice = guild["Alice"]
    m = [x for x in alice.ns.GetRoster().values() if x.name.startswith("Bob")][0]
    text = alice.ns.RosterTooltip(m)
    assert text.startswith("Guild rep: Neutral")
    assert "No rep earned today yet." in text and "Double-click for their player card." in text


def test_group_posts_show_as_status_on_the_roster():
    from harness import Guild
    guild = Guild([("Alice", 1), ("Bob", 3)])
    for c in guild.clients.values():
        c.login()
    guild.run(10)
    assert guild["Bob"].ns.PostGroup("Strat UD", 2, "healer")
    guild.run(3)
    alice = guild["Alice"]
    assert alice.ns.GroupPostOf("Bob").what == "Strat UD"
    bob = [x for x in alice.ns.GetRoster().values() if x.name.startswith("Bob")][0]
    assert "Looking for 2: Strat UD" in alice.ns.RosterTooltip(bob)
    alice.ns.OpenPanel("roster")
    guild["Bob"].ns.CloseGroup()
    guild.run(3)
    assert alice.ns.GroupPostOf("Bob") is None
    assert not alice.errors()


def test_level_60s_by_class():
    from harness import Guild
    guild = Guild([("Alice", 1, "MAGE", 60), ("Bob", 3, "PRIEST", 60), ("Cara", 3, "MAGE", 60), ("Dan", 3, "ROGUE", 30)])
    alice = guild["Alice"]
    text = alice.ns.MaxLevelClasses()[0]
    assert text.startswith("Mage 2, Priest 1") or text.startswith("MAGE 2")
    alice.ns.OpenPanel("roster")
    assert not alice.errors()


def test_in_my_zone_filter():
    from harness import Guild
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    alice = guild["Alice"]
    alice.run('GetRealZoneText = function() return "Zone" end')
    alice.ns.ShowRoster("zone")
    rows = alice.ns.RosterRows(alice.ns.GetRoster(), "", True)
    assert sorted(m.name.split("-")[0] for m in rows.values()) == ["Bob", "Cara"]
    alice.run('GetRealZoneText = function() return "Duskwood" end')
    assert len(alice.ns.RosterRows(alice.ns.GetRoster(), "", True)) == 0


def test_rep_column_is_coloured_by_rank():
    from harness import Guild as G
    from render import Renderer
    from test_render import walk_text
    guild = G([("Alice", 1), ("Bob", 3)])
    alice = guild["Alice"]
    alice.ns.OpenPanel("roster")
    alice.ns.RefreshPanel()
    rd = Renderer(alice)
    neutral = [fs for fs in walk_text(rd, alice.lua.eval("WarcrestPanel")) if fs["_GetText"] == "Neutral"]
    assert neutral
    tc = neutral[0]["_layout"]["textColor"]
    assert (round(tc[1], 2), round(tc[2], 2), round(tc[3], 2)) == (0.62, 0.65, 0.70)
