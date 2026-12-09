"""The Wanted list: three kills put a ganker on it, and killing him takes him off."""
from harness import Guild


def death(client, who, ago):
    client.ns.MergeDeath(client.lua.eval(
        '{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "STV", killer = "Ganker-Stormrage" }'
        % (int(client.guild.clock) - ago, who)))


def wanted(client):
    w = client.ns.WantedList()
    return [(w[i].name, w[i].count) for i in range(1, len(w) + 1)]


def test_wanted_and_claimed():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    for i, who in enumerate(["Bob", "Alice", "Bob"]):
        death(bob, who, 3000 - i * 100)
    assert [n for n, _ in wanted(bob)] == ["Ganker"]
    assert wanted(bob)[0][1] == 3

    # Alice kills him: he comes off the list for everyone.
    guild["Alice"].ns.Send("K", "kill_world", "Ganker-Stormrage", "STV", int(guild.clock))
    guild.run(3)
    assert wanted(bob) == []

    guild.jump(1000)
    death(bob, "Bob", 900)
    death(bob, "Alice", 800)
    assert wanted(bob) == []          # two kills since: below the threshold
    death(bob, "Bob", 100)
    assert [n for n, _ in wanted(bob)] == ["Ganker"]

    # With the option off, old kills count again.
    bob.ns.SetWantedRemoveOnKill(False)
    assert wanted(bob)[0][1] == 6
    assert bob.errors() == []


def test_your_own_sighting_shows_once_when_the_game_echoes_it_with_a_realm():
    """WoW: Forever sends your own guild messages back with your realm on the
    name, and may not say which realm is yours: it must still count as you."""
    guild = Guild([("Sathryus", 1), ("Bob", 3)], echo=True)
    me = guild["Sathryus"]
    me.run('GetNormalizedRealmName = function() return nil end')
    me.ns.Send("S", "Xbalanque", "Feralas", 2, "", "", "", int(guild.clock))
    guild.run(2)
    lines = me.said("Xbalanque")
    assert len(lines) == 1 and lines[0].endswith("by Sathryus")


def test_two_reports_of_the_same_enemy_show_once():
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    for who in ("Alice", "Bob"):
        guild[who].ns.Send("S", "Xbalanque", "Feralas", 2, "", "", "", int(guild.clock))
    guild.run(2)
    assert len(guild["Cara"].said("Xbalanque")) == 1


def test_your_own_messages_count_as_yours_whatever_realm_the_game_adds():
    guild = Guild([("Sathryus", 1), ("Bob", 3)], echo=True)
    me = guild["Sathryus"]
    me.run('GetNormalizedRealmName = function() return "SomethingElse" end')
    assert me.ns.IsMe("Sathryus-Wraithblade") and me.ns.IsMe("sathryus") and not me.ns.IsMe("Bob-Realm")
    # Every kind of message, not only sightings: handled once.
    me.run('zzCount = 0')
    me.lua.eval('function(ns) ns.OnMessage("ZZ", function() zzCount = zzCount + 1 end) end')(me.ns)
    me.ns.Send("ZZ", "x")
    guild.run(2)
    assert me.lua.eval("zzCount") == 1


def test_your_own_notes_on_enemies():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    for i, who in enumerate(["Bob", "Alice", "Bob"]):
        death(bob, who, 3000 - i * 100)
    sent = len(guild.sent)
    bob.ns.SetEnemyNote("Ganker-Stormrage", "rogue,\nwaits at the Crossroads")
    assert bob.ns.EnemyNote("Ganker") == "rogue, waits at the Crossroads"
    assert len(guild.sent) == sent                  # kept just for you
    assert guild["Alice"].ns.EnemyNote("Ganker") is None
    s = bob.lua.eval('{ name = "Ganker", zone = "Duskwood", by = "Alice", count = 3 }')
    assert bob.ns.DescribeSighting(s).endswith("Your note: rogue, waits at the Crossroads")
    bob.ns.OpenPanel("wanted")
    bob.ns.SetEnemyNote("Ganker", "")
    assert bob.ns.EnemyNote("Ganker") is None
    assert bob.errors() == []


