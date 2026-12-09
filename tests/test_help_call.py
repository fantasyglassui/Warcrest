"""Call for help: guildmates see it, say they're coming, arrive, and earn rep."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def put(client, x, y, map_id=1434):
    client.run("""
      C_Map = C_Map or {}
      C_Map.GetBestMapForUnit = function() return %d end
      C_Map.GetPlayerMapPosition = function() return { GetXY = function() return %f, %f end } end
    """ % (map_id, x, y))


def test_a_call_goes_out_and_guildmates_answer():
    guild = Guild(M)
    bob, alice, cara = guild["Bob"], guild["Alice"], guild["Cara"]
    for c in (bob, alice, cara):
        put(c, 0.50, 0.50)
    put(alice, 0.80, 0.80)
    put(cara, 0.10, 0.10)
    bob.run('units.nameplate1 = { name = "Grak", player = true, hostile = true }; '
            'units.nameplate2 = { name = "Zug", player = true, hostile = true }; '
            'units.nameplate3 = { name = "Boar", player = false, hostile = true }')
    call = bob.ns.CallForHelp()
    assert call.enemies == 2
    guild.run(3)
    # Alice gets a banner (and nothing goes in guild chat).
    shown = list(alice.ns.ShownBanners().values())
    assert shown and shown[0].kindKey == "help"
    assert "Bob needs help in Stranglethorn Vale, 2 enemies" in shown[0].text.GetText(shown[0].text)
    assert bob.lua.eval("#chatSent") == 0 and alice.lua.eval("#chatSent") == 0   # nothing in chat
    # Clicking the banner says she's coming.
    shown[0].onClick()
    guild.run(3)
    c = bob.ns.MyHelpCall()
    assert list(c.coming.values()) == ["Alice"]
    assert bob.said("Alice is on the way.")
    # She arrives; Cara never comes.
    put(alice, 0.51, 0.50)
    guild.run(5)
    assert list(c.here.values()) == ["Alice"]
    bob.ns.EndHelpCall()
    guild.run(5)
    assert len(list(cara.ns.HelpCalls().values())) == 0
    # Alice earns rep for coming (everyone works it out the same).
    entries = list(cara.ns.LedgerEntries("HL").values())
    assert len(entries) == 1 and entries[0].names == "Alice"
    assert len(list(cara.ns.HelpAnsweredTimes("Alice").values())) == 1
    assert len(list(cara.ns.HelpAnsweredTimes("Cara").values())) == 0
    # It shows on Alice's player card.
    cara.ns.ShowPlayerCard("Alice")
    card = cara.lua.eval("WarcrestPlayerCard")
    lines = [card.profile[i].GetText(card.profile[i]) for i in range(1, 5)]
    assert any("answered a call for help" in (x or "") for x in lines)
    for client in (alice, bob, cara):
        assert not client.errors()


def test_no_calls_from_or_into_instances_and_it_ends_on_its_own():
    guild = Guild(M)
    bob, alice = guild["Bob"], guild["Alice"]
    bob.run('inInstance, instanceType = true, "pvp"')
    assert not bob.ns.CallForHelp()
    assert bob.said("open world")
    bob.run('inInstance, instanceType = false, "none"')
    alice.run('inInstance, instanceType = true, "raid"')    # in a raid: no banner, no sound
    assert bob.ns.CallForHelp()
    guild.run(3)
    assert len(list(alice.ns.ShownBanners().values())) == 0
    assert len(list(alice.ns.HelpCalls().values())) == 1    # still on her map for later
    assert not bob.ns.CallForHelp()                          # one call at a time
    guild.run(5 * 60 + 5)
    assert bob.ns.MyHelpCall() is None
    assert len(list(alice.ns.HelpCalls().values())) == 0


def test_slash_commands_and_the_kills_tab():
    guild = Guild(M)
    bob, alice = guild["Bob"], guild["Alice"]
    bob.run('SlashCmdList.WARCREST("sos")')
    guild.run(3)
    alice.run('SlashCmdList.WARCREST("coming")')
    guild.run(3)
    assert list(bob.ns.MyHelpCall().coming.values()) == ["Alice"]
    alice.ns.OpenPanel("kills")
    alice.ns.RefreshPanel()
    bob.run('SlashCmdList.WARCREST("sos end")')
    guild.run(3)
    assert bob.ns.MyHelpCall() is None
    for client in (alice, bob):
        assert not client.errors()


def test_ctrl_click_on_the_minimap_button_calls_and_answers():
    guild = Guild(M)
    bob, alice = guild["Bob"], guild["Alice"]
    for c in (bob, alice):
        c.run("controlDown = true")

    def click(c):
        b = c.lua.eval("WarcrestMinimapButton")
        b.GetScript(b, "OnClick")(b, "LeftButton")
    click(bob)
    guild.run(3)
    assert bob.ns.MyHelpCall() is not None
    click(alice)
    guild.run(3)
    assert list(bob.ns.MyHelpCall().coming.values()) == ["Alice"]
    for c in (alice, bob):
        assert not c.errors()


def test_how_far_you_are_from_a_call():
    guild = Guild(M)
    bob, alice = guild["Bob"], guild["Alice"]
    for c in (bob, alice):
        # A zone 1000 yards across: map units to yards.
        c.run("""
          CreateVector2D = function(x, y) return { GetXY = function() return x, y end } end
          C_Map = C_Map or {}
          C_Map.GetWorldPosFromMapPos = function(mapID, v) local x, y = v:GetXY(); return 0, CreateVector2D(x * 1000, y * 1000) end
        """)
    put(bob, 0.50, 0.50)
    put(alice, 0.80, 0.90)
    bob.ns.CallForHelp()
    guild.run(3)
    shown = list(alice.ns.ShownBanners().values())
    assert "About 500 yards from you." in shown[0].text.GetText(shown[0].text)
    assert not alice.errors()


def test_only_calls_from_lower_level_guildmates():
    guild = Guild([("Alice", 1, "MAGE", 60), ("Bob", 3, "PRIEST", 60), ("Cara", 3, "ROGUE", 30)])
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    for c in (alice, bob, cara):
        put(c, 0.5, 0.5)
    alice.ns.db.helpBelowLevel = 50
    bob.ns.CallForHelp()
    guild.run(3)
    assert len(list(alice.ns.ShownBanners().values())) == 0      # a level 60's call: quiet
    assert len(list(alice.ns.HelpCalls().values())) == 1          # (still on the map and list)
    cara.ns.CallForHelp()
    guild.run(3)
    assert len(list(alice.ns.ShownBanners().values())) == 1
    alice.ns.OpenPanel("settings", "general")
    assert not alice.errors()


def test_an_escort_reaches_only_max_level_guildmates():
    guild = Guild([("Alice", 1, "WARRIOR", 60), ("Bob", 3, "MAGE", 32), ("Cara", 3, "PRIEST", 34)])
    bob, alice, cara = guild["Bob"], guild["Alice"], guild["Cara"]
    for c in (bob, alice, cara):
        put(c, 0.50, 0.50)
    bob.run("playerLevel = 32")
    cara.run("playerLevel = 34")
    alice.run("playerLevel = 60")
    # At max level you call for help instead.
    assert not alice.ns.AskForEscort()
    assert alice.said("call for help instead")
    bob.run('SlashCmdList.WARCREST("escort")')
    c = bob.ns.MyHelpCall()
    assert c.escort and c.level == 32
    guild.run(3)
    shown = list(alice.ns.ShownBanners().values())
    assert shown and "Bob (level 32) asks for an escort in Stranglethorn Vale" in shown[0].text.GetText(shown[0].text)
    assert len(list(cara.ns.ShownBanners().values())) == 0      # levelling herself: no banner
    assert len(list(cara.ns.HelpCalls().values())) == 1         # but it's on her map
    shown[0].onClick()
    guild.run(3)
    assert list(c.coming.values()) == ["Alice"]
    put(alice, 0.505, 0.50)
    guild.run(5)
    assert list(c.here.values()) == ["Alice"]
    # It lasts longer than a call for help, then ends with rep for Alice.
    guild.run(6 * 60)
    assert bob.ns.MyHelpCall() is not None
    guild.run(5 * 60)
    assert bob.ns.MyHelpCall() is None
    entries = list(cara.ns.LedgerEntries("HL").values())
    assert len(entries) == 1 and entries[0].names == "Alice"
    # The Levelling page offers it while levelling.
    bob.ns.OpenPanel("partners")
    bob.ns.RefreshPanel()
    for client in (alice, bob, cara):
        assert not client.errors()


def test_no_banner_inside_any_instance():
    for kind in ("party", "raid", "pvp", "arena"):
        guild = Guild(M)
        bob, alice = guild["Bob"], guild["Alice"]
        alice.run('inInstance, instanceType = true, "%s"' % kind)
        assert bob.ns.CallForHelp()
        guild.run(3)
        assert len(list(alice.ns.ShownBanners().values())) == 0, kind
        assert len(list(alice.ns.HelpCalls().values())) == 1, kind
        # Nor can you call from one.
        assert not alice.ns.CallForHelp()
        assert not alice.ns.AskForEscort()
