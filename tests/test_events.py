"""Guild events: any member makes one, guildmates answer, get reminded, and
whoever made it can invite, take attendance and cancel."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3), ("Dan", 3)]
HOUR = 3600


def make(guild, who="Bob", etype="pvp", title="Tarren Mill raid", in_hours=2, mins=90):
    c = guild[who]
    e = c.ns.CreateGuildEvent(etype, title, int(guild.clock) + int(in_hours * HOUR), "Bring pots", mins)
    guild.run(2)
    return e


def test_any_member_makes_an_event_and_guildmates_answer():
    guild = Guild(M)
    e = make(guild)
    assert e is not None
    alice, cara = guild["Alice"], guild["Cara"]
    assert [x.title for x in alice.ns.GuildEvents().values()] == ["Tarren Mill raid"]
    assert alice.said("New guild event from Bob")         # guildmates hear about it
    assert guild["Bob"].said("New guild event") == []      # not the one who made it
    alice.ns.EventSignUp(e.id, "going")
    cara.ns.EventSignUp(e.id, "maybe")
    guild["Dan"].ns.EventSignUp(e.id, "no")
    guild.run(2)
    counts = guild["Bob"].ns.EventCounts(e.id)
    assert (counts.going, counts.maybe, counts.no) == (1, 1, 1)
    cara.ns.EventSignUp(e.id, "going")                     # changing your answer: the latest counts
    guild.run(2)
    assert guild["Bob"].ns.EventCounts(e.id).going == 2


def test_only_the_maker_or_an_officer_can_cancel():
    guild = Guild(M)
    e = make(guild)
    guild["Cara"].ns.CancelGuildEvent(e.id)               # not hers
    guild.run(2)
    assert len(guild["Dan"].ns.GuildEvents()) == 1
    assert guild["Cara"].said("Only whoever made the event")
    # Even sent by hand, a cancel from someone else doesn't count.
    guild["Cara"].ns.LedgerAdd("GX", guild["Cara"].lua.eval('{ ref = "%s" }' % e.id))
    guild.run(2)
    assert len(guild["Dan"].ns.GuildEvents()) == 1
    guild["Alice"].ns.CancelGuildEvent(e.id)              # an officer can
    guild.run(2)
    assert len(guild["Dan"].ns.GuildEvents()) == 0


def test_reminder_before_it_starts_for_those_going():
    guild = Guild(M)
    e = make(guild, in_hours=0.5)
    guild["Alice"].ns.EventSignUp(e.id, "going")
    guild["Dan"].ns.EventSignUp(e.id, "no")
    guild.run(20 * 60)
    assert guild["Alice"].said("Tarren Mill raid starts at")
    assert guild["Dan"].said("starts at") == []
    assert guild["Cara"].said("starts at") == []


def test_attendance_is_the_makers_group_and_counts_for_members():
    guild = Guild(M)
    e = make(guild)
    bob = guild["Bob"]
    assert bob.ns.TakeEventAttendance(e.id) is None       # not in a group yet
    assert bob.said("Group up with everyone")
    bob.set_raid(["Bob", "Alice", "Cara"])
    assert bob.ns.TakeEventAttendance(e.id) == 3
    guild.run(2)
    came = guild["Dan"].ns.EventAttended(e.id)
    assert sorted(came.keys()) == ["alice", "bob", "cara"]
    assert guild["Dan"].ns.EventsAttended("Alice") == 1
    assert guild["Dan"].ns.EventsAttended("Dan") == 0
    # Someone else can't take attendance for it.
    guild["Dan"].set_raid(["Dan"])
    assert guild["Dan"].ns.TakeEventAttendance(e.id) is None


def test_invite_everyone_going():
    guild = Guild(M)
    e = make(guild)
    for n in ("Alice", "Cara"):
        guild[n].ns.EventSignUp(e.id, "going")
    guild["Dan"].ns.EventSignUp(e.id, "no")
    guild.run(2)
    assert guild["Bob"].ns.InviteEventGoing(e.id) == 2
    assert guild["Bob"].said("Inviting 2 members going to Tarren Mill raid")


def test_events_show_on_the_calendar_and_errors_stay_away():
    guild = Guild(M)
    make(guild, etype="worldboss", title="Kazzak")
    for c in guild.clients.values():
        assert c.errors() == []


def test_events_as_text_for_discord():
    guild = Guild(M)
    e = make(guild)
    alice = guild["Alice"]
    alice.ns.EventSignUp(e.id, "going")
    guild["Cara"].ns.EventSignUp(e.id, "maybe")
    guild.run(2)
    text = alice.ns.EventText(alice.ns.GuildEvent(e.id))
    assert text.startswith("**Tarren Mill raid** - ") and "(2 h)" in text
    assert "Going (1): Alice. Maybe: Cara. Bring pots" in text
    alice.ns.CreateRaid("Molten Core", int(guild.clock) + 5 * 3600, "")
    guild.run(2)
    sched = alice.ns.ScheduleText(14).splitlines()
    assert sched[0].endswith("the next 14 days")
    assert sched[1].startswith("- **Tarren Mill raid**") and sched[2].startswith("- **Molten Core**")
    alice.ns.OpenPanel("events")
    alice.ns.OpenPanel("calendar")
    assert not alice.errors()


def test_weekly_events_and_templates():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    t = int(guild.clock) + 3600
    starts = bob.lua.table_from([t + i * 7 * 86400 for i in range(4)])
    first, made = bob.ns.CreateGuildEvents("pvp", "Tarren Mill raid", starts, "Meet at Southshore", 90)
    guild.run(3)
    assert made == 4 and first.title == "Tarren Mill raid"
    titles = [e.title for e in cara.ns.GuildEvents().values()]
    assert titles.count("Tarren Mill raid") == 4
    # Templates are kept on your computer, newest first, one per name.
    assert not bob.ns.SaveEventTemplate(bob.lua.eval('{ title = "" }'))
    assert bob.ns.SaveEventTemplate(bob.lua.eval('{ etype = "pvp", title = "Tarren Mill raid", time = "21:00", mins = 90, notes = "x" }'))
    assert bob.ns.SaveEventTemplate(bob.lua.eval('{ etype = "nonsense", title = "Kazzak", time = "19:00", mins = 60, notes = "" }'))
    assert bob.ns.SaveEventTemplate(bob.lua.eval('{ etype = "pvp", title = "Tarren Mill raid", time = "20:00", mins = 120, notes = "y" }'))
    tpl = list(bob.ns.EventTemplates().values())
    assert [x.title for x in tpl] == ["Tarren Mill raid", "Kazzak"] and tpl[0].time == "20:00" and tpl[1].etype == "other"
    bob.ns.UI.NewGuildEvent()
    bob.ns.RefreshPanel()
    assert not bob.errors()


def test_calendar_weeks_can_start_on_monday():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.ns.OpenPanel("calendar")
    bob.ns.RefreshPanel()
    heads = bob.lua.eval("function(ns) local h = ns.UI.RaidCalendar.heads return h[1]:GetText() end")(bob.ns)
    assert heads == "SUN"
    bob.run('SlashCmdList.WARCREST("monday")')
    bob.ns.RefreshPanel()
    heads = bob.lua.eval("function(ns) local h = ns.UI.RaidCalendar.heads return h[1]:GetText() .. h[7]:GetText() end")(bob.ns)
    assert heads == "MONSUN"
    assert not bob.errors()
