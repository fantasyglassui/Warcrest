"""Officer note quick fill and the Message of the Day history."""
from harness import Guild


def test_officer_note_quick_fill():
    guild = Guild([("Gm", 0), ("Bob", 4)])
    gm = guild["Gm"]
    gm.login()
    guild.run(5)
    gm.lua.eval("function() C_GuildInfo.CanEditOfficerNote = function() return true end end")()
    gm.ns.OpenPanel("roster")
    assert gm.ns.SelectRosterMember("Bob")
    gm.ns.FillOfficerNote("Alt of ")
    text = gm.ns.FillOfficerNote(False)
    assert text is not None and text.startswith("Alt of 20") and len(text) <= 31
    assert not gm.errors()


def test_motd_history_kept():
    guild = Guild([("Gm", 0)])
    gm = guild["Gm"]
    gm.login()
    gm.fire("GUILD_MOTD", "Raid at 8")       # the first one seen is only remembered
    assert len(gm.ns.MOTDHistory()) == 0
    gm.fire("GUILD_MOTD", "Raid at 8")
    gm.fire("GUILD_MOTD", "Ony tonight, bring fire resist")
    hist = gm.ns.MOTDHistory()
    assert len(hist) == 1 and hist[1].text == "Ony tonight, bring fire resist"
    assert "Message of the Day: Ony tonight" in gm.ns.DescribeAction(gm.ns.db.audit[1])
    gm.ns.OpenPanel("roster")
    assert not gm.errors()
