"""K/D on the PvP tab: killing blows per PvP death."""
from harness import Guild


def test_pvp_deaths_and_kd():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    bob.lua.eval('''function(ns)
      ns.db.deathLog = {
        { who = "Alice", kind = "pvp", t = 100 },
        { who = "Alice", kind = "pvp", t = 200 },
        { who = "Alice", kind = "pve", t = 150 },
        { who = "Bob", kind = "pvp", t = 50 },
      }
    end''')(bob.ns)
    counts = bob.ns.PvPDeathCounts(None, None)
    assert counts[bob.ns.Key("Alice")] == 2 and counts[bob.ns.Key("Bob")] == 1
    since = bob.ns.PvPDeathCounts(150, None)
    assert since[bob.ns.Key("Alice")] == 1 and since[bob.ns.Key("Bob")] is None
    assert bob.ns.KDText(3, 2) == "1.5"
    assert bob.ns.KDText(4, 0) == "4.0"
