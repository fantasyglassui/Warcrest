"""Your characters: every character on the account in one place."""
from harness import Guild


def test_characters_are_noted_and_listed():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.run("playerMoney = 123456")
    alice.ns.NoteMyCharacter()
    # An alt played earlier on the same account.
    alice.run('''WarcrestDB.myChars["altie-Forever"] = { name = "Altie", realm = "Forever", class = "MAGE",
      level = 42, money = 1000, free = 1, slots = 70, lockouts = { mc = time() + 86400, ony = time() - 10 }, cds = {}, t = 0 }''')
    chars = alice.ns.MyCharacters()
    assert chars[1].name == "Alice" and chars[1].me
    assert chars[1].free == 28 and chars[1].slots == 72
    assert chars[2].name == "Altie"
    assert list(alice.ns.CharacterLockouts(chars[2]).values()) == ["MC"]   # Onyxia's reset is past
    assert alice.ns.MyCharactersGold() == 124456
    w = alice.ns.ShowMyCharacters()
    assert "2 characters" in w.total.GetText(w.total)
    assert alice.errors() == []


def test_slash_chars_opens_the_window():
    guild = Guild([("Alice", 1)])
    alice = guild["Alice"]
    alice.run('SlashCmdList.WARCREST("chars")')
    w = alice.lua.eval("WarcrestMyCharacters")
    assert w and w.IsShown(w)
    assert alice.errors() == []
