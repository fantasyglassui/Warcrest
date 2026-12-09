"""Buddies for new members: volunteers are asked, the first to say yes is the buddy."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3), ("Dan", 3)]
DAY = 86400


def setup():
    guild = Guild(M)
    for c in guild.clients.values():
        c.login()
    guild.run(15)
    now = int(guild.clock)
    for c in guild.clients.values():
        c.lua.eval("""function(ns, now)
          ns.db.buddiesFrom = now - 10 * 86400
          for _, n in ipairs({ "Alice", "Bob", "Cara" }) do ns.db.firstSeen[ns.Key(n)] = now - 30 * 86400 end
          ns.db.firstSeen[ns.Key("Dan")] = now - 86400
          ns.ReindexLedger()
        end""")(c.ns, now)
    return guild


def test_volunteers_are_asked_and_the_first_yes_wins():
    guild = setup()
    alice, bob, cara, dan = guild["Alice"], guild["Bob"], guild["Cara"], guild["Dan"]
    assert alice.ns.SetBuddyVolunteer(True)
    assert bob.ns.SetBuddyVolunteer(True)
    guild.run(5)
    assert sorted(cara.ns.BuddyVolunteers().values()) == ["Alice", "Bob"]
    news = list(cara.ns.NewMembersWithoutBuddy().values())
    assert [n.name for n in news] == ["Dan"]
    assert bob.ns.BuddyRequestForMe().name == "Dan"
    assert cara.ns.BuddyRequestForMe() is None          # not a volunteer
    assert bob.ns.BecomeBuddy("Dan")
    guild.run(5)
    assert not alice.ns.BecomeBuddy("Dan")              # already has one
    pair = dan.ns.MyBuddy()
    assert pair.partner == "Bob" and pair.new
    assert bob.ns.MyBuddy().partner == "Dan"
    # Bob's Home says how Dan is doing.
    bob.ns.db.welcomed = True
    bob.ns.OpenPanel("home")
    bob.ns.RefreshPanel()
    from render import Renderer
    from test_render import walk_text
    texts = "\n".join(str(fs["_GetText"] or "") for fs in walk_text(Renderer(bob), bob.lua.eval("WarcrestPanel")))
    assert "You're Dan's buddy" in texts and "Level 60, online now." in texts
    assert alice.ns.BuddyRequestForMe() is None
    assert len(list(cara.ns.NewMembersWithoutBuddy().values())) == 0
    # A few days without grouping: a nudge.
    guild.jump(4 * DAY)
    assert dan.ns.MyBuddy().nudge
    dan.ns.OpenPanel("home")
    dan.ns.RefreshPanel()
    assert len(list(cara.ns.MentoredBy("Bob").values())) == 0       # not yet
    # After two weeks it's over, and Bob is Dan's mentor.
    guild.jump(11 * DAY)
    assert dan.ns.MyBuddy() is None
    assert list(cara.ns.MentoredBy("Bob").values()) == ["Dan"]
    cara.ns.ShowPlayerCard("Bob")
    card = cara.lua.eval("WarcrestPlayerCard")
    lines = " ".join(card.profile[i].GetText(card.profile[i]) or "" for i in range(1, 6))
    assert "Mentor of 1 new member" in lines
    for c in (alice, bob, cara, dan):
        assert not c.errors()


def test_volunteering_can_be_turned_off():
    guild = setup()
    alice = guild["Alice"]
    alice.ns.SetBuddyVolunteer(True)
    assert alice.ns.IsBuddyVolunteer("Alice")
    alice.ns.SetBuddyVolunteer(False)
    assert not alice.ns.IsBuddyVolunteer("Alice")
    assert not alice.ns.SetBuddyVolunteer(False)        # no change, nothing sent


def test_buddies_grouping_earns_twice_the_rep():
    guild = Guild(M, raid=["Bob", "Dan"])
    for n in ("Bob", "Dan"):
        guild[n].login()
    guild.run(15)
    guild["Bob"].ns.BecomeBuddy("Dan")
    guild.run(5)
    guild.run(35 * 60, step=1)
    guild.set_raid([])
    guild.run(120, step=1)
    total = guild["Dan"].ns.Rep("Dan")[0]
    assert total == 2 * 30
    assert guild["Dan"].ns.Rep("Bob")[0] == guild["Bob"].ns.Rep("Bob")[0] == 2 * 30   # both of them, same everywhere


def test_say_hello_to_a_new_member_once():
    guild = setup()
    cara = guild["Cara"]
    # Dan has written something to the guild's record: he shows as new.
    guild["Dan"].ns.SetBuddyVolunteer(True)
    guild.run(5)
    assert cara.ns.HelloCandidate() == "Dan"
    cara.ns.db.welcomed = True
    cara.ns.OpenPanel("home")
    cara.ns.RefreshPanel()
    assert cara.ns.WaveHello("Dan")
    sent = cara.lua.eval("chatSent")
    assert sent[1][1] == "Welcome to the guild, Dan!" and sent[1][2] == "GUILD"
    assert cara.ns.HelloCandidate() is None
    cara.ns.RefreshPanel()
    assert not cara.errors()
