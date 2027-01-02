#!/usr/bin/env python3
"""Every clamp, min and max in the core must be listed in docs/core/limits.md with its kind and reason. limits.py fails if the code has one that is not listed, or the list one that is gone."""
import pathlib, re, sys
from panel import ROOT
CALL = re.compile(r"\b(clampf|clampi|clamp|maxf|minf|maxi|mini|max|min|snappedf)\(")
def calls():
    out = []
    for f in sorted((ROOT / "game/core").glob("*.gd")):
        for n, line in enumerate(f.read_text().split("\n"), 1):
            code = line.split("##")[0]; code = re.sub(r"\s+#.*", "", code)
            for m in CALL.finditer(code):
                d, i = 0, m.end() - 1
                while i < len(code):
                    d += {"(": 1, ")": -1}.get(code[i], 0); i += 1
                    if d == 0: break
                out.append((f.stem, n, code[m.start():i]))
    return out
if __name__ == "__main__":
    have = {(f, e) for f, _, e in calls()}; listed = set(); f = None
    for line in (ROOT / "docs/core/limits.md").read_text().split("\n") if (ROOT / "docs/core/limits.md").exists() else []:
        if line.startswith("## "): f = line[3:].split(".")[0].strip()
        m = re.match(r"\| `(.+?)` \|", line)
        if m: listed.add((f, m.group(1)))
    if "-l" in sys.argv: [print(f"{f}:{n}\t{e}") for f, n, e in calls()]
    for k in sorted(have - listed): print("NOT LISTED", *k)
    for k in sorted(listed - have): print("NO LONGER IN THE CODE", *k)
    print(f"{len(have)} bounds in the code, {len(have & listed)} listed"); sys.exit(have != listed)
