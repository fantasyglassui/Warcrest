"""The "Warcrest has a website" window: once per account, after logging in, when
nothing is in the way; /warcrest website opens it again."""
from harness import Guild


def shown(c):
    w = c.lua.eval("WarcrestAnnounce")
    return bool(w) and bool(w.IsShown(w))


def test_shows_once_after_login():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.login()
    guild.run(20)
    assert shown(alice)
    assert alice.ns.db.seenWebsiteNotice
    alice.lua.eval("WarcrestAnnounce").Hide(alice.lua.eval("WarcrestAnnounce"))
    alice.login()
    guild.run(30)
    assert not shown(alice)
    assert not alice.errors()


def test_waits_for_combat_and_dungeons():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.run("InCombatLockdown = function() return true end")
    alice.login()
    guild.run(40)
    assert not shown(alice) and not alice.ns.db.seenWebsiteNotice
    alice.run("InCombatLockdown = function() return false end")
    guild.run(20)
    assert shown(alice)
    assert not alice.errors()


def test_officers_get_the_upload_code_button():
    guild = Guild([("Alice", 0), ("Bob", 5)])
    officer = guild["Alice"].ns.ShowAnnouncement()
    member = guild["Bob"].ns.ShowAnnouncement()
    assert officer.export.IsShown(officer.export)
    assert not member.export.IsShown(member.export)


def test_slash_website_opens_it():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.run('SlashCmdList.WARCREST("website")')
    assert shown(alice)
    assert not alice.errors()
