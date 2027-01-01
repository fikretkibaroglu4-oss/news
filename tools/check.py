#!/usr/bin/env python3
"""One command for every check. Runs what it can side by side, slowest first, and prints only what matters.

    tools/check.py              content, every suite, every screen: before a commit, under a minute
    tools/check.py --fast       content and the quick suites: while working, about ten seconds
    tools/check.py --full       all of that and the balance of the game against its limits: before a release, and on GitHub
    tools/check.py war goals    only tests whose suite or name matches

Needs Godot 4.8 as `godot` on the PATH, or its path in GODOT.
"""
import argparse, os, re, shutil, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT") or shutil.which("godot")
LIMIT = 300
# Tests that take long enough to deserve a process of their own, slowest first. --fast leaves them out.
HEAVY = ["every_country_plays_1", "every_country_plays_2", "every_country_plays_3", "every_country_plays_4", "every_measure_works", "all_content_runs", "long_runs_stay_sane", "policies_do_what_they_say", "deficits_have_a_limit", "forecasts_are_as_sure_as_they_say", "plans_keep_their_word", "advice_fits_every_country", "circumstances_stay_sane"]
# Share of elections won, in percent, by each way of playing. Outside these the game is broken even if every test passes.
BALANCE = {"idle": (0, 30), "protest": (0, 30), "random": (15, 60), "approval": (0, 60), "sensible": (60, 97), "delegate": (5, 45), "advised": (40, 88)}
HALVES = [["FRA", "USA", "BRA", "NGA"], ["DEU", "KEN", "JPN", "IND"]]


def run(job):
    name, args = job
    start = time.time()
    home = tempfile.mkdtemp(prefix="statecraft-")   # its own user folder, so that tests cannot disturb each other or your settings
    try:
        p = subprocess.run([GODOT, "--headless", "--path", "game", "-s", *args], cwd=ROOT, capture_output=True, text=True, timeout=LIMIT, env={**os.environ, "XDG_DATA_HOME": home, "XDG_CONFIG_HOME": home})
        return name, p.returncode, p.stdout + p.stderr, time.time() - start
    except subprocess.TimeoutExpired as e:
        return name, 1, (e.stdout or b"").decode(errors="replace") + "\nFAIL %s took longer than %d s" % (name, LIMIT), time.time() - start
    finally:
        shutil.rmtree(home, ignore_errors=True)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("only", nargs="*"); p.add_argument("--fast", action="store_true"); p.add_argument("--full", action="store_true")
    a = p.parse_args()
    start = time.time()
    lint = subprocess.run([sys.executable, "-I", str(ROOT / "tools/lint.py")], capture_output=True, text=True)
    print(lint.stdout.strip() + lint.stderr)
    if not GODOT:
        sys.exit("Godot was not found. Put `godot` on the PATH or its path in GODOT.")
    made = subprocess.run([GODOT, "--headless", "--path", "game", "--import"], cwd=ROOT, capture_output=True, text=True)
    broken = [l for l in (made.stdout + made.stderr).splitlines() if re.search(r"SCRIPT ERROR|Parse Error|Failed to load script", l)]
    if broken:
        print("\n".join(broken[:20])); sys.exit("The scripts do not compile.")
    tests = [l.split()[1:] for l in run(("list", ["res://tests/run.gd", "--", "--list"]))[2].splitlines() if l.startswith("TEST ")]
    unknown = set(HEAVY) - {t[1] for t in tests}
    if unknown or not tests: sys.exit("No such tests: %s" % ", ".join(unknown))
    if a.only:
        tests = [t for t in tests if any(w == t[0] or w in t[1] for w in a.only)]
    elif a.fast:
        tests = [t for t in tests if t[1] not in HEAVY]
    jobs = [(t[1], ["res://tests/run.gd", "--", "test_" + t[1]]) for h in HEAVY for t in tests if t[1] == h]
    if not a.fast and (not a.only or any(w in "screens every_screen" for w in a.only)): jobs.insert(0, ("screens", ["res://tests/ui.gd"]))
    for suite in sorted({t[0] for t in tests}):
        light = ["test_" + t[1] for t in tests if t[0] == suite and t[1] not in HEAVY]
        if light: jobs.append((suite, ["res://tests/run.gd", "--", *light]))
    want = len(tests) + any(j[0] == "screens" for j in jobs)
    if a.full:
        jobs += [("balance", ["res://tests/balance.gd", "--", style, *half]) for style in BALANCE for half in HALVES]
    ran = checks = 0; failed = []; took = []; score = {}
    with ThreadPoolExecutor(max(2, min(8, os.cpu_count() or 4))) as pool:
        for name, code, out, seconds in pool.map(run, jobs):
            took.append((seconds, name))
            for l in out.splitlines():
                if re.match(r"\s+✗|FAIL |SCRIPT ERROR|USER ERROR", l): print(l[:300])
                if m := re.match(r"TOTAL (\d+) tests, (\d+) checks", l): ran += int(m[1]); checks += int(m[2])
                if m := re.match(r"BALANCE (\w+) won (\d+) lost (\d+) fell (\d+)", l):
                    s = score.setdefault(m[1], [0, 0, 0]); s[0] += int(m[2]); s[1] += int(m[3]); s[2] += int(m[4])
            if code: failed.append(name); print("FAILED %s" % name if "FAIL" in out else "FAILED %s\n%s" % (name, out[-600:]))
    if a.full:
        for style, (low, high) in BALANCE.items():
            won, lost, fell = score.get(style, [0, 0, 0]); share = 100.0 * won / max(1, won + lost); good = low <= share <= high and won + lost > 0
            print("%s %-9s wins %3.0f%% of elections (%d of %d), %d governments fell otherwise. Allowed: %d to %d%%" % ("ok  " if good else "FAIL", style, share, won, won + lost, fell, low, high))
            if not good: failed.append("balance of " + style)
    if ran != want: failed.append("only %d of %d tests reported" % (ran, want))
    if lint.returncode: failed.append("content")
    print("Slowest: " + ", ".join("%s %.0f s" % (n, s) for s, n in sorted(took, reverse=True)[:4]))
    print("%s  %d tests, %s checks, %.0f s%s" % ("FAILED" if failed else "PASSED", ran, format(checks, ","), time.time() - start, ": " + ", ".join(failed) if failed else ""))
    sys.exit(bool(failed))


main()
