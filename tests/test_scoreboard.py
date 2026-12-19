"""The battleground scoreboard."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]

BOARD = """inInstance, instanceType = true, "pvp"
INSTANCE = { "Warsong Gulch", "pvp" }
bgScores = {
  { name = "Alice", killingBlows = 5, honorableKills = 12, deaths = 2, damageDone = 40000, healingDone = 0, faction = 1 },
  { name = "Bob", killingBlows = 2, honorableKills = 10, deaths = 4, damageDone = 20000, healingDone = 0, faction = 1 },
  { name = "Grak-Other", killingBlows = 7, honorableKills = 9, deaths = 1, damageDone = 50000, healingDone = 0, faction = 0 },
}
bgWinner = %d"""


def test_a_won_game_is_recorded_once_per_player():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    for c in (alice, bob):
        c.run(BOARD % 1)
        c.fire("UPDATE_BATTLEFIELD_SCORE")
        c.fire("UPDATE_BATTLEFIELD_SCORE")
    guild.run(5)
    assert any("Warsong Gulch" in l and "5 killing blows" in l and "Bob" in l for l in alice.said())
    r = guild["Cara"].ns.BattlegroundRecord()
    assert r.games == 2 and r.wins == 2
    assert r.maps[1].map == "Warsong Gulch"
    assert r.players[1].name == "Alice" and r.players[1].kb == 5
    assert len(list(guild["Cara"].ns.BattlegroundWinTimes("Alice").values())) == 1
    guild["Cara"].ns.OpenPanel("bgboard")
    for c in guild.clients.values():
        assert c.errors() == []


def test_a_lost_game():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.run(BOARD % 0)
    alice.fire("UPDATE_BATTLEFIELD_SCORE")
    guild.run(5)
    assert alice.ns.BattlegroundRecord().wins == 0
    assert len(list(alice.ns.BattlegroundWinTimes("Alice").values())) == 0
