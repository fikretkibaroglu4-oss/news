#!/usr/bin/env python3
"""memory.py MODEL [server options]: highest memory (PSS, what the process really holds, files included) during six readings, and after memory-mapped pages that are no longer touched were given back."""
import sys, threading; from lib import *; from read import *
m = Mind(sys.argv[1], threads=2, ctx=2048, extra=sys.argv[2:]); top = {"Pss": 0}; go = True
def roll(): return {l.split(":")[0]: int(l.split()[1]) // 1024 for l in open(f"/proc/{m.p.pid}/smaps_rollup") if l.startswith("Pss")}
def watch():
    global top
    while go:
        try: x = roll(); top = max(top, x, key=lambda y: y["Pss"])
        except Exception: pass
        time.sleep(.3)
t = threading.Thread(target=watch); t.start(); s = roll()
for c in dev.C[:int(os.environ.get("N", 3))]: read(m, c, "new")
go = False; t.join(); print(sys.argv[1:], "at start", s, "highest", top, "calls s/prompt/out", m.calls); m.close()