def test_sighting_of_the_enemy_who_last_killed_you():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    for i, who in enumerate(["Bob", "Alice", "Bob"]):
        death(bob, who, 3000 - i * 100)
    s = bob.lua.eval('{ name = "Ganker", zone = "Duskwood", by = "Alice", count = 3 }')
    assert "They killed you earlier today" in bob.ns.DescribeSighting(s) or "They killed you yesterday" in bob.ns.DescribeSighting(s)
    alice = guild["Alice"]
    s = alice.lua.eval('{ name = "Somebody", zone = "Duskwood", by = "Bob", count = 3 }')
    assert "They killed you" not in alice.ns.DescribeSighting(s)


def test_wanted_sorted_by_last_seen():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    t = int(guild.clock)
    for i, who in enumerate(["Bob", "Alice", "Bob"]):
        death(bob, who, 3000 - i * 100)
    for i, who in enumerate(["Bob", "Alice", "Bob", "Alice"]):
        bob.ns.MergeDeath(bob.lua.eval('{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "STV", killer = "Rogue-Realm" }'
                                       % (t - 2500 + i * 100, who)))
    assert [n for n, _ in wanted(bob)] == ["Rogue", "Ganker"]          # most kills first
    bob.lua.eval('function(ns, t) table.insert(ns.db.spotted, 1, { name = "Ganker", zone = "Duskwood", by = "Alice", t = t }) end')(bob.ns, t)
    bob.ns.SetWantedRemoveOnKill(True)                                  # (forgets the cached list)
    bob.ns.SetWantedSort("seen")
    w = bob.ns.WantedListSorted()
    assert [w[i].name for i in range(1, len(w) + 1)] == ["Ganker", "Rogue"]
    bob.ns.OpenPanel("wanted")
    bob.ns.SetWantedSort("kills")
    assert bob.errors() == []


def test_wanted_alert_gap():
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    cara = guild["Cara"]
    cara.run("playerLevel = 60")

    def spot():
        guild["Alice"].ns.Send("S", "Xbalanque", "Feralas", 2, "", "", "", int(guild.clock))
        guild.run(2)
        return len(cara.said("Xbalanque"))
    assert spot() == 1
    guild.run(120)
    assert spot() == 1                       # one minute by default
    cara.run('SlashCmdList.WARCREST("wantedgap 5")')
    assert cara.ns.WantedGap() == 300
    guild.run(120)
    assert spot() == 0                       # within five minutes: quiet
    guild.run(300)
    assert spot() == 1
    assert not cara.ns.SetWantedGap(7)


def test_old_sightings_are_tidied_away():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    now = int(alice.lua.eval("time()"))
    alice.lua.eval("""function(ns, now)
      ns.db.spotted = { { t = now - 5 * 86400, name = "Grak", zone = "Ashenvale", count = 2, by = "Bob" },
                        { t = now - 120 * 86400, name = "Old", zone = "Ashenvale", count = 1, by = "Bob" } }
    end""")(alice.ns, now)
    assert alice.ns.TidySightings(now) == 1
    assert [s.name for s in alice.ns.db.spotted.values()] == ["Grak"]
    assert not alice.errors()


def test_the_reason_says_who_where_and_low_levels():
    """Each wanted player says why in words: who they killed, where, low levels."""
    guild = Guild([("Alice", 1), ("Bob", 3), ("Cara", 3)])
    bob = guild["Bob"]
    for i, (who, zone, lvl) in enumerate([("Bob", "Barrens", 22), ("Bob", "Barrens", 23), ("Alice", "Barrens", 60),
                                          ("Bob", "Barrens", 24), ("Cara", "Ashenvale", 30)]):
        bob.ns.MergeDeath(bob.lua.eval(
            '{ t = %d, who = "%s", kind = "pvp", sub = "world", zone = "%s", killer = "Ganker-Stormrage", level = %d }'
            % (int(guild.clock) - 3000 + i * 100, who, zone, lvl)))
    w = bob.ns.WantedList()[1]
    full = bob.ns.WantedReason(w, True)
    assert full == "Killed Bob 3 times, Alice and Cara, mostly in Barrens. 4 of the kills were on players under level 40."
    short = bob.ns.WantedReason(w)
    assert short == "Bob ×3, Alice and Cara  ·  mostly in Barrens  ·  4 under level 40"
    # The tab shows it under the name.
    bob.ns.OpenPanel("wanted")
    bob.ns.RefreshPanel()
    assert bob.errors() == []
