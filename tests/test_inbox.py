"""News from the website, brought in by the Companion (Inbox.lua)."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]

INBOX = """WarcrestInbox = { v = 1, t = %d, guild = "%s",
  signups = {
    { raid = "%s", name = "Bob", status = "accept", role = "healer", source = "discord", t = %d },
    { raid = "%s", name = "Cara", status = "decline", role = "dps", source = "web", t = %d },
    { raid = "%s", name = "Stranger", status = "accept", role = "dps", source = "web", t = %d },
    { raid = "%s", name = "Bob", status = "maybe|bad", role = "dps", t = %d },
  },
  absences = { { name = "Cara", from = "2020-01-01", to = "2999-01-01", note = "Holiday" } },
  siteRaids = { { id = "x", title = "Naxx night", start = %d, status = "open",
    signups = { { name = "Bob", role = "healer", status = "signed" }, { name = "Alice", role = "tank", status = "tentative" } } } },
}"""


def test_website_signups_join_the_raid():
    guild = Guild(M)
    alice = guild["Alice"]
    now = int(guild.clock)
    rid = alice.ns.CreateRaid("Molten Core", now + 86400, "").id
    guild.run(3)
    guild["Cara"].ns.SignUp(rid, "accept", "dps")
    guild.run(3)
    gname = alice.ns.GuildName()
    alice.run(INBOX % (now, gname, rid, now + 10, rid, now + 20, rid, now, rid, now, now + 3600))
    alice.ns.ReloadInbox()
    rows = {s.name: s for s in alice.ns.Signups(rid)[0].values()}
    assert rows["Bob"].status == "accept" and rows["Bob"].role == "healer" and rows["Bob"].web == "discord"
    assert rows["Cara"].status == "decline"            # newer on the website than in game
    assert "Stranger" not in rows                       # not in the guild
    assert alice.ns.InboxAbsence("Cara").note == "Holiday"
    site = list(alice.ns.InboxSiteRaids().values())
    assert site[0].title == "Naxx night"
    alice.ns.OpenPanel("raids")
    alice.ns.ShowSiteRaids()
    alice.ns.ShowPlayerCard("Cara")
    assert alice.errors() == []


def test_another_guilds_inbox_is_ignored():
    guild = Guild(M)
    alice = guild["Alice"]
    now = int(guild.clock)
    alice.run(INBOX % (now, "Some Other Guild", "r", now, "r", now, "r", now, "r", now, now))
    alice.ns.ReloadInbox()
    assert alice.ns.Inbox() is None
    assert len(list(alice.ns.InboxSiteRaids().values())) == 0
