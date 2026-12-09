"""The guild's welcome message and rules, written by officers."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def test_welcome_once_for_new_members_and_rules_in_help():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    assert bob.ns.UnreadWelcome() is None
    assert not bob.ns.SetGuildText("welcome", "hi")          # members can't
    alice.run('SlashCmdList.WARCREST("welcome set Welcome to the Imperium! Raids Wed and Sun, ask Alice anything.")')
    alice.run('SlashCmdList.WARCREST("rules set Be nice. No ninja looting.")')
    guild.run(3)
    w = bob.ns.UnreadWelcome()
    assert w and w.text == "Welcome to the Imperium! Raids Wed and Sun, ask Alice anything."
    assert alice.ns.UnreadWelcome() is None                   # officers wrote it
    assert len(list(bob.ns.Quotes().values())) == 0           # texts aren't quotes
    bob.ns.db.welcomed = True
    bob.ns.OpenPanel("home")
    bob.ns.RefreshPanel()
    bob.ns.MarkWelcomeRead()
    assert bob.ns.UnreadWelcome() is None
    # A new welcome is shown again.
    alice.ns.SetGuildText("welcome", "New text")
    guild.run(3)
    assert bob.ns.UnreadWelcome().text == "New text"
    bob.run('SlashCmdList.WARCREST("rules")')
    lines = bob.said()
    assert any("Guild rules: Be nice. No ninja looting." in x for x in lines)
    assert bob.ns.GuildText("rules").by == "Alice"
    # /wc welcome still opens Getting started, and says the welcome too.
    bob.run('SlashCmdList.WARCREST("welcome")')
    lines = bob.said()
    assert any("Welcome message: New text" in x for x in lines)
    assert bob.ns.UnreadWelcome() is None
    # Clearing.
    alice.ns.SetGuildText("rules", "")
    guild.run(3)
    assert bob.ns.GuildText("rules") is None
    bob.ns.ShowHelp(1)
    for c in (alice, bob):
        assert not c.errors()
