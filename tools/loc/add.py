"""Add translations: python3 add.py new.json, where new.json is a list of
[english, german, french, spanish]. Then run gen.py. Strings already known are
left alone (to change one, edit its line in de.txt / fr.txt / es.txt)."""
import json, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))
rows = json.load(open(sys.argv[1], encoding="utf-8"))
keys = json.load(open("all.json")); idx = {k: i for i, k in enumerate(keys)}
added = 0
for en, de, fr, es in rows:
    if en in idx: continue
    keys.append(en); i = idx[en] = len(keys) - 1; added += 1
    for fn, tr in (("de.txt", de), ("fr.txt", fr), ("es.txt", es)):
        open(fn, "a", encoding="utf-8").write("%d\t%s\n" % (i, tr.replace("\n", "\\n")))
json.dump(keys, open("all.json", "w"), ensure_ascii=False)
print("added", added)
