"""The 3.1 achievements: double kills, night kills, zones, grudges, rolls, attendance, full clears, alts and more."""
import time
from harness import Guild
from test_bosses import RAID, in_raid_instance, kill as boss_kill

MEMBERS = [("Alice", 1), ("Bob", 3), ("Cara", 3), ("Dan", 3), ("Eve", 3), ("Finn", 3)]


def add_kills(guild, kills):
    """kills: (killer, victim, zone, time) put straight into everyone's kill log."""
    for c in guild.clients.values():
        c.lua.eval("""function(ns, list)
          for _, k in ipairs(list) do
            table.insert(ns.db.killLog, 1, { t = k[4], victim = k[2], killers = { k[1] }, zone = k[3],
              kind = "kill_world", level = 60 })
          end
          ns.OnHistoryChanged()
        end""")(c.ns, c.lua.table_from([c.lua.table_from(list(k)) for k in kills]))
    guild.run(3)


def earned(client, name):
    return {k for k, e in client.ns.MemberAchievements(name).items() if e.t is not None}


def local_time(hour, days_ago, now):
    """A time days_ago days before now, at hour o'clock on this computer's clock."""
    d = time.localtime(now - days_ago * 86400)
    return int(time.mktime((d.tm_year, d.tm_mon, d.tm_mday, hour, 30, 0, 0, 0, -1)))


def test_double_kill_night_owl_and_globetrotter():
    guild = Guild(MEMBERS)
    now = int(guild.clock)
    day = local_time(14, 3, now)
    add_kills(guild, [("Alice", "Grim", "Duskwood", day), ("Alice", "Vex", "Duskwood", day + 8),      # double kill
                      ("Bob", "Grim", "Duskwood", day), ("Bob", "Vex", "Duskwood", day + 30),          # too slow
                      ("Cara", "Skarn", "Westfall", local_time(2, 2, now))]                            # 2:30 in the morning
             + [("Dan", "Foe%d" % i, "Zone%d" % i, day + i * 600) for i in range(15)])                 # 15 zones
    cara = guild["Cara"]
    assert "double" in earned(cara, "Alice") and "double" not in earned(cara, "Bob")
    assert "night" in earned(cara, "Cara") and "night" not in earned(cara, "Alice")
    assert "zones" in earned(cara, "Dan")
    assert cara.ns.MemberAchievements("Alice")["zones"].progress == 1


def test_grudge_match_and_hero_counts():
    guild = Guild(MEMBERS)
    now = int(guild.clock)
    add_kills(guild, [("Eve", "Grim", "Duskwood", now - 5000 + i * 900) for i in range(5)])
    got = earned(guild["Bob"], "Eve")
    assert "grudge" in got
    # Decorated and Guild Hero count everything else earned.
    progress = guild["Bob"].ns.MemberAchievements("Eve")
    metas = {"decorated", "hero", "meta50", "meta75", "meta100"}
    assert progress["hero"].progress == len(set(got) - metas)


def test_full_clear_needs_every_boss_within_a_week():
    guild = Guild(MEMBERS, raid=RAID)
    in_raid_instance(guild, "Onyxia's Lair")       # 1 boss
    boss_kill(guild, 1084, "Onyxia")
    assert "clear" in earned(guild["Bob"], "Finn")
    in_raid_instance(guild, "Barrow Deeps")         # 8 bosses: only 2 down
    boss_kill(guild, 3001, "Gravewarden Ulric")
    boss_kill(guild, 3002, "The Hollow King")
    progress = guild["Bob"].ns.RaidProgress()
    assert any(r.raid == "Barrow Deeps" and r.killed == 2 for r in progress.values())


def test_perfect_attendance():
    guild = Guild(MEMBERS, raid=["Alice", "Bob", "Cara"])
    a = guild["Alice"].ns
    # Four raid nights last month, Bob at all of them, Cara at three.
    guild["Alice"].lua.eval("""function(ns, now)
      local d = date("*t", now)
      local first = time({ year = d.year, month = d.month - 1, day = 3, hour = 20 })
      for i = 0, 3 do
        local s = ns.LedgerAdd("RS", { ref = "", onTime = 0, hourly = 0, title = "Hyjal Summit", boss = 0 })
        s.t = first + i * 7 * 86400
        local who = i == 3 and "Alice,Bob" or "Alice,Bob,Cara"
        local at = ns.LedgerAdd("AT", { ref = s.id, names = who, how = "raid" })
        at.t = s.t
      end
    end""")(a, int(guild.clock))
    guild.run(3)
    alice = guild["Alice"]
    assert "perfect" in earned(alice, "Bob")
    assert "perfect" not in earned(alice, "Cara")


