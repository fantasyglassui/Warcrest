"""Boss fights and PvP matches lock addon chat: Warcrest holds what it has to
say and sends it when the lockdown ends, instead of losing it."""
from harness import Guild

MEMBERS = [("Gm", 0), ("Alice", 1), ("Bob", 3), ("Cara", 3)]
RAID = ["Alice", "Bob", "Cara"]
LEGS = "|cffa335ee|Hitem:2::::::::60:::::::|h[Stormrage Legguards]|h|r"


def lock(guild, on, who=None, mode=True):
    for name in (who or guild.clients):
        guild[name].lua.globals().chatLockdown = mode if on else False


def raid_night():
    guild = Guild(MEMBERS, raid=RAID)
    guild["Alice"].ns.StartRaidSession("", "Molten Core", 10, 10, 15)
    guild.run(3)
    return guild


def bal(guild, name, who="Gm"):
    return guild[who].ns.Balance(name)


def test_messages_wait_for_the_fight_to_end():
    guild = raid_night()
    alice = guild["Alice"]
    lock(guild, True, RAID)
    alice.said()
    alice.ns.AwardDKP(alice.lua.table_from(["Bob"]), 7, "Pulled well")
    guild.run(60)
    assert bal(guild, "Bob") == 10          # nothing got out during the fight
    assert alice.ns.QueueSize() > 0         # but it wasn't thrown away
    assert len(alice.said("when this one ends")) == 1   # told once, not every tick
    lock(guild, False)
    guild.run(3)
    assert bal(guild, "Bob") == 17
    assert alice.ns.QueueSize() == 0


def test_a_refused_send_is_kept_even_without_the_lockdown_flag():
    # Some restrictions only show in SendAddonMessage's answer.
    guild = raid_night()
    alice = guild["Alice"]
    lock(guild, True, ["Alice"], mode="result")
    alice.ns.AwardDKP(alice.lua.table_from(["Cara"]), 4, "Soaked")
    guild.run(120)                          # well past the old five tries
    assert bal(guild, "Cara") == 10
    lock(guild, False)
    guild.run(8)
    assert bal(guild, "Cara") == 14


def test_chat_lines_are_held_too():
    guild = raid_night()
    alice = guild["Alice"]
    lock(guild, True, ["Alice"])
    ok, why = alice.ns.SendChat("Grats on the kill!", "GUILD")
    assert ok and why == "held"
    assert len(alice.lua.eval("chatSent")) == 0
    guild.run(10)
    lock(guild, False)
    guild.run(3)
    sent = alice.lua.eval("chatSent")
    assert len(sent) == 1 and sent[1][1] == "Grats on the kill!"


def test_an_auction_waits_out_the_fight():
    guild = raid_night()
    a = guild["Alice"].ns
    lock(guild, True, RAID)
    guild["Alice"].said()
    assert not a.StartAuction(LEGS, 5, 20)
    assert guild["Alice"].said("Wait for the fight to end")
    lock(guild, False)
    a.StartAuction(LEGS, 5, 20)
    guild.run(3)
    lock(guild, True, RAID)                 # the next boss is pulled mid-auction
    guild["Bob"].ns.PlaceBid(8)             # held until the fight ends
    guild.run(90)
    assert not guild["Bob"].ns.auction.done
    assert not guild["Bob"].ns.auction.rolling
    lock(guild, False)
    guild.run(30)
    assert guild["Bob"].ns.auction.done
    assert bal(guild, "Bob") == 2           # his bid counted
    for c in guild.clients.values():
        assert c.errors() == []


def test_secret_values_are_ignored():
    guild = raid_night()
    bob = guild["Bob"]
    bob.run('issecretvalue = function(v) return v == "SECRET" end')
    bob.fire("CHAT_MSG_ADDON", "TheImperium", "K^x", "GUILD", "SECRET")
    bob.fire("CHAT_MSG_ADDON", "TheImperium", "SECRET", "GUILD", "Alice-Realm")
    bob.fire("CHAT_MSG_WHISPER", "SECRET", "Stranger-Realm")
    bob.fire("ENCOUNTER_START", 672, "SECRET", 9, 40)
    bob.fire("CHAT_MSG_SYSTEM", "SECRET")
    assert bob.errors() == []
    assert bob.ns.RemindAssignment("SECRET") is None


def test_secret_system_lines_in_battlegrounds():
    """In a battleground the game hands over system lines ("3 players have joined the
    battle") as secret strings: reading one is an error. The chat filter and the
    system-message handlers must pass them through untouched."""
    guild = raid_night()
    bob = guild["Bob"]
    # A secret string: still a string, but any string method on it errors, as in the game.
    bob.run('''
      issecretvalue = function(v) return v == "SECRET battle line" end
      local mt = getmetatable("")
      local plain = mt.__index
      mt.__index = function(s, k)
        if s == "SECRET battle line" then error("attempt to index a secret value") end
        return plain[k]
      end
    ''')
    bob.fire("CHAT_MSG_SYSTEM", "SECRET battle line")
    shown = bob.run('return ShowChat("CHAT_MSG_SYSTEM", "SECRET battle line", "")')
    bob.run('getmetatable("").__index = string')
    assert bob.errors() == []
    assert shown == "SECRET battle line"   # shown once, as the game sent it


