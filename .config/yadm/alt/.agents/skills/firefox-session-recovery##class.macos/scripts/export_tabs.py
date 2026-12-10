#!/usr/bin/env python3
"""Export every tab in a session file to Markdown, JSON and a Firefox-importable bookmarks HTML.

Usage:  python3 -I export_tabs.py SESSION.jsonlz4 OUTDIR [--panel-names panels.json]
Run this EARLY, before any risky step: it gives you a plain list of everything you had open.
If Sidebery (Firefox extension) data is present, groups/nesting/panels are preserved as a tree;
otherwise tabs are listed flat per window. --panel-names is the output of sidebery_panels.py.
CAUTION: the files contain full URLs, including sign-in links with auth parameters. Don't share them.
"""
import argparse, html, json, os, sys, time, urllib.parse as up
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mozlz4 import decode_file

SIDEBERY_KEY = "extension:{3c078156-979c-498b-8990-85f7987dd929}:data"   # Sidebery's fixed add-on id
ap = argparse.ArgumentParser(); ap.add_argument("src"); ap.add_argument("outdir"); ap.add_argument("--panel-names")
a = ap.parse_args(); os.makedirs(a.outdir, exist_ok=True)
names = json.load(open(a.panel_names)) if a.panel_names else {}
d = json.loads(decode_file(a.src))

def current_entry(t):
    es = t.get("entries") or []
    return es[min(t.get("index", len(es)), len(es)) - 1] if es else {}

rows = []
for wi, w in enumerate(d.get("windows", [])):
    for pos, t in enumerate(w.get("tabs", [])):
        e = current_entry(t)
        sb = json.loads((t.get("extData") or {}).get(SIDEBERY_KEY) or "null") or {}
        rows.append(dict(window=wi, pos=pos, id=sb.get("id"), panel=sb.get("panelId"), parent=sb.get("parentId"),
                         pinned=bool(t.get("pinned")), title=e.get("title") or "", url=e.get("url") or ""))
json.dump(rows, open(os.path.join(a.outdir, "tabs.json"), "w"), indent=1, ensure_ascii=False)

def is_group(r): return "/sidebery/group.html" in r["url"]
def group_name(r): return up.unquote(r["url"].split("group.html#", 1)[1]).split("~!")[0]
byid = {(r["window"], r["id"]): r for r in rows if r["id"] is not None}
kids = {}
for r in rows:
    k = (r["window"], r["parent"]) if (r["window"], r["parent"]) in byid else None
    kids.setdefault(k if k is None else k, []).append(r)

def label_md(r):
    if is_group(r): return f"**{group_name(r)}**"
    t = (r["title"] or r["url"]).replace("\n", " ").replace("[", "(").replace("]", ")")
    return f"[{t}]({r['url']})" + (" 📌" if r["pinned"] else "")

groups = {}   # (window, panel) -> rows, in first-seen order
for r in rows: groups.setdefault((r["window"], r["panel"]), []).append(r)
md = [f"# Tabs from {os.path.basename(a.src)}\n\n{len(rows)} tabs, {len(d.get('windows', []))} window(s).\n"]
bm = ['<!DOCTYPE NETSCAPE-Bookmark-file-1>', '<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">',
      "<TITLE>Bookmarks</TITLE>", "<H1>Bookmarks</H1>", "<DL><p>",
      f'<DT><H3 ADD_DATE="{int(time.time())}">Recovered tabs</H3><DL><p>']
E = lambda s: html.escape(s, quote=True)

def walk(r, depth, win, panel, out_md, out_bm):
    out_md.append("  " * depth + "- " + label_md(r))
    sub = [c for c in kids.get((win, r["id"]), []) if c["panel"] == panel] if r["id"] is not None else []
    if is_group(r):
        out_bm.append(f"<DT><H3>{E(group_name(r))}</H3><DL><p>")
        for c in sub: walk(c, depth + 1, win, panel, out_md, out_bm)
        out_bm.append("</DL><p>")
    else:
        out_bm.append(f'<DT><A HREF="{E(r["url"])}">{E(r["title"] or r["url"])}</A>')
        if sub:
            out_bm.append(f"<DT><H3>↳ opened from: {E((r['title'] or r['url'])[:50])}</H3><DL><p>")
            for c in sub: walk(c, depth + 1, win, panel, out_md, out_bm)
            out_bm.append("</DL><p>")

for (win, panel), rs in groups.items():
    pname = names.get(panel, {}).get("name") if isinstance(names.get(panel), dict) else names.get(panel)
    title = f"window {win}" + (f", panel {pname or panel}" if panel else "")
    md.append(f"\n## {title} ({len(rs)} tabs)\n"); bm.append(f"<DT><H3>{E(title)}</H3><DL><p>")
    roots = [r for r in rs if r["id"] is None or (r["window"], r["parent"]) not in byid]
    for r in roots: walk(r, 0, win, panel, md, bm)
    bm.append("</DL><p>")
bm += ["</DL><p>", "</DL><p>"]
open(os.path.join(a.outdir, "tabs.md"), "w").write("\n".join(md) + "\n")
open(os.path.join(a.outdir, "tabs-bookmarks.html"), "w").write("\n".join(bm))
print(f"{len(rows)} tabs -> {a.outdir}/tabs.md, tabs.json, tabs-bookmarks.html")
print("Import tabs-bookmarks.html via Bookmarks > Manage Bookmarks > Import and Backup. If Firefox Sync is on, it will sync.")
