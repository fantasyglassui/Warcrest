"""World map marks: placed without touching anything the game blocks in combat."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3)]

# A small world map: AcquirePin does what the game's does, including setting
# which clicks pass through, which the game blocks for addons in combat.
MAP = """
function Mixin(t, ...) for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do t[k] = v end end return t end
function CreateFromMixins(...) return Mixin({}, ...) end
MapCanvasPinMixin = { SetPassThroughButtons = function()
  if InCombatLockdown() then error("blocked: SetPassThroughButtons") end end }
MapCanvasDataProviderMixin = {}
inCombat = false
InCombatLockdown = function() return inCombat end
refreshes, placed = 0, 0
WorldMapFrame = CreateFrame("Frame", "WorldMapFrame")
WorldMapFrame:Show()
function WorldMapFrame:AddDataProvider(p) self.provider = p; p.GetMap = function() return self end end
function WorldMapFrame:GetMapID() return 1434 end
function WorldMapFrame:RemoveAllPinsByTemplate() refreshes = refreshes + 1 end
function WorldMapFrame:AcquirePin(template, e, x, y)
  local pin = CreateFrame("Frame")
  Mixin(pin, _G[template:gsub("Template$", "Mixin")])
  pin:SetPassThroughButtons("LeftButton")
  placed = placed + 1
end
"""


def test_map_marks_wait_for_combat_to_end_and_never_set_pass_through():
    guild = Guild(M, setup=lambda c: c.run(MAP))
    a = guild["Alice"]
    a.login()
    guild.run(2)
    a.lua.eval("""function(ns)
      ns.db.mapPins = true
      table.insert(ns.db.deathLog, 1, { t = time(), who = "Bob", kind = "pvp", mapID = 1434, x = 0.5, y = 0.5 })
    end""")(a.ns)
    a.ns.RefreshMapPins()
    assert a.lua.eval("placed") == 1
    # In combat: nothing is touched until it's over.
    a.run("inCombat = true")
    before = a.lua.eval("refreshes")
    a.ns.RefreshMapPins()
    assert a.lua.eval("refreshes") == before
    # Even when the map places a pin in combat itself, setting pass-through is skipped.
    a.lua.eval('function() WorldMapFrame:AcquirePin("WarcrestDeathPinTemplate", {}, 0.1, 0.1) end')()
    a.run("inCombat = false")
    a.fire("PLAYER_REGEN_ENABLED")
    assert a.lua.eval("refreshes") == before + 1
    assert not a.errors()


def test_the_pin_template_has_no_hover_scripts_of_its_own():
    # The game's map asserts a pin has no OnEnter or OnLeave when it makes one
    # ("Blizzard_MapCanvas.lua: assertion failed!"); it sets them itself.
    import os, re
    xml = open(os.path.join(os.path.dirname(__file__), "..", "UI", "MapPins.xml")).read()
    xml = re.sub(r"<!--.*?-->", "", xml, flags=re.S)
    assert "<OnEnter" not in xml and "<OnLeave" not in xml



def test_pins_never_set_pass_through_themselves_even_out_of_combat():
    # Calling the real one from Warcrest's own code is blocked too, reported as UNKNOWN().
    guild = Guild(M, setup=lambda c: c.run(MAP))
    a = guild["Alice"]
    a.login()
    guild.run(2)
    src = open(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "UI", "MapPins.lua")).read()
    body = src.split("function pinMethods:SetPassThroughButtons(")[1].split("\n")[0]
    assert body.strip() == ") end"
    a.lua.eval('function() WarcrestDeathPinMixin.SetPassThroughButtons({}, "LeftButton") end')()
    assert not a.errors()
