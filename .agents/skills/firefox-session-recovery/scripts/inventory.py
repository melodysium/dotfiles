#!/usr/bin/env python3
"""List every session file in a Firefox profile (and optional snapshot dir) with what is inside.

Usage:  python3 -I inventory.py PROFILE_DIR [SNAPSHOT_DIR]
Read-only. Decodes in memory. Use it to pick the best source: the newest file with the most tabs.
`busy=True` on a window means Firefox saved it mid-restore (typical of a hung restore).
"""
import datetime, glob, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mozlz4 import decode_file

def describe(path):
    st = os.stat(path)
    row = dict(path=path, size=st.st_size, mtime=datetime.datetime.fromtimestamp(st.st_mtime))
    try:
        d = json.loads(decode_file(path))
        ws = d.get("windows", [])
        row.update(last=d.get("session", {}).get("lastUpdate"), tabs=[len(w.get("tabs", [])) for w in ws],
                   busy=[bool(w.get("busy")) for w in ws], closed_windows=len(d.get("_closedWindows", [])))
    except Exception as e:
        row["error"] = f"{type(e).__name__}: {e}"
    return row

def main():
    prof = sys.argv[1]
    paths = [os.path.join(prof, "sessionstore.jsonlz4")] + sorted(glob.glob(os.path.join(prof, "sessionstore-backups", "*")))
    if len(sys.argv) > 2:
        paths += sorted(glob.glob(os.path.join(sys.argv[2], "*", "*.jsonlz4")) + glob.glob(os.path.join(sys.argv[2], "*", "*.baklz4")))
    rows = [describe(p) for p in paths if os.path.isfile(p)]
    for r in rows:
        rel = os.path.relpath(r["path"], prof) if r["path"].startswith(prof) else r["path"]
        if "error" in r: print(f"{rel:60s} {r['size']:>10,d}B  ERROR {r['error']}"); continue
        last = datetime.datetime.fromtimestamp(r["last"] / 1000).strftime("%m-%d %H:%M:%S") if r.get("last") else "?"
        print(f"{rel:60s} {r['size']:>10,d}B  lastUpdate {last}  tabs {r['tabs']}  busy {r['busy']}  closedWindows {r['closed_windows']}")
    best = max((r for r in rows if "error" not in r), key=lambda r: (sum(r["tabs"]), r.get("last") or 0), default=None)
    if best: print(f"\nMost tabs: {best['path']}  ({sum(best['tabs'])} tabs). Prefer the NEWEST file with a healthy tab count, not just the largest.")

if __name__ == "__main__": main()
