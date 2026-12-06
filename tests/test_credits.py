"""The Credits page, from the button above Settings."""
from harness import Guild


def test_credits_page():
    guild = Guild([("Alice", 1), ("Bob", 3)])
    bob = guild["Bob"]
    bob.ns.OpenPanel("credits")
    bob.ns.RefreshPanel()
    names = [bob.ns.CREDITS[i][1] for i in range(1, len(bob.ns.CREDITS) + 1)]
    assert "Sathryus Wraithblade" in names
    who = {bob.ns.CREDITS[i][1]: bob.ns.CREDITS[i][2] for i in range(1, len(bob.ns.CREDITS) + 1)}
    assert who["Sathryus Wraithblade"] == "Main tester and helper"
    assert not bob.errors()
