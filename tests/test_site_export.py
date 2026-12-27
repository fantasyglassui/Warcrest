"""The website export code: /wc export, and saved at logout for the companion app."""
import base64
import json
from harness import Guild

M = [("Alice", 1), ("Bob", 3), ("Cara", 3)]


def decode(code):
    assert code.startswith("WCX1:")
    return json.loads(base64.b64decode(code[5:]).decode("utf-8"))


def test_export_has_the_guild():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.login()
    guild.run(15)
    t = int(guild.clock)
    bob.ns.MergeKill(bob.lua.eval('{ t = %d, kind = "kill_world", victim = "Grak", zone = "Duskwood", killers = { "Bob" } }' % t))
    guild["Alice"].ns.CreateRaid('Molten "Core"', t + 86400, "Bring fire resist\nand pots")
    guild.run(3)
    data = decode(bob.ns.SiteExportCode())
    assert data["v"] == 1 and data["by"] == "Bob"
    names = {m["name"] for m in data["roster"]}
    assert {"Alice", "Bob", "Cara"} <= names
    assert data["kills"][0]["victim"] == "Grak" and data["kills"][0]["killingBlow"] == "Bob"
    raid = data["raids"][0]
    assert raid["title"] == 'Molten "Core"' and raid["notes"] == "Bring fire resist\nand pots"
    assert isinstance(data["deaths"], list) and isinstance(data["events"], list)


def test_slash_command_and_saved_at_logout():
    guild = Guild(M)
    bob = guild["Bob"]
    bob.run('SlashCmdList.WARCREST("export")')
    assert bob.said("Website export ready")
    bob.fire("PLAYER_LOGOUT")
    assert decode(bob.ns.db.siteExport)["by"] == "Bob"
    bob.ns.db.siteExport = None
    bob.ns.db.siteExportOnLogout = False
    bob.fire("PLAYER_LOGOUT")
    assert bob.ns.db.siteExport is None
    assert not bob.errors()


def test_export_has_attendance_reserves_and_lockouts():
    guild = Guild([("Alice", 1, "WARRIOR"), ("Bob", 3, "PRIEST"), ("Cara", 3, "MAGE")])
    alice, bob = guild["Alice"], guild["Bob"]
    t = int(guild.clock)
    ev = alice.ns.CreateRaid("Molten Core", t + 1800, "")
    guild.run(2)
    alice.ns.SetSoftReserve(ev.id, 1)
    guild.run(2)
    bob.ns.SoftReserve(ev.id, "|cffa335ee|Hitem:16922::::::::60:::::|h[Leggings of Transcendence]|h|r")
    bob.run('savedRaids = { { "Onyxia\'s Lair", 9001, 86400, 1, 1, 249 } }')
    bob.fire("UPDATE_INSTANCE_INFO")
    guild.run(3)
    # A raid night with Alice and Bob in it.
    guild.set_raid(["Alice", "Bob"])
    alice.ns.StartRaidSession(ev.id, "Molten Core", 0, 0, 0)
    guild.run(5)
    data = decode(alice.ns.SiteExportCode())
    raid = [r for r in data["raids"] if r["id"] == ev.id][0]
    assert raid["srPer"] == 1
    assert raid["reserves"] == [{"name": "Bob", "item": "Leggings of Transcendence", "id": 16922}]
    by = {m["name"]: m for m in data["roster"]}
    assert data["nights30"] == 1
    assert by["Bob"]["nights30"] == 1 and by["Cara"]["nights30"] == 0
    assert by["Bob"]["lastRaid"] >= t
    lk = [l for l in data["lockouts"] if l["name"] == "Bob"][0]
    assert (lk["raid"], lk["id"], lk["done"], lk["total"]) == ("ony", 9001, 1, 1)


def test_export_has_loot_won_and_the_guild_bank():
    guild = Guild([("Alice", 1, "WARRIOR"), ("Bob", 3, "PRIEST"), ("Cara", 3, "MAGE")])
    alice, bob = guild["Alice"], guild["Bob"]
    alice.ns.AwardDKP(alice.lua.table_from(["Bob"]), -40,
                      "Won |cffa335ee|Hitem:16922::::::::60:::::|h[Leggings of Transcendence]|h|r")
    guild.run(3)
    bob.run('itemNames[14047] = "Runecloth"')
    bob.run('guildBank.money = 5000000; guildBank.tabs = { { name = "Mats", slots = { [1] = { 14047, 20 } }, log = {} } }')
    bob.fire("GUILDBANKFRAME_OPENED")
    guild.run(8)
    bob.ns.RequestBankItem(14047, 5, "bags")
    guild.run(3)
    data = decode(bob.ns.SiteExportCode())
    assert data["loot"][0] == {"t": data["loot"][0]["t"], "name": "Bob", "item": "Leggings of Transcendence",
                               "id": 16922, "dkp": 40, "how": "dkp"}
    b = data["bank"]
    assert b["money"] == 5000000
    assert b["tabs"][0]["name"] == "Mats" and b["tabs"][0]["items"] == [{"id": 14047, "n": 20, "name": "Runecloth"}]
    assert b["requests"][0]["by"] == "Bob" and b["requests"][0]["n"] == 5


def test_export_has_the_annals_wars_renown_and_season():
    from test_war import kill
    guild = Guild(M)
    alice, bob = guild["Alice"], guild["Bob"]
    alice.ns.DeclareWar("Bloodfang", 7)
    guild.run(3)
    kill(bob, "Grim", "Bloodfang")
    data = decode(bob.ns.SiteExportCode())
    month = data["annals"][-1]
    assert month["guild"]["kills"] == 1 and month["p"]["Bob"]["k"] == 1
    war = data["wars"][0]
    assert war["guild"] == "Bloodfang" and war["us"] == 1 and war["top"][0]["name"] == "Bob"
    assert data["renown"]["level"] == 1 and data["season"]["n"] == 1
