"""The new-member welcome: rules to accept, raids, the guild's Discord."""
from harness import Guild


def test_new_member_sees_the_welcome_and_accepts_the_rules():
    guild = Guild([("Gm", 0), ("Newbie", 4)])
    gm, new = guild["Gm"], guild["Newbie"]
    gm.ns.SetGuildText("welcome", "Welcome aboard!")
    gm.ns.SetGuildText("rules", "Be kind. Sign up for raids.")
    gm.run('SlashCmdList.WARCREST("guilddiscord set https://discord.gg/AbCdE")')
    gm.ns.CreateRaid("Molten Core", gm.lua.eval("time()") + 86400, "")
    guild.run(3)
    assert new.ns.NeedsNewMemberWelcome()
    w = new.ns.ShowNewMemberWelcome()
    body = w.body.GetText(w.body)
    assert "Welcome aboard!" in body and "Be kind" in body and "Molten Core" in body
    assert w.discord.IsShown(w.discord)
    assert new.ns.GuildText("discord").text == "https://discord.gg/AbCdE"   # case kept
    assert w.accept.IsShown(w.accept)
    assert gm.ns.NewMembersWithoutRules().values() is not None
    w.accept.GetScript(w.accept, "OnClick")(w.accept)
    guild.run(3)
    assert gm.ns.AcceptedRules("Newbie")
    assert not new.ns.NeedsNewMemberWelcome()
    for c in guild.clients.values():
        assert c.errors() == []


def test_changed_rules_need_accepting_again():
    guild = Guild([("Gm", 0), ("Bob", 4)])
    gm, bob = guild["Gm"], guild["Bob"]
    gm.ns.SetGuildText("rules", "Rule one.")
    guild.run(3)
    bob.ns.AcceptRules()
    guild.run(3)
    assert gm.ns.AcceptedRules("Bob")
    gm.ns.SetGuildText("rules", "Rule one. Rule two.")
    guild.run(3)
    assert not gm.ns.AcceptedRules("Bob")



def test_mentors_earn_achievements():
    guild = Guild([("Gm", 0), ("Mentor", 3)])
    client = guild["Mentor"]
    ns = client.ns
    # Three new members seen through their first two weeks.
    client.lua.eval("function(ns) ns.MentoredTimes = function() local t = GetServerTime() return { t - 300, t - 200, t - 100 } end end")(ns)
    client.lua.eval("function(ns) ns.LedgerAdd('TY', { who = 'Gm', why = '' }) end")(ns)   # anything that refreshes the cache
    assert ns.HasAchievement("Mentor", "mentor1")
    assert ns.HasAchievement("Mentor", "mentor3")
    assert not ns.HasAchievement("Mentor", "mentor8")
    assert ns.Achievement("mentor3").title == "the Mentor"
