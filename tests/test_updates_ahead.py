"""Notes written ahead for a version not released yet stay hidden until it is."""
from harness import Guild


def body(c):
    w = c.lua.eval("WarcrestUpdates")
    return w.body.GetText(w.body)


def test_unreleased_notes_stay_hidden():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    version = alice.ns.version
    alice.ns.ShowUpdates(None)
    if alice.ns.CompareVersions(version, "5.5.0") < 0:
        assert "Version 5.5.0" not in body(alice)
    alice.ns.version = "5.5.0"
    alice.ns.ShowUpdates("5.0.0")
    assert "Version 5.5.0" in body(alice) and "Say thanks" in body(alice)
    assert not alice.errors()
