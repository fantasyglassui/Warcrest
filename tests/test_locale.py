"""Translations: the game's language picks German, French or Spanish text, and
a choice in Settings overrides it."""
from harness import Guild


def german(c):
    c.run('gameLocale = "deDE"')


def test_game_language_is_used():
    guild = Guild([("Thorne", 1)], setup=german)
    ns = guild["Thorne"].ns
    assert ns.T("Raids") == "Schlachtzüge"
    assert ns.T("Something not translated") == "Something not translated"


def test_dates_use_day_and_month_names_in_your_language():
    guild = Guild([("Thorne", 1)], setup=german)
    ns = guild["Thorne"].ns
    t = guild["Thorne"].lua.eval("time({ year = 2026, month = 11, day = 20, hour = 20 })")
    assert ns.Date("%A, %b %d", t) == "Freitag, Nov. 20"
    assert ns.Date("%a %H:%M", t) == "Fr 20:00"
    english = Guild([("Thorne", 1)])["Thorne"].ns
    assert english.Date("%A, %B %d", t) == "Friday, November 20"


def test_labels_and_buttons_translate():
    guild = Guild([("Thorne", 1)], setup=german)
    me = guild["Thorne"]
    me.ns.OpenPanel("settings", "general")
    label = me.lua.eval("function(ns) local l = ns.UI.Label(UIParent, 'Save'); return l:GetText() end")(me.ns)
    assert label == "Speichern"
    button = me.lua.eval("function(ns) local b = ns.UI.Button(UIParent, 'Cancel'); b:SetText('Wishlist'); return b:GetText() end")(me.ns)
    assert button == "Wunschliste"


def test_setting_overrides_game_language():
    guild = Guild([("Thorne", 1)], setup=lambda c: c.run('gameLocale = "deDE"; WarcrestDB = { locale = "frFR" }'))
    assert guild["Thorne"].ns.T("Raids") == "Raids"
    assert guild["Thorne"].ns.T("Loot council") == "Conseil de butin"
    guild = Guild([("Thorne", 1)], setup=lambda c: c.run('gameLocale = "esMX"'))
    assert guild["Thorne"].ns.T("Loot council") == "Consejo de botín"


def test_every_translation_keeps_format_codes():
    guild = Guild([("Thorne", 1)])
    ns = guild["Thorne"].ns
    import re
    for code in ("deDE", "frFR", "esES"):
        for en, tr in ns.LOCALES[code].items():
            assert re.findall(r"%[sd]", en) == re.findall(r"%[sd]", tr), (code, en)
            assert tr.strip(), (code, en)


def test_help_and_whats_new_fit_translated():
    import render
    for loc in ("deDE", "frFR", "esES"):
        guild, me = render.demo_guild(locale=loc)
        rd = render.Renderer(me)
        for topic in range(1, 11):
            me.ns.ShowHelp(topic)
            rd.render(me.lua.eval("WarcrestHelp"), "/tmp/help.png")
        me.ns.ShowUpdates(None)
        rd.render(me.lua.eval("WarcrestUpdates"), "/tmp/updates.png")
        me.ns.ShowAltsWindow()
        rd.render(me.lua.eval("WarcrestAlts"), "/tmp/alts.png")
        me.ns.ShowPlayerCard("Lyra")
        rd.render(me.lua.eval("WarcrestPlayerCard"), "/tmp/card.png")
        assert sorted(rd.truncated) == [], loc
        assert me.ns.T("Raid night recap") != "Raid night recap"


def test_twelve_hour_clock():
    guild = Guild([("Thorne", 1)])
    me = guild["Thorne"]
    t = me.lua.eval("time({ year = 2026, month = 11, day = 20, hour = 20, min = 5 })")
    assert me.ns.Date("%b %d, %H:%M", t) == "Nov 20, 20:05"
    me.run('SlashCmdList.WARCREST("clock")')
    assert me.ns.Date("%b %d, %H:%M", t) == "Nov 20, 8:05 pm"
    noon = me.lua.eval("time({ year = 2026, month = 11, day = 20, hour = 0, min = 30 })")
    assert me.ns.Date("%H:%M", noon) == "12:30 am"


def test_no_string_is_missing_a_translation():
    """Every text the code passes straight to ns.T, ns.TF or ns.TP has German,
    French and Spanish."""
    import os
    import re
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    lit = r'"(?:[^"\\\n]|\\.)*"'
    chain = lit + r'(?:\s*\.\.\s*' + lit + r')*'
    call = re.compile(r'ns\.(?:T|TF|TP)\(\s*(?:[\w.#]+\s*,\s*)?(' + chain + r')(?:\s*,\s*(' + chain + r'))?')
    parts = re.compile(lit)

    def text(c):
        return "".join(p[1:-1] for p in parts.findall(c)).replace('\\"', '"').replace("\\n", "\n").replace("\\'", "'")
    ns = Guild([("Thorne", 1)])["Thorne"].ns
    missing, checked = [], 0
    for d in ("UI", "Raids", "PvP", "Guild", "Core"):
        for dp, _, files in os.walk(os.path.join(root, d)):
            for f in files:
                if not f.endswith(".lua") or f == "Locale.lua":
                    continue
                src = open(os.path.join(dp, f), encoding="utf-8").read()
                for m in call.finditer(src):
                    for c in m.groups():
                        s = c and text(c)
                        if not s or not re.search("[a-z]", s) or s.startswith("|c") or (s.endswith(" ") and "\n" not in s and m.group(0).rstrip().endswith("..")):
                            continue
                        checked += 1
                        for code in ("deDE", "frFR", "esES"):
                            if ns.LOCALES[code][s] is None:
                                missing.append((code, f, s))
    assert checked > 1000 and missing == []


def test_new_rep_numbers_use_the_thousands_separator():
    guild = Guild([("Thorne", 1)], setup=german)
    me = guild["Thorne"]
    me.lua.eval("""function(ns)
      ns.RepEarned = function() return 12345 end
    end""")(me.ns)
    text = me.ns.RepRewardsText("Thorne")
    assert "12.345 · 12.345" in text
