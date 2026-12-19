"""The PvP death recap."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3)]


def test_recap_after_a_world_pvp_death():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.SetEnemyNote("Grak", "waits at the Crossroads")
    alice.run('inCombat = true; pvpFlagged = true; '
              'units.nameplate1 = { name = "Grak", player = true, hostile = true, level = 60, targetingMe = true }; '
              'units.nameplate2 = { name = "Zug", player = true, hostile = true, level = 58, targetingMe = true }')
    alice.fire("PLAYER_REGEN_DISABLED")
    alice.fire("UNIT_HEALTH", "player")
    guild.run(4)
    alice.run("playerHealth = 300")
    alice.fire("UNIT_HEALTH", "player")
    guild.run(2)
    shown = []
    alice.ns.ShowDeathRecap = lambda r: shown.append([l for l in r.lines.values()])
    alice.run("playerHealth = 0")
    alice.fire("PLAYER_DEAD")
    guild.run(1)
    assert shown, "no recap"
    text = "\n".join(shown[0])
    assert "Killed by Grak" in text or "Killed by Zug" in text
    assert "Also on you" in text
    assert "The fight lasted" in text
    assert "waits at the Crossroads" in text or "Zug" in shown[0][0]
    assert alice.errors() == []


def test_the_window_draws():
    guild = Guild(M)
    alice = guild["Alice"]
    r = alice.ns.BuildDeathRecap("Grak")
    alice.ns.ShowDeathRecap(r)
    assert alice.errors() == []