def test_new_tabs_show_without_errors():
    from render import Renderer, demo_guild
    guild, me = demo_guild()
    for view in ("pvp", "hunt", "raid", "loot", "social", "guild"):
        me.ns.OpenPanel("achievements", view)
    assert len(me.ns.ACHIEVEMENTS) == 377
    assert not me.errors()


def test_rarest_achievements_showcase_on_the_card():
    guild = Guild(MEMBERS)
    now = int(guild.clock)
    day = local_time(14, 3, now)
    # Everyone gets a first kill; only Alice has a double kill and a night kill.
    add_kills(guild, [(n, "Foe" + n, "Duskwood", day + i * 900) for i, n in enumerate(["Bob", "Cara", "Dan", "Eve"])]
              + [("Alice", "Grim", "Duskwood", day), ("Alice", "Vex", "Duskwood", day + 8),
                 ("Alice", "Skarn", "Westfall", local_time(2, 2, now))])
    bob = guild["Bob"]
    rare = list(bob.ns.RarestAchievements("Alice", 3).values())
    assert len(rare) == 3
    ids = [a.id for a in rare]
    assert "double" in ids and "night" in ids
    assert all(a.holders == 1 for a in rare[:2])
    assert len(list(bob.ns.RarestAchievements("Bob", 2).values())) <= 2
    bob.ns.ShowPlayerCard("Alice")
    card = bob.lua.eval("WarcrestPlayerCard")
    lines = [card.profile[i].GetText(card.profile[i]) or "" for i in range(1, 6)]
    assert any(line.startswith("Rarest: ") for line in lines)
    assert not bob.errors()


def test_nearly_done_on_your_achievements():
    guild = Guild(MEMBERS)
    now = int(guild.clock)
    day = local_time(14, 3, now)
    add_kills(guild, [("Alice", "Foe%d" % i, "Duskwood", day + i * 900) for i in range(8)])
    alice = guild["Alice"]
    near = list(alice.ns.NearlyDone("Alice", 3).values())
    assert near and all(n.progress < n.goal for n in near)
    ratios = [n.progress / n.goal for n in near]
    assert ratios == sorted(ratios, reverse=True)
    alice.ns.OpenPanel("achievements")
    panel = alice.lua.eval("WarcrestPanel")
    assert panel.subheading.GetText(panel.subheading).startswith("Nearly done: ")
    assert not alice.errors()


def test_rare_achievements_are_marked():
    members = [("Alice", 1)] + [("M%d" % i, 3) for i in range(21)]
    guild = Guild(members)
    now = int(guild.clock)
    day = local_time(14, 3, now)
    alice = guild["Alice"]
    alice.lua.eval("""function(ns, t)
      table.insert(ns.db.killLog, 1, { t = t, victim = "Grim", killers = { "Alice" }, zone = "Duskwood", kind = "kill_world", level = 60 })
      table.insert(ns.db.killLog, 1, { t = t + 8, victim = "Vex", killers = { "Alice" }, zone = "Duskwood", kind = "kill_world", level = 60 })
      ns.OnHistoryChanged()
    end""")(alice.ns, day)
    guild.run(3)
    have, members_n = alice.ns.AchievementHolders("double")
    assert (have, members_n) == (1, 22)
    assert alice.ns.IsRareAchievement("double")
    assert not alice.ns.IsRareAchievement("level")       # everyone is level 60
    n = alice.ns.TitleCount("Alice")
    assert n >= 1                                        # Max Level gives a title
    alice.ns.ShowPlayerCard("Alice")
    got = alice.lua.eval("""function()
      local out = {}
      GameTooltip.AddLine = function(_, text) out[#out + 1] = text end
      local b = WarcrestPlayerCard.achievements
      b:GetScript("OnEnter")(b)
      return table.concat(out, "\\n")
    end""")()
    assert ("%d title" % n) in got
    both, only_a, only_b = alice.ns.CompareAchievements("Alice", "M1")
    assert only_a >= 1 and only_b == 0 and both >= 1      # Alice has the double kill
    alice.ns.ShowPlayerCard("M1")
    got = alice.lua.eval("""function()
      local out = {}
      GameTooltip.AddLine = function(_, text) out[#out + 1] = text end
      local b = WarcrestPlayerCard.achievements
      b:GetScript("OnEnter")(b)
      return table.concat(out, "\\n")
    end""")()
    assert "You both have" in got
    alice.ns.OpenPanel("achievements")
    alice.ns.RefreshPanel()
    assert not alice.errors()


