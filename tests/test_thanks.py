"""Shout-outs: thank a guildmate; it shows on their card, they hear about it, the recap lists it."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def setup():
    guild = Guild(M)
    for c in guild.clients.values():
        c.login()
    guild.run(15)
    return guild


def test_thanks_reach_the_card_the_person_and_the_recap():
    guild = setup()
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    bob.said()
    assert alice.ns.Thank("Bob", "carry in Strat")
    guild.run(5)
    got = cara.ns.ThanksFor("Bob")
    assert len(got) == 1 and got[1]["from"] == "Alice" and got[1].why == "carry in Strat"
    assert cara.ns.ThanksText(got[1]) == 'Alice: "carry in Strat"'
    assert any('Alice thanked you: "carry in Strat"' in x for x in bob.said())
    # Once a day each, never yourself, only guildmates.
    assert not alice.ns.Thank("Bob", "again")
    assert not alice.ns.Thank("Alice")
    assert not alice.ns.Thank("Nobody")
    assert cara.ns.Thank("Bob")
    guild.run(5)
    assert len(alice.ns.ThanksFor("Bob")) == 2
    r = alice.ns.WeeklyRecap(0)
    assert r.thanks == 2
    t = alice.ns.RecapLines(r)
    lines = [t[i] for i in range(1, len(t) + 1)]
    assert any("Shout-outs: 2 thank-yous, to Bob (2)." in x for x in lines)
    # The card draws with the line and the button.
    alice.ns.ShowPlayerCard("Bob")
    alice.ns.ShowPlayerCard("Alice")
    for c in (alice, bob, cara):
        assert c.errors() == []


def test_slash_command_thanks():
    guild = setup()
    alice = guild["Alice"]
    alice.run('SlashCmdList.WARCREST("thanks Cara for the flask")')
    guild.run(5)
    got = guild["Bob"].ns.ThanksFor("Cara")
    assert len(got) == 1 and got[1].why == "for the flask"
