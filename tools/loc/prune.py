import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.normpath(os.path.join(HERE, "..", ".."))
os.chdir(HERE)
import json, subprocess
out = subprocess.run(["python3", "unused.py"], capture_output=True, text=True).stdout
drop = {int(l.split()[0]) for l in out.splitlines() if l.strip()}
keys = json.load(open('all.json'))
new, remap = [], {}
for i, k in enumerate(keys):
    if i in drop: continue
    remap[i] = len(new); new.append(k)
json.dump(new, open('all.json', 'w'), ensure_ascii=False)
for fn in ('de.txt', 'fr.txt', 'es.txt'):
    lines = []
    for l in open(fn, encoding='utf-8').read().splitlines():
        if not l.strip(): continue
        i, t = l.split('\t', 1); i = int(i)
        if i in remap: lines.append('%d\t%s' % (remap[i], t))
    open(fn, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print(len(keys), '->', len(new))
