"""The guild bank: what's in it is shared when someone opens it, officers' tabs
stay with officers, the whole log is kept once, and members can ask for items."""
from harness import Guild

# Alice is an officer (rank 1); Bob and Cara are members.
M = [("Alice", 1, "WARRIOR"), ("Bob", 3, "PRIEST"), ("Cara", 3, "MAGE"), ("Dan", 1, "ROGUE")]


def lst(t):
    return [t[i] for i in range(1, len(t) + 1)] if t else []


def setup_bank(client, money=1234567):
    client.run('itemNames[14047] = "Runecloth"; itemNames[13444] = "Major Mana Potion"; itemNames[12360] = "Arcanite Bar"')
    client.run("""guildBank.money = %d
      guildBank.tabs = {
        { name = "Mats", slots = { [1] = { 14047, 20 }, [2] = { 14047, 20 }, [5] = { 12360, 3 } },
          log = { { "deposit", "Bob", 14047, 20, 1, 1, 5 }, { "deposit", "Bob", 14047, 20, 1, 1, 5 },
                  { "withdraw", "Cara", 12360, 1, 1, 1, 2 } } },
        { name = "Officers", slots = { [1] = { 13444, 10 } }, log = { { "withdraw", "Dan", 13444, 5, 2, 2, 1 } } },
      }
      guildBank.moneyLog = { { "deposit", "Bob", 50000, 3 }, { "repair", "Cara", 1200, 1 } }""" % money)


def open_bank(guild, client):
    client.fire("GUILDBANKFRAME_OPENED")
    guild.run(8)


def test_contents_are_shared_and_officer_tabs_stay_with_officers():
    guild = Guild(M)
    alice, bob, cara, dan = guild["Alice"], guild["Bob"], guild["Cara"], guild["Dan"]
    setup_bank(alice)
    open_bank(guild, alice)
    # Nobody but officers has looked yet: both tabs are officers only.
    assert [t["name"] for t in lst(dan.ns.BankTabs())] == ["Mats", "Officers"]
    assert lst(cara.ns.BankTabs()) == []
    assert cara.ns.BankMoney()[0] == 1234567
    # A member opens the bank and sees only Mats: now Mats is for everyone.
    setup_bank(bob)
    bob.run("guildBank.tabs[2].viewable = false")
    open_bank(guild, bob)
    assert [t["name"] for t in lst(cara.ns.BankTabs())] == ["Mats"]
    assert cara.ns.BankCount(14047) == 40
    cara.run('itemNames[14047] = "Runecloth"')
    items = lst(cara.ns.BankItems("rune"))
    assert [(i["name"], i["n"]) for i in items] == [("Runecloth", 40)]
    # Officers can say a tab is for everyone.
    alice.ns.SetBankTab(2, "guild")
    guild.run(3)
    assert [t["name"] for t in lst(cara.ns.BankTabs())] == ["Mats", "Officers"]


def test_officer_tab_contents_never_go_to_the_guild_channel():
    guild = Guild(M)
    alice = guild["Alice"]
    setup_bank(alice)
    open_bank(guild, alice)
    bt = [(ch, text) for who, prefix, ch, text in guild.sent if text.startswith("BT^")]
    assert bt and all(ch == "OFFICER" for ch, _ in bt)


def test_the_log_is_kept_once_whoever_reads_it():
    guild = Guild(M)
    alice, dan, bob = guild["Alice"], guild["Dan"], guild["Bob"]
    setup_bank(alice)
    open_bank(guild, alice)
    log = lst(alice.ns.BankLog(""))
    assert len(log) == 6  # 3 + 1 item lines, 2 gold lines
    # Two deposits of the same thing in the same hour are both kept.
    assert len([l for l in log if l["who"] == "Bob" and l["item"] == 14047]) == 2
    # Dan opens the bank half an hour later: nothing is kept twice.
    guild.jump(1800)
    setup_bank(dan)
    open_bank(guild, dan)
    assert len(lst(alice.ns.BankLog(""))) == 6
    assert len(lst(bob.ns.BankLog(""))) == 0  # members don't see the log
    totals = alice.ns.BankTotals()
    assert totals["Bob"]["put"] == 40 and totals["Bob"]["gold"] == 50000
    assert totals["Cara"]["took"] == 1 and totals["Cara"]["gold"] == -1200
    # Searching by person.
    assert {l["who"] for l in lst(alice.ns.BankLog("dan"))} == {"Dan"}


def test_members_cannot_make_up_log_lines():
    guild = Guild(M)
    bob, alice = guild["Bob"], guild["Alice"]
    bob.lua.eval('function(ns) ns.KeepBankLog(1, { { op = "w", who = "Cara", item = 14047, n = 200, at = 490000, occ = 1 } }) end')(bob.ns)
    guild.run(3)
    assert len(lst(alice.ns.BankLog(""))) == 0


def test_asking_for_an_item():
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    setup_bank(bob)
    open_bank(guild, bob)
    req = bob.ns.RequestBankItem(14047, 10, "for bags")
    assert req is not None
    assert bob.ns.RequestBankItem(14047, 5, "") is None  # already asked
    guild.run(3)
    assert [r["n"] for r in lst(alice.ns.BankRequests())] == [10]
    assert alice.ns.BankRequestsWaiting() == 1
    assert len(lst(guild["Cara"].ns.BankRequests())) == 0  # only your own unless you're an officer
    # A member can't answer it; an officer gives it for 5 DKP.
    assert bob.ns.AnswerBankRequest(req.id, "given", 5) is None
    alice.ns.AnswerBankRequest(req.id, "given", 5)
    guild.run(3)
    r = lst(bob.ns.BankRequests())[0]
    assert r["status"] == "given" and r["dkp"] == 5
    dk = [e for e in lst(alice.ns.LedgerEntries("DK")) if e["names"] == "Bob"]
    assert dk and dk[-1]["amount"] == -5
    assert alice.ns.BankRequestsWaiting() == 0


def test_cancelling_your_own_request():
    guild = Guild(M)
    alice, bob, cara = guild["Alice"], guild["Bob"], guild["Cara"]
    req = bob.ns.RequestBankItem(12360, 1, "")
    guild.run(3)
    assert cara.ns.AnswerBankRequest(req.id, "cancelled") is None  # not hers
    bob.ns.AnswerBankRequest(req.id, "cancelled")
    guild.run(3)
    assert lst(alice.ns.BankRequests())[0]["status"] == "cancelled"


def test_catching_up_at_login():
    guild = Guild(M)
    bob, cara = guild["Bob"], guild["Cara"]
    guild.set_online("Cara", False)
    setup_bank(bob)
    bob.run("guildBank.tabs[2].viewable = false")
    open_bank(guild, bob)
    guild.set_online("Cara", True)
    cara.login()
    cara.ns.AskBank()
    guild.run(20)
    assert cara.ns.BankCount(14047) == 40
    assert cara.ns.BankMoney()[0] == 1234567
