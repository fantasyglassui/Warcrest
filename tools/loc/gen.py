import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.normpath(os.path.join(HERE, "..", ".."))
os.chdir(HERE)
import json
keys = json.load(open("all.json"))
NAMES = {"deDE": ("de.txt", "German"), "frFR": ("fr.txt", "French"), "esES": ("es.txt", "Spanish (also used for Mexican Spanish)")}
def q(s): return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
for code, (fn, name) in NAMES.items():
    tr = {}
    for line in open(fn, encoding="utf-8"):
        line = line.rstrip("\n")
        if not line: continue
        i, t = line.split("\t", 1)
        assert int(i) not in tr, (fn, i); tr[int(i)] = t.replace("\\n", "\n")
    UNTRANSLATED = {"Officers put a reward on an enemy player's head. The first guild member to land the killing blow on them in the next 30 days claims it"}
    missing = [i for i in range(len(keys)) if i not in tr and keys[i] not in UNTRANSLATED]
    assert not missing, (fn, missing)
    out = ["--[[", "  Warcrest", "  %s translation. Each line: the English text, then its translation." % name,
           "  Missing lines show in English.", "]]", "", "local _, ns = ...", "ns.LOCALES = ns.LOCALES or {}", "ns.LOCALES.%s = {" % code]
    for i, k in enumerate(keys):
        if i in tr: out.append("  [%s] = %s," % (q(k), q(tr[i])))
    out.append("}")
    open(os.path.join(ROOT_DIR, "Locales", "%s.lua" % code), "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(code, len(tr))
