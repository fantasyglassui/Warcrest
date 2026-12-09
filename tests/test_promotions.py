"""Promotion suggestions: members who meet your rules are listed on the Roster."""
from harness import Guild

DAY = 86400


def ready(c, m):
    r = c.ns.ReadyForPromotion(m)
    return r[0] if isinstance(r, tuple) else r


def test_ready_for_promotion_by_your_rules():
    guild = Guild([("Gm", 0), ("Alice", 1), ("Bob", 4), ("Cara", 4)])
    gm = guild["Gm"]
    for c in guild.clients.values():
        c.login()
    guild.run(15)
    now = int(gm.lua.eval("GetServerTime()"))
    gm.lua.eval("""function(ns, now)
      ns.db.firstSeen[ns.Key("Bob")] = now - 40 * 86400
      ns.db.firstSeen[ns.Key("Cara")] = now - 3 * 86400
    end""")(gm.ns, now)
    # Days and rep only.
    gm.ns.SetPromoRules(30, 0, 1)
    rows = gm.ns.RosterRows(gm.ns.GetRoster(), "", True)
    bob = [m for m in rows.values() if m.name.startswith("Bob")][0]
    cara = [m for m in rows.values() if m.name.startswith("Cara")][0]
    ok, have = gm.ns.ReadyForPromotion(bob)
    assert ok and have.days >= 40
    assert not ready(gm, cara)
    assert "Ready for promotion" in gm.ns.RosterTooltip(bob)
    # Officers are never suggested.
    alice = [m for m in rows.values() if m.name.startswith("Alice")][0]
    assert not ready(gm, alice)
    gm.ns.ShowRoster("ready")
    shown = gm.ns.RosterRows(gm.ns.GetRoster(), "", True)
    assert [m.name.split("-")[0] for m in shown.values()] == ["Bob"]
    # A raid night needed: nobody qualifies now.
    gm.ns.SetPromoRules(30, 1, 1)
    assert len(gm.ns.RosterRows(gm.ns.GetRoster(), "", True)) == 0
    assert gm.ns.PromoRulesText() == "30+ days in the guild, 1+ raid nights in 30 days, Neutral rep or better"
    gm.ns.OpenPanel("roster")
    gm.ns.ShowPromoRules()
    assert not gm.errors()


def test_last_promotion_on_the_card():
    from harness import Guild as G
    guild = G([("Alice", 1), ("Bob", 3)])
    alice = guild["Alice"]
    alice.fire("CHAT_MSG_SYSTEM", "Alice has promoted Bob to Veteran.")
    promo = alice.ns.LastPromotion("Bob")
    assert promo.rank == "Veteran" and promo.by == "Alice"
    assert alice.ns.LastPromotion("Alice") is None
    alice.ns.ShowPlayerCard("Bob")
    card = alice.lua.eval("WarcrestPlayerCard")
    lines = " ".join(card.profile[i].GetText(card.profile[i]) or "" for i in range(1, 6))
    assert "Promoted to Veteran on " in lines
