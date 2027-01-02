#!/usr/bin/env python3
"""pack.py DUMP.xml.bz2 OUT.db: an encyclopedia for the game without internet: title and opening of every article of the Simple English Wikipedia (CC BY-SA 4.0, source and date kept), searchable by words. Measures size and time."""
import sys, bz2, re, sqlite3, time, zlib, os
t0 = time.time(); db = sqlite3.connect(sys.argv[2]); db.executescript("pragma journal_mode=off; pragma synchronous=off; drop table if exists a; drop table if exists f; create table a(id integer primary key, title text, lead blob, stamp text); create virtual table f using fts5(title, content='', columnsize=0);"); n = 0
def clean(t):
    t = re.sub(r"<!--.*?-->|<ref[^>/]*/>|<ref.*?</ref>", "", t, flags=re.S)
    for _ in range(4): t = re.sub(r"\{\{[^{}]*\}\}|\{\|.*?\|\}", "", t, flags=re.S)
    t = re.sub(r"\[\[(?:File|Image)[^\[\]]*(?:\[\[[^\]]*\]\][^\[\]]*)*\]\]", "", t); t = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", t); return re.sub(r"\s+", " ", re.sub(r"'{2,}|<[^>]+>", "", t)).strip()
title = stamp = None; buf = None; redir = {}
for l in bz2.open(sys.argv[1], "rt", encoding="utf8"):
    if "<title>" in l: title = re.search(r"<title>(.*?)</title>", l)[1].replace("&amp;", "&").replace("&quot;", '"'); stamp = None
    elif "<timestamp>" in l: stamp = l.strip()[11:21]
    elif "<redirect" in l: redir[title] = re.search(r'title="(.*?)"', l)[1]; title = None
    elif "<text" in l and title and ":" not in title: buf = [l.split(">", 1)[1]]; 
    elif buf is not None and len(buf) < 60: buf.append(l)
    if "</text>" in l and buf is not None:
        t = "".join(buf).split("\n==")[0].replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", '"').replace("&amp;", "&").replace("</text>", ""); t = clean(t)[:700]; buf = None
        if len(t) > 60: n += 1; db.execute("insert into a values(?,?,?,?)", (n, title, zlib.compress(t.encode(), 9), stamp)); db.execute("insert into f(rowid,title) values(?,?)", (n, title))
db.execute("create table r(a text primary key, b text) without rowid"); db.executemany("insert or ignore into r values(?,?)", [(a, b) for a, b in redir.items() if ":" not in a]); db.execute("create index i on a(title)"); db.commit(); db.execute("vacuum"); print("articles", n, "file MB", round(os.path.getsize(sys.argv[2]) / 1e6), "%.0f s" % (time.time() - t0))
