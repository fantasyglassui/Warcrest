"""Member profiles: shared with the guild, item level kept up to date,
birthdays and anniversaries celebrated."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3, "PRIEST"), ("Cara", 3)]


def profile(c, **kw):
    fields = dict(spec="Holy", role="healer", hours="19:00-23:00", bday="", note="Raid healer, loves PvP")
    fields.update(kw)
    days = kw.pop("days", [True, True, True, True, True, False, False])
    t = c.lua.eval("{}")
    for k, v in fields.items():
        if k != "days":
            t[k] = v
    t["days"] = c.lua.table_from(days)
    return c.ns.SaveMyProfile(t)


def gear(c, level):
    c.run('equipped = {} itemLevels = {} for slot = 1, 18 do if slot ~= 4 then '
          'equipped[slot] = "item" .. slot itemLevels["item" .. slot] = { %d } end end' % level)


def test_a_profile_is_shared_and_the_latest_counts():
    guild = Guild(M)
    bob = guild["Bob"]
    gear(bob, 60)
    assert profile(bob) is not None
    guild.run(2)
    p = guild["Alice"].ns.MemberProfile("Bob")
    assert (p.spec, p.role, p.hours, p.ilvl) == ("Holy", "healer", "19:00-23:00", 60)
    assert guild["Alice"].ns.AvailabilityText(p) == "Mon-Fri, 19:00-23:00"
    profile(bob, spec="Shadow", role="dps")
    guild.run(2)
    assert guild["Alice"].ns.MemberProfile("Bob").spec == "Shadow"
    assert guild["Alice"].ns.MemberProfile("Cara") is None


def test_times_must_look_like_times():
    guild = Guild(M)
    assert profile(guild["Bob"], hours="evenings") is None
    assert guild["Bob"].said("19:00-23:00")


def test_days_in_words():
    guild = Guild(M)
    ns = guild["Bob"].ns
    L = guild["Bob"].lua
    def words(days):
        return ns.DaysText(L.table_from(days))
    assert words([True] * 7) == "Every day"
    assert words([False, False, False, False, False, True, True]) == "Sat, Sun"
    assert words([True, False, True, False, True, False, False]) == "Mon, Wed, Fri"
    assert words([False] * 7) == ""


def test_item_level_follows_your_gear():
    guild = Guild(M)
    bob = guild["Bob"]
    gear(bob, 55)
    profile(bob)
    guild.run(2)
    gear(bob, 62)
    bob.run('WarcrestDB.ilvlSharedAt = 0')
    bob.fire("PLAYER_EQUIPMENT_CHANGED", 5, True)
    guild.run(30)
    assert guild["Alice"].ns.MemberProfile("Bob").ilvl == 62


def test_birthdays_are_celebrated_once():
    guild = Guild(M)
    bob = guild["Bob"]
    today = bob.lua.eval('date("%m-%d")')
    profile(bob, bday=today)
    guild.run(2)
    for c in guild.clients.values():
        c.login()
    guild.run(30)
    assert guild["Alice"].said("It's Bob's birthday today!")
    assert bob.said("Happy birthday from your guild!")
    guild.run(600)
    assert guild["Alice"].said("birthday") == []          # once


def test_anniversaries():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.login()
    guild.run(30)
    alice.run('WarcrestDB.firstSeen.cara = time() - 365 * 86400')
    guild.run(310)
    assert alice.said("Cara has been in the guild for a year!")
    assert all(c.errors() == [] for c in guild.clients.values())


def test_item_level_waits_for_the_game_to_load_your_gear():
    guild = Guild(M)
    bob = guild["Bob"]
    gear(bob, 60)
    assert bob.ns.MyItemLevel() == 60
    bob.run('itemLevels["item5"] = nil')          # one item not loaded yet
    assert bob.ns.MyItemLevel() == 0             # unknown, rather than too low


def test_a_profile_reaches_someone_who_was_offline_without_an_officer():
    # No officer online: the profile still gets to a guildmate who logs in later.
    guild = Guild([("Alice", 1), ("Bob", 3, "PRIEST"), ("Cara", 3)])
    guild.set_online("Alice", False)
    guild.set_online("Cara", False)
    bob, cara = guild["Bob"], guild["Cara"]
    gear(bob, 60)
    profile(bob)
    guild.run(5)
    assert cara.ns.MemberProfile("Bob") is None      # Cara was offline
    guild.set_online("Cara", True)
    cara.login()
    guild.run(120)
    p = cara.ns.MemberProfile("Bob")
    assert p is not None and p.spec == "Holy"
    profiles = cara.ns.MemberProfiles()
    assert [profiles[i].name for i in range(1, len(profiles) + 1)] == ["Bob"]


def test_an_officer_with_fewer_entries_still_fills_the_gaps():
    # Cara has many entries of her own; Alice (officer) has fewer, but some Cara lacks.
    guild = Guild([("Alice", 1), ("Bob", 3, "PRIEST"), ("Cara", 3)])
    guild.set_online("Cara", False)
    bob, cara = guild["Bob"], guild["Cara"]
    gear(bob, 60)
    profile(bob)
    guild.run(5)
    guild.set_online("Bob", False)
    for i in range(30):   # Cara's own record is bigger than Alice's
        cara.ns.db.ledger["Cara:%d:x" % i] = cara.lua.eval('{ id = "Cara:%d:x", t = %d, a = "Cara", k = "GS", ref = "x", status = "going" }'
                                                          % (i, int(guild.clock) - 100))
    cara.ns.ReindexLedger()
    guild.set_online("Cara", True)
    cara.login()
    guild.run(120)
    assert cara.ns.MemberProfile("Bob") is not None


def test_new_members_and_birthdays_this_week_on_home():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    in_two = bob.lua.eval('date("%m-%d", time() + 2 * 86400)')
    profile(bob, bday=in_two)
    guild.run(2)
    for c in guild.clients.values():
        c.login()
    guild.run(30)
    now = int(alice.lua.eval("GetServerTime()"))
    alice.lua.eval("""function(ns, now)
      ns.db.buddiesFrom = now - 30 * 86400
      ns.db.firstSeen[ns.Key("Bob")] = now - 60 * 86400
      ns.db.firstSeen[ns.Key("Cara")] = now - 2 * 86400
      ns.db.ledger = ns.db.ledger
    end""")(alice.ns, now)
    new = alice.ns.NewMembers(7)
    assert [new[i].name for i in range(1, len(new) + 1)] == ["Cara"]
    bdays = alice.ns.UpcomingBirthdays(7)
    assert len(bdays) == 1 and bdays[1].name == "Bob" and bdays[1].inDays == 2
    alice.ns.OpenPanel("home")
    assert alice.errors() == []


def test_shared_play_days_and_profile_note_on_the_roster():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    profile(alice, days=[False, False, True, True, False, False, True])
    profile(bob, days=[False, False, True, True, True, False, False], note="Loves Strat")
    guild.run(3)
    assert alice.ns.SharedPlayDays("Alice", "Bob") == "Wed, Thu"
    profile(bob, days=[True, False, False, False, False, False, False], note="Loves Strat")
    guild.run(3)
    assert alice.ns.SharedPlayDays("Alice", "Bob") is None
    m = [x for x in alice.ns.GetRoster().values() if x.name.startswith("Bob")][0]
    assert '"Loves Strat"' in alice.ns.RosterTooltip(m)
    alice.ns.ShowPlayerCard("Bob")
    assert not alice.errors()


def test_an_old_profile_is_flagged_on_home():
    guild = Guild(M)
    bob = guild["Bob"]
    assert not bob.ns.ProfileIsOld()
    profile(bob)
    guild.run(2)
    assert not bob.ns.ProfileIsOld()
    now = int(bob.lua.eval("GetServerTime()"))
    assert bob.ns.ProfileIsOld(now + 61 * 86400)
    bob.ns.db.started.dismissed = True
    guild.jump(61 * 86400)
    bob.ns.OpenPanel("home")
    assert not bob.errors()
