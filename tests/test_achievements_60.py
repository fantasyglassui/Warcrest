"""6.0: 25 new titles on existing achievements, and 52 new achievements."""
import re

from harness import Guild

MEMBERS = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def ready():
    guild = Guild(MEMBERS, raid=["Alice", "Bob"])
    for c in guild.clients.values():
        c.login()
    guild.run(12)
    return guild


def earned(client, name):
    return {k for k, e in client.ns.MemberAchievements(name).items() if e.t is not None}


def defs(c):
    return {a.id: a for a in c.ns.ACHIEVEMENTS.values()}


def test_titles_and_names_are_unique_and_counted():
    guild = ready()
    a = guild["Alice"]
    all_defs = list(a.ns.ACHIEVEMENTS.values())
    titles = [x.title for x in all_defs if x.title]
    names = [x.name for x in all_defs]
    assert len(titles) == len(set(titles)) == 172
    assert len(names) == len(set(names))
    assert a.ns.TITLE_TOTAL == 172
    d = defs(a)
    assert any(x.name == "Fear No Level" and x.title == "the Giant-Slayer" for x in all_defs)
    assert any(x.name == "Guild Builder" and x.title == "the Builder" for x in all_defs)


def test_battleground_achievements_from_the_scoreboard_record():
    guild = ready()
    bob = guild["Bob"]
    maps = ["Warsong Gulch", "Arathi Basin", "Alterac Valley"]
    for i in range(3):
        bob.ns.LedgerAdd("BG", bob.lua.table_from({"map": maps[i], "won": "1", "kb": 12 if i == 0 else 2, "hk": 5,
                                                    "deaths": 0, "dmg": 1000, "heal": 150000 if i == 1 else 0}))
        guild.jump(1800)
    guild.run(3)
    got = earned(guild["Alice"], "Bob")
    assert {"bgkb10", "bgheal", "bgmaps"} <= got
    assert "bgclean25" not in got and "bg100" not in got
    assert guild["Alice"].ns.MemberAchievements("Bob")["bgclean25"].progress == 3


def test_what_only_your_game_sees_counts_for_you():
    guild = ready()
    bob = guild["Bob"]
    bob.ns.NoteMyStat("lastStand")
    for _ in range(25):
        bob.ns.NoteMyStat("greeted")
    guild.run(3)
    got = earned(bob, "Bob")
    assert {"laststand", "greeted25"} <= got
    assert "laststand" not in earned(bob, "Cara")
    # Log-in days: once a day.
    bob.fire("PLAYER_ENTERING_WORLD", True, False)
    bob.fire("PLAYER_ENTERING_WORLD", True, False)
    assert bob.ns.MemberAchievements("Bob")["login100"].progress == 1


def test_raid_sign_up_achievements():
    guild = ready()
    alice, bob = guild["Alice"], guild["Bob"]
    t = alice.lua.eval("time()")
    for i in range(10):
        ev = alice.ns.CreateRaid("Molten Core %d" % i, t + (i + 1) * 86400, "")
        guild.run(2)
        bob.ns.SignUp(ev.id, "accept", "healer" if i % 2 else "tank")
        guild.run(2)
    got = earned(alice, "Bob")
    assert bob.ns.MemberAchievements("Bob")["quickanswer50"].progress == 10
    assert "tworoles" not in got                    # 5 of each, 10 of two roles needed
    assert bob.ns.MemberAchievements("Bob")["tworoles"].progress == 0


def test_many_names_counts_titles():
    guild = ready()
    bob = guild["Bob"]
    titled = [a.id for a in bob.ns.ACHIEVEMENTS.values() if a.title][:10]
    kept = bob.lua.table_from({})
    for i, id_ in enumerate(titled):
        kept[id_] = 1000 + i
    bob.ns.db.achievements[bob.ns.Key("Bob")] = kept
    bob.ns.OnHistoryChanged()
    got = earned(bob, "Bob")
    assert "titles10" in got and "titles25" not in got
    assert bob.errors() == []


def test_every_new_stat_is_counted_somewhere():
    # Each 6.0 achievement's stat comes from Achievements.lua or Achievements60.lua, never nothing.
    import os
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    src = open(os.path.join(root, "Guild", "Achievements.lua"), encoding="utf-8").read()
    extra = "".join(open(os.path.join(root, *f), encoding="utf-8").read() for f in (
        ("Guild", "Achievements60.lua"), ("PvP", "Campaigns.lua"), ("Guild", "Seasons.lua"), ("Guild", "Chronicle.lua")))
    block = src[src.index("-- 6.0: contests"):src.index("ns.ACHIEVEMENTS = LIST")]
    stats = set(re.findall(r'stat = "([^"]+)"', block)) - {"titles"}
    for s in stats:
        assert ('"%s"' % s) in extra or (s + " = true") in extra, s
