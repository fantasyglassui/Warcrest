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
