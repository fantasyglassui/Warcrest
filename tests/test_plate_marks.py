"""Marks on enemy name plates and their tooltips."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3)]


def test_a_noted_enemy_gets_a_mark_and_a_tooltip_line():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.run('units.nameplate1 = { name = "Grak", player = true, hostile = true }')
    alice.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert alice.ns.PlateMarkFor("Grak") is None
    alice.ns.SetEnemyNote("Grak", "camps the flight master")
    assert alice.ns.PlateMarkFor("Grak") == "note"
    assert "camps the flight master" in alice.ns.EnemyTooltipLine("nameplate1")
    # In a dungeon: nothing.
    alice.run('inInstance, instanceType = true, "party"')
    guild.run(2)
    alice.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    alice.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assert alice.errors() == []
