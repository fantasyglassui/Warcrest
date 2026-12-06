import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.normpath(os.path.join(HERE, "..", ".."))
os.chdir(HERE)
import re, sys, os, json
ROOT = ROOT_DIR
tok = re.compile(r'--\[\[.*?\]\]|--[^\n]*|"((?:[^"\\\n]|\\.)*)"|\'((?:[^\'\\\n]|\\.)*)\'|\.\.|[A-Za-z_][\w.:]*|\S', re.S)
CALLS = ("UI.Label", "UI.Button", "SetText", "UI.Tooltip", "ns.Say", "UI.Check", "UI.FieldLabel", "UI.Box", "UI.StatTile",
         "UI.Window", "SetEmptyText", "UI.SecureButton", "UI.Cycle", "UI.Segmented", "ns.TF", "ns.T")
out = {}
for d in ("UI", "Raids", "PvP", "Guild", "Core"):
    for dp, _, fs in os.walk(os.path.join(ROOT, d)):
        for f in fs:
            if not f.endswith(".lua") or f == "Help.lua" or f == "Locale.lua": continue
            src = open(os.path.join(dp, f)).read()
            toks = []
            for m in tok.finditer(src):
                t = m.group(0)
                if t.startswith("--"): continue
                if m.group(1) is not None or m.group(2) is not None:
                    toks.append(("S", (m.group(1) if m.group(1) is not None else m.group(2))))
                else: toks.append(("T", t))
            # merge literal .. literal
            merged = []
            i = 0
            while i < len(toks):
                k, v = toks[i]
                if k == "S":
                    while i + 2 < len(toks) and toks[i+1] == ("T", "..") and toks[i+2][0] == "S":
                        v += toks[i+2][1]; i += 2
                merged.append((k, v)); i += 1
            # strings inside calls (nearest enclosing call name)
            stack = []
            prev = None
            for k, v in merged:
                if k == "T" and v == "(":
                    stack.append(prev[1] if prev and prev[0] == "T" else None)
                elif k == "T" and v == ")":
                    if stack: stack.pop()
                elif k == "S":
                    fn = next((s for s in reversed(stack) if s), None)
                    name = fn.split(":")[-1] if fn else None
                    if (fn in CALLS or name in ("SetText", "SetEmptyText")) or any(s in CALLS for s in stack if s):
                        s = v.replace('\\"', '"').replace("\\n", "\n")
                        if re.search(r"[a-z]", s) and (" " in s or re.match(r"^[A-Z][a-z]", s)) and "|" not in s[:2]:
                            out.setdefault(s, f)
                    elif re.match(r"^[A-Z][A-Z &'()0-9/-]{2,}$", v) and not re.match(r"^(TOP|BOTTOM|LEFT|RIGHT|CENTER|OVERLAY|ARTWORK|BACKGROUND|BORDER|HIGHLIGHT|DIALOG|GUILD|RAID|WHISPER|PARTY|HORIZONTAL|VERTICAL|ADDON_LOADED|PLAYER|ANCHOR)", v) and "_" not in v:
                        out.setdefault(v, f)
                prev = (k, v)
json.dump(out, open(sys.argv[1], "w"), indent=0, ensure_ascii=False)
print(len(out), sum(len(s) for s in out))
