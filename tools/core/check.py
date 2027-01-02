#!/usr/bin/env python3
"""Everything that must hold in the new core (docs/core/expectations.md, H). check.py [quick] [-v]; about six minutes on four processors, quick about one. Needs godot in the path."""
import concurrent.futures as cf, os, subprocess, sys, time
from panel import ROOT
quick = "quick" in sys.argv
JOBS = [["door"], ["burden"], ["source"], ["repeat"], ["same", "0"], ["extreme", "0"], ["fuzz", "1"]] if quick else \
    [["books", "1"], ["books", "2"], *[["possible", str(s)] for s in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, -11, -12)], *[["same", str(k)] for k in range(4)], *[["extreme", str(k)] for k in range(3)], ["fuzz", "1"], ["fuzz", "2"], ["fuzz", "3"], ["repeat"], ["door"], ["burden"], ["source"]]
def run(job):
    t = time.time()
    try: r = subprocess.run(["godot", "--headless", "--path", str(ROOT / "game"), "-s", "res://core/checks/checks.gd", "--", *job], capture_output=True, text=True, timeout=400); text = r.stdout + r.stderr; code = r.returncode
    except subprocess.TimeoutExpired as e: text, code = "FAIL %s: no end after 400 s" % job, 1
    lines = [l for l in text.split("\n") if l.startswith(("ok", "FAIL", "     "))]; broken = [l for l in text.split("\n") if "ERROR" in l]
    return job, lines + ["FAIL " + b for b in broken[:5]], code or len(broken), time.time() - t
bad = subprocess.run([sys.executable, str(ROOT / "tools/core/limits.py")]).returncode; good = 0
with cf.ThreadPoolExecutor(os.cpu_count() or 2) as pool:
    for job, lines, code, t in pool.map(run, JOBS):
        fails = [l for l in lines if l.startswith("FAIL")]; n = sum(l.startswith("ok") for l in lines); good += n; bad += len(fails) + (1 if code and not fails else 0) + (n == 0 and not fails)
        print("%-12s %3d ok, %d failed, %3.0f s" % (" ".join(job), n, len(fails), t), *["\n   " + l for l in lines if not l.startswith("ok") and "-v" in sys.argv or l.startswith("FAIL")], flush=True)
print("PASSED" if not bad else "FAILED", "with %d statements that hold and %d that do not" % (good, bad)); sys.exit(bool(bad))
