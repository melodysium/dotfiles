#!/usr/bin/env python3
"""Read Sidebery's panel names (id -> name/color/icon) from a Firefox profile. Read-only; works on a temp copy.

Usage:  python3 -I sidebery_panels.py PROFILE_DIR > panels.json
Why: the session file only stores each tab's panel *id*; names live in Sidebery's IndexedDB ('sidebar' key).
Best effort (parses a structured-clone blob heuristically). Sidebery's add-on id is {3c078156-979c-498b-8990-85f7987dd929}.
"""
import glob, json, os, re, shutil, sqlite3, sys, tempfile
ADDON = "{3c078156-979c-498b-8990-85f7987dd929}"

def snappy_decode(b):
    i = n = sh = 0
    while True:
        c = b[i]; i += 1; n |= (c & 127) << sh; sh += 7
        if c < 128: break
    o = bytearray()
    while i < len(b):
        t = b[i]; i += 1; k = t & 3
        if k == 0:
            l = t >> 2
            if l >= 60: nb = l - 59; l = int.from_bytes(b[i:i + nb], "little"); i += nb
            l += 1; o += b[i:i + l]; i += l
        else:
            if k == 1: l = ((t >> 2) & 7) + 4; off = ((t >> 5) << 8) | b[i]; i += 1
            elif k == 2: l = (t >> 2) + 1; off = int.from_bytes(b[i:i + 2], "little"); i += 2
            else: l = (t >> 2) + 1; off = int.from_bytes(b[i:i + 4], "little"); i += 4
            if off == 0 or off > len(o): raise ValueError("bad snappy offset")
            for _ in range(l): o.append(o[-off])
    if len(o) != n: raise ValueError("snappy length mismatch")
    return bytes(o)

prof = sys.argv[1]
prefs = open(os.path.join(prof, "prefs.js"), errors="ignore").read()
m = re.search(r'extensions\.webextensions\.uuids", "(.*?)"\);', prefs)
uuid = json.loads(m.group(1).replace('\\"', '"')).get(ADDON) if m else None
if not uuid: sys.exit("Sidebery not found in this profile (no uuid mapping).")
dbs = glob.glob(os.path.join(prof, "storage", "default", f"moz-extension+++{uuid}*", "idb", "*.sqlite"))
if not dbs: sys.exit("Sidebery IndexedDB not found.")
tmp = tempfile.mkdtemp(); shutil.copy(dbs[0], tmp)
db = sqlite3.connect(os.path.join(tmp, "x.sqlite")) if False else sqlite3.connect(os.path.join(tmp, os.path.basename(dbs[0])))
raw = None
for key, data, fid in db.execute("select key, data, file_ids from object_data"):
    k = bytes(key).decode("latin1")
    k = "".join(chr(ord(c) - 1) for c in k[1:])      # IDB string keys are stored shifted by one char
    if k == "sidebar" and fid is None: raw = snappy_decode(bytes(data)); break
if raw is None: sys.exit("'sidebar' record not found.")
T = [t.decode() for t in re.findall(rb"[\x20-\x7e]{3,}", raw)]
out = {}
for i in range(1, len(T) - 6):
    # pattern in the blob:  <id> 'type' <id> 'name' <NAME> 'color' <COLOR> 'iconSVG' <ICON>
    if T[i] == "type" and T[i - 1] == T[i + 1] and T[i + 2] == "name" and T[i + 4] == "color":
        out.setdefault(T[i - 1], dict(name=T[i + 3], color=T[i + 5], icon=T[i + 7] if len(T) > i + 7 and T[i + 6] == "iconSVG" else None))
shutil.rmtree(tmp, ignore_errors=True)
print(json.dumps(out, indent=1, ensure_ascii=False))
