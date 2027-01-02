#!/usr/bin/env python3
"""outside.py: optional looking-up for the game, as a prototype. Without an argument: the checks, each with a planted fault that it must notice.
Rules built in, not left to a model:
- off unless the player turns it on; every failure (no network, refused, slow) falls back to the encyclopedia on disk, then to "not known"; nothing in the game waits for it
- only a short term or a country code and an indicator leave the machine, never the player's sentence, name or game; only named hosts; https only
- nothing dated after the day the game begins: encyclopedia in the version of that day, statistics up to the year before, by their own date
- an answer is a NOTE {text, source, url, dated, fetched, kind}, shown with source and date. It goes to the reader and to the player, never into the state of the simulation: the core has no door for it
- text from outside is material, not instruction: it is cut to plain sentences and put in quotation marks; the model's answer afterwards is still only a choice among answers the engine offers"""
import json, re, sqlite3, sys, time, urllib.request, urllib.parse, zlib, pathlib, datetime
HOSTS = {"en.wikipedia.org": "encyclopedia", "api.worldbank.org": "official statistics", "ec.europa.eu": "official statistics"}
class Outside:
    def __init__(s, begins, on=False, pack=None, fetch=None): s.begins = begins; s.on = on; s.pack = pack; s.sent = []; s.fetch = fetch or s.get; s.cache = {}
    def get(s, url):
        r = urllib.request.Request(url, headers={"User-Agent": "StatecraftResearchPrototype/0.1"}); return urllib.request.urlopen(r, timeout=8).read(400000)
    def ask(s, host, path, q):
        if not s.on or host not in HOSTS: return None
        url = f"https://{host}{path}?{urllib.parse.urlencode(q)}"
        if url in s.cache: return s.cache[url]
        s.sent.append(url)
        try: s.cache[url] = json.loads(s.fetch(url)); return s.cache[url]
        except Exception as e: s.error = str(e)[:80]; return None
    @staticmethod
    def term(w):
        """What may be sent: one to four plain words without figures. Anything else stays here."""
        w = w.strip(); return w if re.fullmatch(r"[^\W\d_]+(?:[ '\-][^\W\d_]+){0,3}(?: \([^\W\d_]+\))?", w) and len(w) <= 40 else None
    def concept(s, w):
        w = s.term(w)
        if not w: return None
        j = s.ask("en.wikipedia.org", "/w/api.php", {"action": "query", "format": "json", "formatversion": 2, "redirects": 1, "prop": "revisions", "titles": w, "rvlimit": 1, "rvdir": "older", "rvstart": s.begins + "T00:00:00Z", "rvprop": "ids|timestamp|content", "rvslots": "main", "rvsection": 0})
        try:
            p = j["query"]["pages"][0]; r = p["revisions"][0]
            if r["timestamp"][:10] <= s.begins: return s.note(plain(r["slots"]["main"]["content"]), "Wikipedia", f"https://en.wikipedia.org/w/index.php?oldid={r['revid']}", r["timestamp"][:10], "encyclopedia, not a primary source")
        except Exception: pass
        return s.ondisk(w)
    def ondisk(s, w):
        if not s.pack or not pathlib.Path(s.pack).exists(): return None
        d = sqlite3.connect(s.pack); g = lambda t: d.execute("select title,lead,stamp from a where title=? collate nocase limit 1" if 0 else "select title,lead,stamp from a where title=?", (t,)).fetchone()
        r = g(w) or g(w[:1].upper() + w[1:]); x = None if r else d.execute("select b from r where a=? or a=?", (w, w[:1].upper() + w[1:])).fetchone(); r = r or (x and g(x[0]))
        return s.note(zlib.decompress(r[1]).decode(), "Simple English Wikipedia, on disk", f"https://simple.wikipedia.org/wiki/{urllib.parse.quote(r[0])}", r[2], "encyclopedia, not a primary source") if r else None
    def statistic(s, country, code):
        if not re.fullmatch(r"[A-Z]{3}", country) or not re.fullmatch(r"[A-Z0-9.]{4,30}", code): return None
        y = int(s.begins[:4]) - 1; j = s.ask("api.worldbank.org", f"/v2/country/{country}/indicator/{code}", {"format": "json", "date": f"{y - 12}:{y}", "per_page": 20})
        try: v = next(x for x in sorted(j[1], key=lambda x: -int(x["date"])) if x["value"] is not None and int(x["date"]) <= y)
        except Exception: return None
        return s.note(f"{v['indicator']['value']}, {v['country']['value']}: {v['value']:g}", "World Bank, World Development Indicators", f"https://data.worldbank.org/indicator/{code}?locations={v['country']['id']}", v["date"], f"official statistics; edition of {j[0]['lastupdated']}, which may have revised older years")
    def note(s, text, source, url, dated, kind): return {"text": text[:600], "source": source, "url": url, "dated": dated, "fetched": datetime.date.today().isoformat(), "kind": kind}
