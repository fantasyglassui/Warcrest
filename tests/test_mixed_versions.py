"""5.0 and 5.5 guildmates together: what 5.5 adds (escorts, pull timers, the
quotes wall) is ignored cleanly by a 5.0 client, and everything else still syncs."""
from harness import Guild

M = [("Alice", 1, "WARRIOR", 60), ("Bob", 3, "MAGE", 60), ("Old", 3, "PRIEST", 60)]


def make_old(c):
    """Turn a client into a 5.0 one: no handlers for 5.5's messages, no QT records."""
    c.lua.eval("""function(ns)
      ns.OnMessage("EC", nil)
      ns.OnMessage("PT", nil)
      local i = 1
      while true do
        local name, v = debug.getupvalue(ns.LedgerAdd, i)
        if not name then break end
        if name == "FIELDS" then v.QT = nil end
        i = i + 1
      end
    end""")(c.ns)


def test_old_and_new_versions_sync_without_errors():
    guild = Guild(M, raid=["Alice", "Bob", "Old"])
    alice, bob, old = guild["Alice"], guild["Bob"], guild["Old"]
    make_old(old)
    for c in guild.clients.values():
        c.login()
    guild.run(10)
    # 5.5 things: a pinned quote, a pull timer, an escort call.
    alice.ns.PinQuote("Bob", "I pulled Onyxia by accident")
    alice.ns.StartPullTimer(5)
    bob.run("playerLevel = 30")
    bob.ns.AskForEscort()
    # And something both versions know: a DKP award.
    alice.ns.AwardDKP(alice.lua.table_from(["Bob", "Old"]), 10, "On time")
    guild.run(10)
    assert len(list(bob.ns.Quotes().values())) == 1
    assert len(list(old.ns.Quotes().values())) == 0              # unknown to 5.0: ignored
    assert old.lua.eval("WarcrestPullTimer") is None
    assert old.ns.Balance("Old") == alice.ns.Balance("Old") == 10  # the shared part still syncs
    for c in guild.clients.values():
        assert c.errors() == [], c.name
