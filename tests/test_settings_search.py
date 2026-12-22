"""Settings search: a word finds the settings about it; a click opens that view."""
from harness import Guild


def test_search_finds_settings_and_jumps_to_them():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.ns.OpenPanel("settings", "alerts")
    found = alice.ns.SearchSettings("quiet hours")
    assert found[1].title == "Quiet hours" and found[1].view == "general"
    assert len(alice.ns.SearchSettings("x")) == 0                 # too short
    assert len(alice.ns.SearchSettings("zzzz")) == 0
    # Help text counts too, after the names.
    titles = [found.title for found in alice.ns.SearchSettings("dyslexia").values()]
    assert "More space between lines" in titles
    # Typing shows the results; clicking one opens its view.
    alice.ns.SettingsSearchFor("world map")
    assert alice.ns.PanelSection()[1] == "settings"
    assert alice.lua.eval("function(ns) return ns.settingsResults:IsShown() end")(alice.ns)
    alice.lua.eval("function(ns) ns.settingsResults.rows[1]:GetScript('OnClick')(ns.settingsResults.rows[1]) end")(alice.ns)
    panel = alice.lua.eval("WarcrestPanel")
    assert "map" in panel.subheading.GetText(panel.subheading).lower()        # the General view
    assert not alice.errors()


def test_search_in_german():
    guild = Guild([("Alice", 1)], setup=lambda c: c.run('gameLocale = "deDE"'))
    alice = guild["Alice"]
    alice.ns.OpenPanel("settings")
    found = alice.ns.SearchSettings("ruhezeiten")
    assert len(found) >= 1 and found[1].view == "general"