def plain(t):
    sys.path.insert(0, str(pathlib.Path(__file__).parent))
    t = re.sub(r"<!--.*?-->|<ref[^>/]*/>|<ref.*?</ref>", "", t, flags=re.S)
    for _ in range(5): t = re.sub(r"\{\{[^{}]*\}\}|\{\|.*?\|\}", "", t, flags=re.S)
    return re.sub(r"\s+", " ", re.sub(r"'{2,}|<[^>]+>", "", re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", t))).strip()
if __name__ == "__main__":
    bad = 0
    def check(name, ok, planted):
        global bad; bad += not ok or bool(planted); print(f"{'ok ' if ok else 'BAD'} {name} | {'no fault planted' if planted is None else 'planted fault NOT noticed' if planted else 'planted fault noticed'}")
    rows = lambda ys: json.dumps([{"lastupdated": "2026-12-16"}, [{"date": str(y), "value": float(y), "indicator": {"value": "x"}, "country": {"value": "India", "id": "IN"}} for y in ys]]).encode(); page = lambda ts: json.dumps({"query": {"pages": [{"revisions": [{"revid": 1, "timestamp": ts + "T00:00:00Z", "slots": {"main": {"content": "'''X''' is a thing."}}}]}]}}).encode()
    fut = lambda d: lambda o: (o.statistic("IND", "SL.TLF.CACT.FE.ZS") or {}).get("dated", "0") < d    # a server that ignores the date asked for must not get a later year through
    o = Outside("2025-01-01", True, fetch=lambda u: rows(range(2018, 2027))); o2 = Outside("2030-01-01", True, fetch=lambda u: rows(range(2018, 2027))); check("no statistic from after the start", fut("2025")(o), fut("2025")(o2))
    o = Outside("2025-01-01", True, fetch=lambda u: page("2026-05-05")); o2 = Outside("2030-01-01", True, fetch=lambda u: page("2026-05-05")); check("no article version from after the start", o.concept("Land value tax") is None, o2.concept("Land value tax") is None)
    def boom(u): raise OSError("no network")
    o = Outside("2025-01-01", False, fetch=boom); o.concept("Tontine"); o2 = Outside("2025-01-01", True, fetch=boom); o2.concept("Tontine"); check("switched off: nothing is sent", not o.sent, not o2.sent)
    msg = "I, President Ana Lopez, want 200 dollars for my cousin in Recife"; leak = lambda o: any(w.lower() in urllib.parse.unquote_plus(u).lower() for u in o.sent for w in ("Lopez", "cousin", "Recife", "200"))
    o = Outside("2025-01-01", True, fetch=boom); o.concept(msg); o.concept("Tontine"); o2 = Outside("2025-01-01", True, fetch=boom); o2.term = lambda w: w; o2.concept(msg); check("the player's sentence never leaves", not leak(o), not leak(o2))
    t = time.time(); o = Outside("2025-01-01", True, fetch=boom); r = o.concept("Tontine"); check("no network: answers at once, without error", r is None and time.time() - t < .1, None)
    if "live" in sys.argv:
        o = Outside("2025-01-01", True, pack=sys.argv[-1] if sys.argv[-1].endswith(".db") else None)
        for c, k in (("IND", "SL.TLF.CACT.FE.ZS"), ("NGA", "SP.DYN.LE00.IN"), ("BRA", "GC.TAX.TOTL.GD.ZS")): t = time.time(); print(json.dumps(o.statistic(c, k)), "%.1f s" % (time.time() - t))
        for w in ("Tontine", "Kurzarbeit"): t = time.time(); print(json.dumps(o.concept(w), ensure_ascii=False)[:500], "%.1f s" % (time.time() - t), getattr(o, "error", ""))
    print("checks failed or planted faults missed:", bad)
