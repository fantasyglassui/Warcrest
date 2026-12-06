import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.normpath(os.path.join(HERE, "..", ".."))
os.chdir(HERE)
import re, os, json, sys
ROOT = ROOT_DIR
tok = re.compile(r'--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[(.*?)\]\2\]|"((?:[^"\\\n]|\\.)*)"|\'((?:[^\'\\\n]|\\.)*)\'|\.\.|[A-Za-z_][\w.:]*|\S', re.S)
lits = set()
def unesc(s):
    return re.sub(r'\\(.)', lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), s)
for d in ("UI", "Raids", "PvP", "Guild", "Core", "Media"):
    for dp, _, fs in os.walk(os.path.join(ROOT, d)):
        for f in fs:
            if not f.endswith(".lua"): continue
            src = open(os.path.join(dp, f), encoding="utf-8").read()
            toks = []
            for m in tok.finditer(src):
                t = m.group(0)
                if t.startswith("--"): continue
                if m.group(3) is not None: toks.append(("S", m.group(3)))
                elif m.group(4) is not None: toks.append(("S", unesc(m.group(4))))
                elif m.group(5) is not None: toks.append(("S", unesc(m.group(5))))
                else: toks.append(("T", t))
            i = 0
            while i < len(toks):
                k, v = toks[i]
                if k == "S":
                    lits.add(v)
                    while i + 2 < len(toks) and toks[i+1] == ("T", "..") and toks[i+2][0] == "S":
                        v += toks[i+2][1]; i += 2; lits.add(v)
                i += 1
keys = json.load(open("all.json"))
un = [(i, k) for i, k in enumerate(keys) if k not in lits]
for i, k in un: print(i, repr(k[:110]))
print(len(un), "of", len(keys), file=sys.stderr)
