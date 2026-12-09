"""Soft reserve: an officer turns it on for a raid, members reserve items, and on
the night tooltips and the loot window say who reserved what."""
from harness import Guild

M = [("Alice", 1, "WARRIOR"), ("Bob", 3, "PRIEST"), ("Cara", 3, "MAGE"), ("Dan", 3, "ROGUE")]
SASH = "|cffa335ee|Hitem:16922::::::::60:::::|h[Leggings of Transcendence]|h|r"
HELM = "|cffa335ee|Hitem:16921::::::::60:::::|h[Halo of Transcendence]|h|r"
RING = "|cffa335ee|Hitem:19147::::::::60:::::|h[Ring of Spell Power]|h|r"


def lst(t):
    return [t[i] for i in range(1, len(t) + 1)] if t else []


def raid(guild, minutes=120, title="Molten Core"):
    ev = guild["Alice"].ns.CreateRaid(title, int(guild.clock) + minutes * 60, "")
    guild.run(2)
    return ev


def test_off_until_an_officer_turns_it_on():
    guild = Guild(M)
    ev = raid(guild)
    bob = guild["Bob"]
    ok, why = bob.ns.SoftReserve(ev.id, SASH)
    assert ok is None and why == "off"
    bob.ns.SetSoftReserve(ev.id, 2)          # not an officer: nothing happens
    guild.run(2)
    assert bob.ns.SoftReserveLimit(ev.id) == 0
    guild["Alice"].ns.SetSoftReserve(ev.id, 1)
    guild.run(2)
    assert bob.ns.SoftReserveLimit(ev.id) == 1


def test_reserves_limit_contested_and_shared():
    guild = Guild(M)
    ev = raid(guild)
    guild["Alice"].ns.SetSoftReserve(ev.id, 1)
    guild.run(2)
    bob, cara, dan = guild["Bob"], guild["Cara"], guild["Dan"]
    assert bob.ns.SoftReserve(ev.id, SASH) is True
    ok, why = bob.ns.SoftReserve(ev.id, HELM)
    assert ok is None and why == "full"           # one each
    cara.ns.SoftReserve(ev.id, SASH)
    dan.ns.SoftReserve(ev.id, RING)
    guild.run(3)
    items = lst(guild["Alice"].ns.SoftReserves(ev.id)["items"])
    assert [(it["name"], lst(it["who"])) for it in items] == [
        ("Leggings of Transcendence", ["Bob", "Cara"]),   # contested first
        ("Ring of Spell Power", ["Dan"]),
    ]
    # Changing your mind: take it back and pick another.
    bob.ns.SoftUnreserve(ev.id, 16922)
    assert bob.ns.SoftReserve(ev.id, HELM) is True
    guild.run(3)
    mine = lst(cara.ns.SoftReserves(ev.id)["byName"]["bob"])
    assert [r["name"] for r in mine] == ["Halo of Transcendence"]
    lines = lst(guild["Alice"].ns.SoftReserveLines(ev.id))
    assert lines == ["Halo of Transcendence: Bob  ·  Leggings of Transcendence: Cara  ·  Ring of Spell Power: Dan"]


def test_locked_when_the_raid_night_starts_and_shown_on_the_night():
    guild = Guild(M)
    ev = raid(guild, minutes=30)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    alice.ns.SetSoftReserve(ev.id, 2)
    guild.run(2)
    bob.ns.SoftReserve(ev.id, SASH)
    cara.ns.SoftReserve(ev.id, SASH)
    guild.run(2)
    guild.set_raid(["Alice", "Bob", "Cara"])
    alice.ns.StartRaidSession(ev.id, "Molten Core", 0, 0, 0)
    guild.run(3)
    ok, why = bob.ns.SoftReserve(ev.id, HELM)
    assert ok is None and why == "locked"
    # Tooltips and the loot window, for anyone in the raid.
    assert lst(cara.ns.ReservedBy(SASH)) == ["Bob", "Cara"]
    assert cara.ns.ReserveText(cara.ns.ReservedBy(SASH)) == "Soft reserved: Bob, Cara (they roll)"
    assert cara.ns.WishTooltipLine is not None
    cara.run('lootSlots = { "%s", "%s" }' % (SASH.replace('"', '\\"'), RING.replace('"', '\\"')))
    cara.said()
    cara.fire("LOOT_OPENED")
    said = cara.said()
    assert any("Leggings of Transcendence" in s and "Bob, Cara" in s for s in said)
    assert not any("Ring of Spell Power" in s for s in said)   # nobody reserved it
    assert cara.errors() == []
