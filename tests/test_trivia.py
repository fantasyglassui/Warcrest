"""Guild trivia: fun facts from the guild's own history, one a day on Home."""
from harness import Guild
from render import Renderer
from test_render import walk_text

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def add(client, t, victim, killers):
    client.ns.MergeKill(client.lua.eval('{ t = %d, kind = "kill_world", victim = "%s", zone = "STV", killers = { %s } }'
                                        % (t, victim, ",".join('"%s"' % k for k in killers))))


def test_facts_from_kills_and_home_shows_one():
    guild = Guild(M)
    alice = guild["Alice"]
    assert alice.ns.TriviaOfTheDay() is None
    t = int(guild.clock) - 3 * 86400
    for i in range(4):
        add(alice, t + i * 600, "Grak", ["Bob"])
    add(alice, t + 86400, "Zug", ["Cara"])
    facts = list(alice.ns.GuildTrivia().values())
    assert any(f.startswith("Most kills in one day: Bob, 4 on ") for f in facts)
    assert "The enemy we've killed most: Grak, 4 times." in facts
    alice.ns.db.welcomed = True
    alice.ns.OpenPanel("home")
    alice.ns.RefreshPanel()
    rd = Renderer(alice)
    texts = "\n".join(str(fs["_GetText"] or "") for fs in walk_text(rd, alice.lua.eval("WarcrestPanel")))
    assert "DID YOU KNOW?" in texts.upper()
    assert not alice.errors()
