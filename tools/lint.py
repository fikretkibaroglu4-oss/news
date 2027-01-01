#!/usr/bin/env python3
"""Checks the content files without starting the game: names that do not exist, effects nothing understands, texts that break the house style.
Takes a tenth of a second. Prints file, entry and reason for each finding, and exits 1 if there are any."""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
C = ROOT / "game/data/content"
found = []
load = lambda n: json.loads((C / n).read_text())
bad = lambda *a: found.append("%s: %s: %s" % a)

METRICS = {"growth", "inflation", "unemployment", "balance", "debt", "approval", "stability", "integrity", "freedom", "milex", "gdp"}
effects_gd = (ROOT / "game/sim/effects.gd").read_text()
KNOWN = set(re.findall(r'e\.has\("(\w+)"\)', effects_gd)) | set(re.findall(r'e\.get\("(\w+)"', effects_gd)) | set(re.findall(r'e\["(\w+)"\]', effects_gd)) | {"via", "ramp", "fades"}
TOKENS = set(re.findall(r'put\["(\w+)"\]', (ROOT / "game/sim/text.gd").read_text())) | set(re.findall(r'"(\w+)":', (ROOT / "game/sim/text.gd").read_text()))
icons = json.loads((ROOT / "game/assets/icons.json").read_text())
countries = json.loads((ROOT / "game/data/countries.json").read_text())
countries = countries.get("countries", next((v for v in countries.values() if isinstance(v, dict) and "FRA" in v), {}))

events = {}
for n in ["events_home", "events_world", "events_country", "events_office", "calendar"]:
    for f in C.glob(n + "*.json"):
        for k, v in load(f.name).items():
            if k in events: bad(f.name, k, "the name is used twice")
            events[k] = (f.name, v)


def effects(file, key, es):
    for e in es:
        if "m" in e and e["m"] not in METRICS: bad(file, key, "no figure is called “%s”" % e["m"])
        if "m" in e and not ("now" in e or "shift" in e): bad(file, key, "an effect on %s has no size" % e["m"])
        if "shift" in e and "for" not in e and file not in ("cabinet.json", "levers.json"): bad(file, key, "a lasting effect has no end (“for”)")
        for k in e:
            if k not in KNOWN: bad(file, key, "nothing understands the effect “%s”" % k)
        if "event" in e and e["event"] not in events: bad(file, key, "follows up with “%s”, which does not exist" % e["event"])


def text(file, key, t, most, sentence=True):
    if not t: return bad(file, key, "a text is empty")
    if len(t) > most: bad(file, key, "%d characters, at most %d: “%s…”" % (len(t), most, t[:40]))
    if '"' in t or "'" in t: bad(file, key, "straight quotes: “%s”" % t[:60])
    if "  " in t or t != t.strip(): bad(file, key, "stray spaces: “%s”" % t[:60])
    if "!" in t: bad(file, key, "exclamation mark: “%s”" % t[:60])
    if "—" in t or ";" in t: bad(file, key, "dash or semicolon: “%s”" % t[:60])
    if sentence and not re.search(r"[.?…”]$", t): bad(file, key, "no full stop: “%s”" % t[-40:])
    if not sentence and t.endswith("."): bad(file, key, "a title ends with a full stop: “%s”" % t)
    for k in re.findall(r"\{(\w+)\}", t):
        if k not in TOKENS and k != "label": bad(file, key, "unknown blank {%s}" % k)


chained = {e["event"] for _, v in events.values() for o in v.get("options", []) + [v.get("ignored", {})] for e in o.get("effects", []) + o.get("else", {}).get("effects", []) if "event" in e}
in_code = "".join(p.read_text() for p in (ROOT / "game/sim").glob("*.gd")) + "".join((C / n).read_text() for n in ("policies.json", "actions.json", "projects.json"))
for k, (f, v) in events.items():
    for field, most, s in [("title", 90, False), ("text", 420, True)]: text(f, k, v.get(field, ""), most, s)
    if len(v.get("options", [])) < 2: bad(f, k, "fewer than two answers")
    for o in v.get("options", []):
        text(f, k, o["label"], 80, False); text(f, k, o["result"], 220); effects(f, k, o.get("effects", []))
        if ("chance" in o) != ("else" in o): bad(f, k, "“%s” has a chance without an else, or the reverse" % o["label"])
        if "else" in o: text(f, k, o["else"]["result"], 220); effects(f, k, o["else"]["effects"])
    if "ignored" in v: effects(f, k, v["ignored"].get("effects", []))
    if v.get("chained") and k not in chained and '"%s"' % k not in in_code: bad(f, k, "nothing ever leads to this event")
    for w in v.get("when", []):
        if w[0] == "is" and any(i not in countries for i in w[1]): bad(f, k, "unknown country in %s" % w)