def test_after_a_battleground_whispers_wait_for_a_fresh_roster():
    # Bob logs off during the match. The game's "has gone offline" line can't be
    # read in there, so Alice's roster still shows him online. Leaving, Warcrest
    # asks for a fresh roster before whispering anyone, and drops what was for him:
    # no "No player named 'Bob' is currently playing" lines.
    guild = raid_night()
    alice = guild["Alice"]
    lock(guild, True, ["Alice"])
    alice.ns.SendTo("Bob", "PING", "1")
    alice.ns.SendTo("Cara", "PING", "2")
    guild.clients["Bob"].online = False          # gone, but Alice hasn't seen it
    guild.run(30)
    asked = []
    alice.lua.globals().C_GuildInfo.GuildRoster = lambda *a: (asked.append(1), alice.set_roster())
    before = len([s for s in guild.sent if s[0] == "Alice" and s[2] == "WHISPER"])
    lock(guild, False)
    guild.run(8)
    whispers = [s for s in guild.sent if s[0] == "Alice" and s[2] == "WHISPER"][before:]
    assert asked                                  # it asked the game for the roster
    assert len(whispers) == 1                     # Cara's went; Bob's was dropped
    assert alice.ns.QueueSize() == 0


def test_a_short_lockdown_does_not_wait_for_the_roster():
    guild = raid_night()
    alice = guild["Alice"]
    lock(guild, True, ["Alice"])
    alice.ns.SendTo("Cara", "PING", "1")
    guild.run(3)
    before = len([s for s in guild.sent if s[0] == "Alice" and s[2] == "WHISPER"])
    lock(guild, False)
    guild.run(1)
    assert len([s for s in guild.sent if s[0] == "Alice" and s[2] == "WHISPER"]) == before + 1


def test_never_a_burst_of_whispers_to_someone_who_just_logged_off():
    # Bob logs off; the roster hasn't caught up and the game's "No player named"
    # answers can't be read. Eight queued messages for him must not go out in
    # one burst (eight lines in chat): two at most, then a fresh roster shows he's
    # gone and the rest are dropped.
    guild = raid_night()
    alice = guild["Alice"]
    guild.run(5)
    for i in range(8):
        alice.ns.SendTo("Bob", "PING", str(i))
    guild.clients["Bob"].online = False          # gone, but Alice's roster still says online
    asked = []
    alice.lua.globals().C_GuildInfo.GuildRoster = lambda *a: (asked.append(1), alice.set_roster())
    start = len(guild.whispered)
    guild.run(20)
    to_bob = [w for w in guild.whispered[start:] if w[0] == "Alice" and w[1].split("-")[0] == "Bob"]
    assert len(to_bob) <= 2 and asked
    assert alice.ns.QueueSize() == 0


def test_whispers_to_one_person_are_spaced_out():
    guild = raid_night()
    alice = guild["Alice"]
    guild.run(5)
    start = len(guild.whispered)
    for i in range(6):
        alice.ns.SendTo("Cara", "PING", str(i))
    guild.run(20)
    times = [w[2] for w in guild.whispered[start:] if w[0] == "Alice"]
    assert len(times) == 6                       # Cara is online: all of them arrive
    assert all(b - a >= 0.39 for a, b in zip(times, times[1:]))


def test_addon_whispers_only_go_to_guild_members():
    guild = raid_night()
    alice = guild["Alice"]
    start = len(guild.whispered)
    alice.ns.SendTo("Stranger", "PING", "1")
    guild.run(3)
    assert not [w for w in guild.whispered[start:] if w[1].startswith("Stranger")]
    assert alice.ns.QueueSize() == 0


def _unreachable(guild, who, version=None):
    """`who` can't be whispered ("No player named"), but every roster says online."""
    alice = guild["Alice"]
    if version:
        for c in guild.clients.values():
            c.ns.versions[c.ns.fullName(who)] = version
    guild.clients[who].online = False
    def stale_roster(*a):                         # the roster still says they're on
        rows = ",".join('{"%s", %d, %s, "%s", %d}' % (n, r, "true" if (on or n == who) else "false", cls, lvl)
                        for n, r, on, cls, lvl in guild.roster())
        alice.lua.execute("guildRoster = { %s }" % rows)
        alice.ns.RosterChanged()
    alice.lua.globals().C_GuildInfo.GuildRoster = stale_roster
    return alice


def test_someone_the_roster_wrongly_shows_online_gets_a_handful_at_most():
    # The screenshot: ten "No player named 'Thorendil Ironbeard'" lines. A
    # guildmate on 6.5.1+ is asked "are you there?" first; no answer, so nothing
    # else goes, and they're left alone for a while.
    guild = raid_night()
    guild.run(5)
    alice = _unreachable(guild, "Bob", "6.5.1")
    guild.run(30)                                 # Bob last spoke a while ago
    start = len(guild.whispered)
    for i in range(12):
        alice.ns.QueueTo("Bob", "PING", str(i))
    guild.run(30)
    for i in range(12):                           # more for him a minute later
        alice.ns.QueueTo("Bob", "PING", str(i))
    guild.run(60)
    to_bob = [w for w in guild.whispered[start:] if w[0] == "Alice" and w[1].split("-")[0] == "Bob"]
    assert len(to_bob) <= 1                       # just the "are you there?"
    assert alice.ns.QueueSize() == 0


def test_a_guildmate_who_answers_gets_everything():
    guild = raid_night()
    guild.run(35)
    alice = guild["Alice"]
    for c in guild.clients.values():
        c.ns.versions[c.ns.fullName("Cara")] = "6.5.1"
    got = []
    guild["Cara"].ns.OnMessage("PING", lambda parts, sender, *a: got.append(parts[2]))
    for i in range(12):
        alice.ns.QueueTo("Cara", "PING", str(i))
    guild.run(60)
    assert sorted(got, key=int) == [str(i) for i in range(12)]

