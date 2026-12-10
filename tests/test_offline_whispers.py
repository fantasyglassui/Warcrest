"""A guildmate who just logged off isn't whispered, and the game's
"No player named ... is currently playing" for Warcrest's own whispers is hidden."""
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def test_gone_offline_stops_whispers_at_once():
    guild = Guild(M)
    alice = guild["Alice"]
    # Alice's roster still says Bob is online, and something is queued for him.
    alice.ns.QueueTo("Bob", "WBQ")
    alice.ns.QueueTo("Bob", "WBQ")
    before = alice.ns.QueueSize()
    alice.fire("CHAT_MSG_SYSTEM", "Bob has gone offline.")
    assert alice.ns.QueueSize() == before - 2
    assert alice.ns.Member("Bob").online is False
    assert alice.ns.WhisperName("Bob") is None
    assert alice.errors() == []


def test_the_games_echo_is_hidden_only_for_our_whispers():
    guild = Guild(M)
    alice = guild["Alice"]
    alice.ns.NoteWhispered("Bambo-Dreadborne")
    show = alice.lua.eval("ShowChat")
    assert show("CHAT_MSG_SYSTEM", "No player named 'Bambo Dreadborne' is currently playing.") is None
    # Someone Warcrest never whispered: the line stays (it's from a whisper you typed).
    assert show("CHAT_MSG_SYSTEM", "No player named 'Grak' is currently playing.") is not None
    # Other system messages are left alone.
    assert show("CHAT_MSG_SYSTEM", "Bambo Dreadborne has gone offline.") is not None