def test_help_and_thanks_achievements():
    guild = Guild(MEMBERS)
    alice, bob = guild["Alice"], guild["Bob"]
    # Bob answers 5 calls in one week (each call ends with an HL record naming who came).
    for i in range(5):
        alice.ns.LedgerAdd("HL", alice.lua.eval('{ ref = "Alice:%d", zone = "STV", names = "Bob" }' % i))
        guild.run(1)
        guild.jump(3600)
    guild.run(3)
    got = earned(guild["Cara"], "Bob")
    assert "helpweek" in got and "help10" not in got
    assert guild["Cara"].ns.MemberAchievements("Bob")["help10"].progress == 5
    # Thanked 10 times (once a day each, so over a few days).
    for day in range(2):
        for who in ("Alice", "Cara", "Dan", "Eve", "Finn"):
            guild[who].ns.Thank("Bob", "carry")
            guild.run(1)
        guild.jump(86400)
    guild.run(3)
    assert "thanked10" in earned(guild["Dan"], "Bob")


def test_share_an_achievement_in_chat():
    guild = Guild(MEMBERS)
    now = int(guild.clock)
    day = local_time(14, 3, now)
    add_kills(guild, [("Alice", "Foe%d" % i, "Duskwood", day + i * 900) for i in range(4)])
    alice = guild["Alice"]
    assert alice.ns.AchievementShareText("kills3", "Alice").startswith("[")
    assert ": earned " in alice.ns.AchievementShareText("kills3", "Alice")
    assert alice.ns.AchievementShareText("kill5", "Alice").endswith(": 4 / 10")
    alice.run("chatOpened = nil; ChatFrameUtil.OpenChat = function(t) chatOpened = t end; ChatFrameUtil.InsertLink = function() return false end")
    assert alice.ns.ShareAchievement("kill5")
    assert alice.lua.eval("chatOpened").endswith("4 / 10")


def test_new_titles_on_homes_news():
    guild = Guild(MEMBERS)
    now = int(guild.clock)
    add_kills(guild, [("Cara", "Skarn", "Westfall", now - 3600)])     # First Blood; then a night kill
    add_kills(guild, [("Cara", "Grim", "Westfall", local_time(2, 1, now))])
    news = [n.text for n in guild["Bob"].ns.HomeNews().values()]
    text = "\n".join(news)
    assert "Cara earned the title |cffe0b94cShould Be Asleep|r" in text


def test_find_achievements_by_word():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    found = list(alice.ns.FindAchievements("rampage").values())
    assert found and all(isinstance(x, str) for x in found)
    assert len(list(alice.ns.FindAchievements("").values())) == 0
    alice.run('SlashCmdList.WARCREST("ach thanked")')
    lines = alice.said()
    assert any("1 achievement matches" in x for x in lines) and any("Thanked: " in x for x in lines)
    alice.run('SlashCmdList.WARCREST("ach zzzz")')
    assert alice.said("No achievement matches")


def test_achievement_alerts_from_friends_only():
    guild = Guild(MEMBERS)
    alice, bob = guild["Alice"], guild["Bob"]
    assert alice.ns.AchievementFromFriend("Bob")           # everyone, by default
    alice.run('SlashCmdList.WARCREST("achfriends")')
    assert alice.ns.db.achFriendsOnly
    assert not alice.ns.AchievementFromFriend("Bob")
    assert alice.ns.AchievementFromFriend("Alice")
    # Grouped with Bob this week (both report it): he counts.
    start = int(guild.clock) - 1800
    alice.ns.LedgerAdd("GR", alice.lua.eval('{ from = %d, mins = 20, names = "Bob" }' % start))
    bob.ns.LedgerAdd("GR", bob.lua.eval('{ from = %d, mins = 20, names = "Alice" }' % start))
    guild.run(3)
    assert alice.ns.AchievementFromFriend("Bob")
