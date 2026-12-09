"""4.8.0: bad numbers and forged records are refused, and the send queue
only drops messages when you've really left or changed guild."""
from harness import Guild

MEMBERS = [("Gm", 0), ("Alice", 1), ("Bob", 3), ("Cara", 3)]


def raw(client, text, sender="Alice-Realm"):
    client.ns.HandleAddonMessage("TheImperium", text, "GUILD", sender)


def dk(client, name):
    return client.ns.Balance(name)


def test_good_record_is_kept():
    guild = Guild(MEMBERS)
    t = guild["Bob"].lua.eval("GetServerTime()") - 60
    raw(guild["Bob"], "X^Alice:%d:1^%d^Alice^DK^10^Cara^Good" % (t, t))
    guild.run(1)
    assert dk(guild["Bob"], "Cara") == 10


def test_forged_or_broken_records_are_refused():
    guild = Guild(MEMBERS)
    bob = guild["Bob"]
    t = bob.lua.eval("GetServerTime()") - 60
    raw(bob, "X^Gm:%d:1^%d^Alice^DK^10^Cara^Not her id" % (t, t))       # id names someone else
    raw(bob, "X^Alice:%d:2^%d^Alice^DK^10^Cara^Wrong time" % (t - 5, t))  # id and time disagree
    raw(bob, "X^Alice:%d:3^%d^Alice^DK^nan^Cara^Not a number" % (t, t))
    raw(bob, "X^Alice:%d:4^%d^Alice^DK^inf^Cara^Infinite" % (t, t))
    future = t + 3600
    raw(bob, "X^Alice:%d:5^%d^Alice^DK^10^Cara^From the future" % (future, future))
    guild.run(6)
    assert dk(bob, "Cara") == 0
    assert bob.errors() == []


def test_a_name_twice_gets_dkp_once():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    alice.ns.AwardDKP(alice.lua.table_from(["Cara", "Cara", "Bob"]), 10, "Test")
    guild.run(3)
    assert dk(guild["Bob"], "Cara") == 10 and dk(guild["Bob"], "Bob") == 10


def test_messages_queued_before_the_guild_name_loads_still_go():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    # Just after login the game doesn't know your guild's name yet.
    alice.run("realGuildInfo = GetGuildInfo; GetGuildInfo = function() return nil end")
    alice.ns.QueueTo("Bob", "KX", 1)
    alice.run("GetGuildInfo = realGuildInfo")
    guild.run(5)
    assert any(m[0] == "Alice" and m[3].startswith("KX^") for m in guild.sent)


def test_messages_are_dropped_after_changing_guild():
    guild = Guild(MEMBERS)
    alice = guild["Alice"]
    alice.ns.QueueTo("Bob", "KX", 1)
    alice.run('GUILD_NAME = "Night Watch"')
    guild.run(5)
    assert not any(m[0] == "Alice" and m[3].startswith("KX^") for m in guild.sent)


def test_report_says_how_the_shared_record_synced():
    from harness import Guild as G
    guild = G([("Alice", 1), ("Bob", 3)])
    alice, bob = guild["Alice"], guild["Bob"]
    days, last = bob.ns.LedgerSyncStats()
    assert last is None
    guild.set_online("Bob", False)
    alice.ns.CreateRaid("Molten Core", int(guild.clock) + 3600, "")
    guild.run(2)
    guild.set_online("Bob", True)
    bob.login()
    guild.run(90)
    days, last = bob.ns.LedgerSyncStats()
    assert last is not None and last["with"] == "Alice" and last.asked >= 1 and days >= 1
    report = bob.ns.BugReport()
    assert "last compared with Alice" in report
    # The settings new in 5.5 show too, so problems with them are easier to find.
    bob.ns.MuteSoundsFor(600)
    line = [l for l in report.splitlines() if l.startswith("5.5 settings:")][0]
    assert "hold while AFK on" in line and "wanted gap 1 min" in line
    assert "sounds muted on" in [l for l in bob.ns.BugReport().splitlines() if l.startswith("5.5 settings:")][0]


def test_a_broken_tooltip_or_page_is_noted_not_thrown():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.run("WARCREST_STRICT = nil")          # as in the game
    alice.lua.eval("""function(ns)
      local b = ns.UI.Button(UIParent, "Test", 80)
      ns.UI.Tooltip(b, "Title", function() error("boom") end)
      b:GetScript("OnEnter")(b)
    end""")(alice.ns)
    assert "tooltip:" in alice.ns.BugReport() and "boom" in alice.ns.BugReport()
    assert alice.ns.Guarded("x", lambda: None) is None