for k, v in load("policies.json").items():
    text("policies.json", k, v["title"], 60, False); text("policies.json", k, v["text"], 200); text("policies.json", k, v["result"], 220); effects("policies.json", k, v["effects"])
for k, v in load("projects.json").items():
    text("projects.json", k, v["title"], 40, False); text("projects.json", k, v["text"], 120); effects("projects.json", k, v["effects"])
    if v["icon"] not in icons: bad("projects.json", k, "no icon “%s”" % v["icon"])
measures, levers, actions, projects = load("measures.json"), load("levers.json"), load("actions.json"), load("projects.json")
for k, v in measures.items():
    for w in ("up", "down"):
        if w in v: text("measures.json", k, v[w]["title"], 60, False); effects("measures.json", k, v[w]["effects"])
needs, life = load("needs.json"), json.loads((ROOT / "game/data/circumstances.json").read_text())
for p, v in needs["problems"].items():
    for w in v["when"]:
        if w[0] in needs["life"] and w[0] not in life["list"]: bad("needs.json", p, "no figures for the sign “%s”" % w[0])
for kind, file in (("lever", levers), ("own", measures), ("policy", load("policies.json")), ("project", projects)):
    for k in set(file) ^ set(needs["fits"][kind]): bad("needs.json", k, "every decision needs a purpose here, and nothing else does")
    for k, v in needs["fits"][kind].items():
        for part in ([v] if kind in ("policy", "project") else v.values()):
            for p in part.get("for", []) + part.get("hurts", []):
                if p not in needs["problems"]: bad("needs.json", k, "no problem is called “%s”" % p)
for k, v in measures.items():
    for i in v.get("in", []) + v.get("none", []) + v.get("unsure", []):
        if i not in countries: bad("measures.json", k, "unknown country %s" % i)
online, codes = (json.loads((ROOT / "game/data" / n).read_text()) for n in ("sources.json", "codes.json"))
for k, v in online["sources"].items():
    if not v["host"].startswith("https://") or not v["url"].startswith(v["host"]): bad("sources.json", k, "an address outside its own host, or without encryption")
for k, v in online["topics"].items():
    for f in v["from"]:
        if f[0] not in online["sources"]: bad("sources.json", k, "no source is called “%s”" % f[0])
for i in set(countries) ^ set(codes): bad("codes.json", i, "the country is missing here or in countries.json")
for k, v in actions.items():
    if v["icon"] not in icons: bad("actions.json", k, "no icon “%s”" % v["icon"])
    effects("actions.json", k, v.get("effects", []))
for p, v in load("cabinet.json")["posts"].items():
    if v["icon"] not in icons: bad("cabinet.json", p, "no icon “%s”" % v["icon"])
    for b in v["briefs"].values(): effects("cabinet.json", p, b["effects"])
moves = load("rivals.json")["moves"]
# What the reader can name must exist, and every measure must have phrases to learn from.
learned = {l.split(": ")[0] for l in (ROOT / "tools/ai/phrases.txt").read_text().splitlines() if ": " in l and not l.startswith("#")}
shipped = set((ROOT / "game/data/reader_words.txt").read_text().split("\n\n")[1].split("\n"))
real = set(measures) | set(levers) | {"A:" + k for k in actions} | {"P:" + k for k in projects} | {"R:" + k for k in moves} | {"C:cabinet", "X:none", "X:refuse"}
for k in learned - real: bad("phrases.txt", k, "names nothing in the game")
for k in real - learned - {"R:answer"}: bad("phrases.txt", k, "has no phrases, so it cannot be written")
if learned != shipped: bad("reader_words.txt", "classes", "the model is older than phrases.txt. Run tools/ai/build.py")
names = load("names.json")
for g in list(names["regions"].values()) + list(names["countries"].values()):
    if g not in names["groups"]: bad("names.json", g, "no such group of names")
print("\n".join(found) if found else "Content is clean: %d events, %d measures, %d projects." % (len(events), len(measures), len(projects)))
sys.exit(bool(found))
