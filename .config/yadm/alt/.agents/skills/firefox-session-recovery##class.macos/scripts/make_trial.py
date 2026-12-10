#!/usr/bin/env python3
"""Create a modified copy of a session file: change the selected tab, drop tabs, or strip risky state.

Usage:
  python3 -I make_trial.py IN.jsonlz4 OUT.jsonlz4 [--window N] [--selected K|first-unpinned]
                           [--keep 0:7,7:232] [--strip-selected-formdata]
    --selected K            1-based tab index to select (Firefox's own convention). `first-unpinned` picks the first non-pinned tab.
    --keep A:B,C:D          keep only these tab index ranges (0-based, python slices) in the window; use to BISECT a hanging session.
                            Always include the pinned tabs (e.g. 0:7) as they are loaded eagerly.
    --strip-selected-formdata  remove saved form data and typed URL-bar text from the tab that was selected.
The input file is never modified. Applies to window N (default 0). Prints what changed.
"""
import argparse, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mozlz4 import decode_file, encode_to_file

ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("src"); ap.add_argument("dst"); ap.add_argument("--window", type=int, default=0)
ap.add_argument("--selected"); ap.add_argument("--keep"); ap.add_argument("--strip-selected-formdata", action="store_true")
a = ap.parse_args()
d = json.loads(decode_file(a.src)); w = d["windows"][a.window]; tabs = w["tabs"]
print(f"before: {len(tabs)} tabs, selected={w.get('selected')}")
if a.strip_selected_formdata:
    t = tabs[w["selected"] - 1]; gone = [k for k in ("formdata", "userTypedValue", "userTypedClear") if t.pop(k, None) is not None]
    print(f"stripped from selected tab: {gone}")
if a.keep:
    keep = []
    for part in a.keep.split(","):
        lo, hi = map(int, part.split(":")); keep += range(lo, min(hi, len(tabs)))
    w["tabs"] = tabs = [tabs[i] for i in keep]
    if not a.selected: a.selected = "first-unpinned"   # the old selected tab may be gone; pick a safe default
if a.selected:
    if a.selected == "first-unpinned":
        k = next((i + 1 for i, t in enumerate(tabs) if not t.get("pinned")), 1)
    else: k = int(a.selected)
    if not 1 <= k <= len(tabs): sys.exit(f"--selected {k} out of range 1..{len(tabs)}")
    w["selected"] = k
encode_to_file(json.dumps(d, separators=(",", ":"), ensure_ascii=False).encode("utf-8"), a.dst)
print(f"after:  {len(tabs)} tabs, selected={w['selected']} -> {a.dst}")
