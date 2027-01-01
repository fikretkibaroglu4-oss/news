#!/usr/bin/env python3
"""tools/cache -> game/data/countries.json and world.json. Run with python3 -I after fetch.py and map/build.sh.

Status of a fact:
  verified   published statistic, and where a second source also publishes it the two agree (TOL)
  estimated  modelled by the source, an IMF figure no second source confirms, sources disagree, or derived here
  missing    no value found. Where no office publishes a figure, the middle of the most similar countries stands in, marked "estimated"
             with the source "peers", so that a reader can tell it from a published one.
Nothing dated after 2025 enters a fact, except leaders, whose term must cover 1 January 2026."""
import difflib, csv, datetime, json, math, pathlib, re, statistics, subprocess, unicodedata
ROOT = pathlib.Path(__file__).resolve().parents[2]; RAW = ROOT / "tools/cache/data"; MAP = ROOT / "tools/cache/map"; OUT = ROOT / "game/data"
START, LAST = "2026-01-01", 2025
TOL = {"gdp": ("rel", .05), "population": ("rel", .03), "growth": ("abs", .75), "inflation": ("abs", 1.0), "debt": ("abs", 5.0), "balance": ("abs", 1.0), "unemployment": ("abs", 1.0)}
IMFID = {"XKX": "UVK", "PSE": "WBG"}
def raw(n): return json.loads((RAW / f"{n}.json").read_text())
def have(n): return (RAW / f"{n}.json").exists()
def series(n):
    out = {}
    for c, y, v in raw(n)["data"]["rows"]:
        if y <= LAST: out.setdefault(c, {})[y] = v
    return out
ids = [i for i in json.loads((OUT / "map.json").read_text())["countries"] if i not in ("ATA", "ESH", "VAT", "ZZZ")]
assert len(ids) == 196
WB = {k: series("wb_" + k) for k in ("gdp", "growth", "inflation", "unemployment_ilo", "debt", "balance", "milex", "population", "pop_growth", "openness", "oil_rents", "gas_rents", "energy_imports")}
# What standing policies start from: [indicator, the total it is a share of]. Shares are turned into percent of GDP for the same year, so those count as estimates.
LEVELS = {"revenue": ["revenue"], "spending": ["spending"], "income_tax": ["income_tax_share", "revenue"], "sales_tax": ["sales_tax_share", "revenue"], "interest": ["interest_share", "spending"], "transfers": ["transfers_share", "spending"], "wages": ["wages_share", "spending"],
          "investment": ["investment"], "health": ["health"], "schools": ["schools"], "research": ["research"], "tariff": ["tariff"], "renewables": ["renewables"], "migrants": ["migrants"], "homicides": ["homicides"]}
LW = {k: series("wb_" + k) for k in {n for v in LEVELS.values() for n in v}}
def level(i, k):
    part, of = LEVELS[k][0], LEVELS[k][1:]
    s = LW[part].get(i, {})
    if of: s = {y: v * LW[of[0]][i][y] / 100 for y, v in s.items() if y in LW[of[0]].get(i, {})}
    v, y = last({y: v for y, v in s.items() if (v >= 0 or k == "investment") and v <= 200}, 2015)   # above that the source is in error (Somalia: spending of 167,203 percent)
    return {"v": None, "status": "missing"} if v is None else {"v": round(v, 2), "source": "wb", "date": str(y), "status": "estimated" if of or y < 2024 else "verified"}   # the same rule as for the main figures
WGI = {k: series("wgi_" + k) for k in ("stability", "integrity", "freedom")}
IMF = {k: {c: {int(y): v for y, v in s.items() if int(y) <= LAST} for c, s in raw("imf_" + k)["data"].items()} for k in ("gdp", "growth", "inflation", "unemployment", "debt", "balance", "population")}
def un(i, grp, item): return {y: v for it, y, v in raw("un_" + i)["data"][grp] if it == item and y <= LAST} if have("un_" + i) else {}
GDP = "Gross Domestic Product (GDP)"
def scaled(s, f): return {y: v * f for y, v in s.items()}
def last(s, oldest=2019):
    y = max((y for y in s if y >= oldest), default=None)
    return (s[y], y) if y else (None, None)
def near(k, a, b):
    kind, t = TOL[k]; return abs(a - b) <= (t * max(abs(a), abs(b)) if kind == "rel" else t)
# Outside these limits a published number is taken for an error in the source and skipped (Somalia: debt of 345,000 percent of GDP).
LIMIT = {"debt": (0, 400), "balance": (-60, 60), "unemployment": (0, 80), "milex": (0, 60), "growth": (-60, 100)}
def choose(k, options, modelled=()):
    """options: [(source, series)] in order of preference. Newest year wins, then order."""
    if k in LIMIT: options = [(src, {y: v for y, v in s.items() if LIMIT[k][0] <= v <= LIMIT[k][1]}) for src, s in options]
    best = None
    for src, s in options:
        v, y = last(s)
        if v is not None and (best is None or y > best[1]): best = (v, y, src)
    if best is None: return {"v": None, "status": "missing"}
    v, y, src = best
    others = [s[y] for o, s in options if o != src and y in s]
    if src in modelled or (others and k in TOL and not any(near(k, v, o) for o in others)): st = "estimated"
    elif y < 2024: st = "estimated"   # an old figure stands in for the start of 2026
    elif others: st = "verified"
    else: st = "verified" if src in ("wb", "sipri") else "estimated"
    return {"v": round(v, 4), "source": src, "date": str(y), "status": st}

# --- Gaps --------------------------------------------------------------------
AMOUNT = re.compile(r"\$?(-?[\d.,]+) ?(trillion|billion|million)?.*?\((?:FY)?(20\d\d)")
def factbook_share(i, field, oldest=2014):
    """A percentage in the World Factbook, newest first: (value, year)."""
    found = []
    for k, t in FB[i].get(field, {}).items():
        m = re.search(r"(-?[\d.]+)% (?:of GDP )?\((20\d\d)", t)
        if m and oldest <= int(m[2]) <= LAST and "national budget" not in t and (float(m[1]) > 0 or field in ("debt", "prices")): found.append((int(m[2]), float(m[1])))
    return max(found)[::-1] if found else None
def factbook_budget(i, part):
    """Revenue or spending in dollars, as a share of that year's economy. Amounts that cannot be right are left out."""
    m = AMOUNT.search(FB[i].get("budget", {}).get(part, "")); gdp = WB["gdp"].get(i, {}) or scaled(IMF["gdp"].get(IMFID.get(i, i), {}), 1e9) or un(i, "current", GDP)
    if not m or int(m[3]) not in gdp: return None
    v = float(m[1].replace(",", "")) * {"trillion": 1e12, "billion": 1e9, "million": 1e6}.get(m[2], 1) / gdp[int(m[3])] * 100
    return (v, int(m[3])) if 5 <= v <= (200 if i in ("TUV", "NRU") else 110) else None   # aid alone is larger than the economy in the smallest island states
def from_factbook(f, got):
    return f if f["v"] is not None or not got else {"v": round(got[0], 2), "source": "cia", "date": str(got[1]), "status": "estimated"}
FIGURE = {(c["c"], c["k"]): c for c in json.loads((pathlib.Path(__file__).parent / "curated.json").read_text())["figures"]}
def curated(i, k, f):
    """A figure read on the page of the office that publishes it, for countries the big databases leave out."""
    c = FIGURE.get((i, k)); return f if f["v"] is not None or not c else {"v": c["v"], "source": "fig_%s_%s" % (i, k), "date": c["date"], "status": "estimated"}
def similar(i, have, n=15, small=False):
    """The n countries closest in income per head, and for armies also in size, among those that have the figure."""
    rich = lambda c: math.log(c["facts"]["gdp"]["v"] / c["facts"]["population"]["v"]); big = lambda c: math.log(c["facts"]["population"]["v"])
    me = rows[i]; return sorted((j for j in rows if j != i and have(rows[j]) is not None), key=lambda j: abs(rich(rows[j]) - rich(me)) + (.4 * abs(big(rows[j]) - big(me)) if small else 0))[:n]
def peers(v, n=15): return {"v": round(v, 2), "source": "peers", "date": "middle of the %d most similar countries" % n, "status": "estimated"}

# --- Names, regions, borders from Natural Earth ------------------------------
SHP = next((MAP / "ne_10m_admin_0_countries").glob("*.shp")); MS = str(ROOT / "tools/map/node_modules/.bin/mapshaper")
text = subprocess.run([MS, str(SHP), "-filter-fields", "ADM0_A3,ISO_A3_EH,ISO_A2_EH,WIKIDATAID,NAME,NAME_EN,NAME_LONG,FORMAL_EN,SUBREGION,UN_A3", "-o", "-", "format=csv"], capture_output=True, text=True, check=True).stdout
fix = {"KOS": "XKX", "PSX": "PSE", "SDS": "SSD"}
NE = {}
for r in csv.DictReader(text.splitlines()): NE[fix.get(r["ADM0_A3"], r["ADM0_A3"])] = r
subprocess.run([MS, str(MAP / "world.json"), "-o", str(MAP / "topo.json"), "format=topojson", "force"], capture_output=True, check=True)
topo = json.loads((MAP / "topo.json").read_text()); users = {}
def arcs(x):
    if isinstance(x, int): yield x if x >= 0 else ~x
    else:
        for e in x: yield from arcs(e)
for g in next(iter(topo["objects"].values()))["geometries"]:
    for a in set(arcs(g.get("arcs", []))): users.setdefault(a, set()).add(g["properties"]["id"])
neighbors = {i: set() for i in ids}; shore = set()
for u in users.values():
    if len(u) == 1: shore |= u
    for a in u:
        if a in neighbors: neighbors[a] |= {b for b in u if b != a and b in neighbors}
CASPIAN = {"KAZ", "TKM", "AZE"}   # a shore on a closed sea only
landlocked = {i for i in ids if i not in shore} | CASPIAN

CUR = json.loads((pathlib.Path(__file__).parent / "curated.json").read_text())

# --- People ------------------------------------------------------------------
WD = raw("wikidata")["data"]; LABEL = WD["labels"]
COUNTRY = {}
for q, c in WD["countries"].items(): COUNTRY.setdefault(fix.get(c["iso"], c["iso"]), c)
def day(r, k): d = r.get(k) or ""; return d.replace("-00", "-01") if d[:1].isdigit() else ""
def current(rows): return [r for r in rows if day(r, "start") <= START and not (day(r, "end") and day(r, "end") <= START)]
def plain(t): return re.sub(r"[^a-z ]", "", unicodedata.normalize("NFKD", t.replace("-", " ").replace("ı", "i").replace("ł", "l").replace("ø", "o").replace("đ", "d").replace("’", "").replace("ə", "a")).lower())
ISO2 = {**{NE[i]["ISO_A2_EH"]: i for i in ids}, **fix}; MONO = {"JPN", "ESP"}   # rulers known by one name
OFFICE = {}
for x in raw("wikidata_offices")["data"]: OFFICE.setdefault((ISO2.get(x["iso"], x["iso"]), x["kind"]), []).append(x)
def wikidata_leader(i, k):
    """[names], since, ended later. Terms of the office itself come first; the shorter "head of" statements fill gaps."""
    rows = [x for x in OFFICE.get((i, k), []) if x["s"] <= START and len(x.get("pLabel", "").split()) + (i in MONO) >= 2 and not re.fullmatch(r"Q\d+", x["pLabel"])]
    if rows and i not in ("AND", "BIH", "SMR"):
        newest = max(x["s"] for x in rows); group = [x for x in rows if x["s"] == newest]
        return sorted({x["pLabel"] for x in group})[:1], newest, any(x.get("e", "") > START for x in group)
    rows = current(COUNTRY.get(i, {}).get(k, [])); rows = [r for r in rows if r["rank"] == "preferred"] or rows
    if not rows: return None
    newest = max(day(r, "start") for r in rows)
    if i == "SMR" and newest < "2025-10-01": return None   # captains regent serve six months: this entry is out of date
    group = rows if i in ("AND", "BIH") else [r for r in rows if day(r, "start") == newest]
    return sorted({LABEL.get(r["v"], r["v"]) for r in group}), newest, False
# The UN list is a table in a PDF: segments of each line go to the nearest of its four columns.
ALIAS = {"naoero": "NRU", "bolivia plurinational state of": "BOL", "brunei darussalam": "BRN", "cabo verde": "CPV", "cote divoire": "CIV", "czech republic": "CZE", "democratic peoples republic of korea": "PRK", "democratic republic of the congo": "COD", "congo": "COG",
  "eswatini": "SWZ", "iran islamic republic of": "IRN", "lao peoples democratic republic": "LAO", "micronesia federated states of": "FSM", "myanmar": "MMR", "north macedonia": "MKD", "republic of korea": "KOR", "republic of moldova": "MDA", "moldova": "MDA",
  "russian federation": "RUS", "sao tome and principe": "STP", "state of palestine": "PSE", "syrian arab republic": "SYR", "syria": "SYR", "timor leste": "TLS", "turkiye": "TUR", "united kingdom of great britain and northern ireland": "GBR", "united kingdom": "GBR",
  "united republic of tanzania": "TZA", "united states of america": "USA", "venezuela bolivarian republic of": "VEN", "viet nam": "VNM", "netherlands": "NLD", "netherlands kingdom of the": "NLD", "china": "CHN", "gambia": "GMB", "bahamas": "BHS", "serbia": "SRB", "czechia": "CZE"}
for i in ids:
    for k in ("NAME", "NAME_EN", "NAME_LONG", "FORMAL_EN"): ALIAS.setdefault(plain(NE[i][k]), i)
HONOR = re.compile(r"^(his|her|their|son|sa|su|h\.?e\.?|excelent\w+|the (right )?honou?rable|the most|dr\.? the|excellence|majest|serene|royal|highness)\b.*(excellen|majest|highness|honou?rable|altesse|alteza|señora?)|^(excelent\w+ señora?|the (right |rt\.? )?hono?u?rable|the honourable)$|^his holiness", re.I)
TITLE = re.compile(r"^((brigadier \(ret'd\)|mr|mrs|ms|miss|dr|prof|professor|eng|gen|general|lt|army|sir|dame|hon|monsieur|madame|monseigneur|don|doña|señora?|sheikh|m)\b\.?\s+)+", re.I)
def un_list():
    out, lost = {}, []
    text = re.sub(r"\f", "\n", raw("un_protocol")["data"]); parts = re.split(r"(?m)^(?=.*COUNTRY\s+HEAD OF STATE)", text)[1:]
    for p in parts:
        lines = p.split("\n"); head = lines[0]
        mid = [head.index("COUNTRY") + 3, head.index("HEAD OF STATE") + 6, head.index("HEAD OF GOV") + 9, head.index("MINISTER") + 10]
        cells = {0: [], 1: [], 2: []}; dates = {1: [], 2: []}; part = "name"
        for l in lines[1:]:
            if "Full Title" in l: part = "title"
            if "Date of App" in l: part = "date"; l = l.replace("Date of Appointment", " " * 19)
            for m in re.finditer(r"\S+(?: \S+)*", l):
                c = min(range(4), key=lambda k: abs((m.start() + m.end()) / 2 - mid[k])); t = m.group()
                if part == "name" and c < 3: cells[c].append(t)
                elif part == "date" and c in dates and re.fullmatch(r"\d\d-[A-Z][a-z]{2}-\d\d", t): dates[c].append(datetime.datetime.strptime(t, "%d-%b-%y").strftime("%Y-%m-%d") if int(t[-2:]) < 27 else "19" + t[-2:] + "-01-01")
        i = ALIAS.get(re.sub(" +", " ", plain(" ".join(cells[0]))).strip())
        if i is None: lost.append(" ".join(cells[0])); continue
        got = {}
        for c, k in ((1, "head_of_state"), (2, "head_of_government")):
            people = []
            for t in cells[c]:
                if HONOR.search(t): people.append("")
                elif people: people[-1] = (people[-1] + " " + t).strip()
                else: people.append(t)
            people = [re.sub(r"\s*,.*$", "", TITLE.sub("", x)).strip() for x in people if x.strip(" .")]
            if any(re.search(r"\b(Mr|Mrs|Ms|Dr|Monsieur|Madame)\b", x) for x in people): people = ["?"]   # two columns ran together: the name must come from elsewhere
            got[k] = {"names": people, "since": max(dates[c]) if dates[c] else "", "none": any("No Prime" in x for x in people)}
        out[i] = got
    if lost: print("UN list, rows not matched:", lost)
    return out
UNL = un_list()
WORDS = re.compile(r"\b(same as|head of state|emperor|king|queen|president|minister|general|le|division|his|her|majesty|highness|colonel|captain)\b", re.I)
def whole(names): return bool(names) and all(len(n.split()) >= 2 and len(n.split()) <= 6 and not WORDS.search(n) and "?" not in n for n in names)
CHANGED = []
MONTH = "January February March April May June July August September October November December".split()
FB = {i: raw("factbook")["data"]["countries"].get(NE[i]["ISO_A2_EH"] if NE[i]["ISO_A2_EH"] != "-99" else {"XKX": "XK"}.get(i, ""), {}) for i in ids}
DISAGREE = []
def factbook_name(t):
    """The person in a Factbook entry such as "Prime Minister KIM Min-seok (since 3 July 2025)", without the title."""
    m = re.match(r"(?:note: )?(?:[a-z ]+: )?(.*?) ?\(since", t); x = TITLE.sub("", re.sub(r"^(?:(?:(?:Acting|Interim|Transitional|Caretaker|Supreme|Prime|State|Federal|First|Co-|Sr\.|Gen\.|Maj\.|Brig\.|Lt\.|Col\.|Dr\.|Sir)|President|Leader|Minister|Chancellor|King|Queen|Emir|Sultan|Amir|Chairman|Chairperson|Premier|Taoiseach) )+", "", m[1] if m else "")).strip()
    return " ".join(w.capitalize() if w.isupper() and len(w) > 2 else w for w in x.split())
SPELL = {"Anura Kurankan Dissanayake": "Anura Kumara Dissanayake", "William Alexander of the Netherlands": "Willem-Alexander", "Abdulhamid M A Al Dabiba": "Abdul Hamid Dbeibah", "Rama X of Thailand": "Vajiralongkorn"}
def iso(t):
    """"3 July 2025" as 2025-07-03; what is not a full date stays as written."""
    try: return datetime.datetime.strptime(t.strip(), "%d %B %Y").date().isoformat()
    except ValueError: return t.strip()
def leader(i, k):
    f = leader_checked(i, k)
    if not f.get("v"): return f
    v = re.sub(r"^(Brigadier|General|Colonel|Dr\.?)( \(Ret['’]d\))? |,? (\d+\w\w Lord|Prince of|Grand Duke of|Crown Prince of).*$", "", SPELL.get(f["v"], f["v"]))
    v = re.sub(r" of (Morocco|Norway|Sweden|Belgium|Spain|Denmark|Jordan|Tonga|Lesotho|Bahrain|Johor)$", "", v)
    if k == "head_of_government" and v == leader_checked(i, "head_of_state").get("v"): v = "No separate office"
    return {**f, "v": v}
def leader_checked(i, k):
    """A third source, the CIA World Factbook, settles what two could not: a name it also gives, for a term begun before the start, counts as verified."""
    f = leader_of_two(i, k); t = FB[i].get("state" if k == "head_of_state" else "government", "")
    gov = factbook_name(t); big = {x for x in plain(f["v"]).split() if len(x) > 2}
    if gov and not f["source"].startswith("lead_") and not big & set(plain(t).split()) and re.search(r"since[^)]*?(20[01]\d|202[0-5]|19\d\d)", t):
        # One office held by one person, where the UN list names no second one; or a second person the UN list does not know.
        other = leader_of_two(i, "head_of_state")
        if k == "head_of_government" and re.match("Prime Minister|President", t) and (f["v"] == "No separate office" or f["v"] == other["v"]) and not set(plain(gov).split()) & {x for x in plain(other["v"]).split() if len(x) > 2} and difflib.SequenceMatcher(None, plain(gov), plain(other["v"])).ratio() < .7:
            return {"v": gov, "source": "cia", "date": "since " + iso(re.search(r"since ([^);]*)", t)[1]), "status": "estimated"}
        if f["v"] != "No separate office": DISAGREE.append((i, k[8:], f["v"], f["status"], f["source"], t[:110]))
    began = re.search(r"since[^)]*?(\d{4})", t)
    if f["status"] == "estimated" and began and int(began[1]) <= 2025 and sum(len(x) > 2 and x in plain(t).split() for x in set(plain(f["v"]).split())) >= 2 and not f["source"].startswith("lead_"):
        f = {**f, "status": "verified", "also": "cia"}
    return f
def leader_of_two(i, k):
    """Who held the office on 1 January 2026. "Verified" needs two sources: Wikidata and the UN protocol list naming the same person.
    The UN list runs late for some countries and its two columns sometimes run together, so alone it is never more than an estimate."""
    for c in CUR["leaders"]:   # offices neither list settles, read one by one
        if (c["c"], c["office"]) == (i, k): return {"v": c["v"], "source": "lead_" + i, "date": "since " + c["since"], "status": "estimated"}
    u, w = UNL.get(i, {}).get(k), wikidata_leader(i, k)
    if k == "head_of_government" and u and (u["none"] or any("same as head of state" in n.lower() for n in u["names"])):
        return {"v": "No separate office", "source": "unp", "date": raw("un_protocol")["retrieved"][:10], "status": "verified"}
    listed = u["names"] if u and u["since"] and u["since"] <= START else []
    words = lambda names: {x for x in plain(" ".join(names)).split() if len(x) > 2}
    other = wikidata_leader(i, "head_of_government" if k == "head_of_state" else "head_of_state")
    if other and not UNL.get(i, {}).get("head_of_government", {}).get("none") and words(listed) & words(other[0]) and not (w and words(w[0]) & words(other[0])): listed = []   # a name from the neighbouring column
    if w and w[1]:
        same = bool(words(w[0]) & words(listed))
        if not same and whole(listed) and not w[2]:
            # Wikidata labels are open to vandals and some entries run late. The UN list wins when it gives another name for the
            # same inauguration, or a clearly later one. A Wikidata term that ended after the start date was filled in with care and stays.
            gap = (datetime.date.fromisoformat(u["since"]) - datetime.date.fromisoformat(w[1])).days
            alike = difflib.SequenceMatcher(None, plain(" ".join(w[0])), plain(" ".join(listed))).ratio() > .7   # the same person, spelled another way
            if alike and abs(gap) < 400: same = True
            elif gap > -60 or i == "LBY": CHANGED.append(f"{i} {k}: {w[0]} {w[1]} -> {listed} {u['since']}"); w = None
        if w: return {"v": " and ".join(w[0]), "source": "wikidata", "date": "since " + w[1], "status": "verified" if same else "estimated", **({"also": "unp"} if same else {})}
    if whole(listed): return {"v": " and ".join(listed), "source": "unp", "date": "since " + u["since"], "status": "estimated"}
    return {"v": None, "status": "missing"}
missing = {"v": None, "status": "missing"}
# Capitals: the name from the World Bank's list and the World Factbook, the place from Natural Earth's cities. The World Bank's own coordinates are
# not used: for some countries they are the middle of the country.
WBC = raw("wb_countries")["data"]; CITY = {}
for x in csv.DictReader(subprocess.run([MS, str(MAP / "ne_10m_populated_places/ne_10m_populated_places.shp"), "-filter-fields", "NAME,NAME_EN,NAMEALT,ADM0_A3,ADM0CAP,LATITUDE,LONGITUDE", "-o", "-", "format=csv"], capture_output=True, text=True, check=True).stdout.splitlines()):
    CITY.setdefault(fix.get(x["ADM0_A3"], x["ADM0_A3"]), []).append(x)
SEAT = {"ALB": ("Tirana", "Tirana"), "PLW": ("Ngerulmud", "Melekeok"), "KAZ": ("Astana", "Nur-Sultan"), "MMR": ("Naypyidaw", "Naypyidaw"), "BDI": ("Gitega", "Gitega"), "PSE": ("Ramallah", "Ramallah"), "UKR": ("Kyiv", "Kyiv"), "USA": ("Washington, D.C.", "Washington,  D.C."), "YEM": ("Sanaa", "Sanaa"), "AND": ("Andorra la Vella", "Andorra"), "MDA": ("Chișinău", "Chișinău"), "KIR": ("Tarawa", "Tarawa"), "ZAF": ("Pretoria", "Pretoria"), "MCO": ("Monaco", "Monaco"), "STP": ("São Tomé", "São Tomé")}   # name to show, name in the city list
def capital(i):
    """(fact, place). Verified: the World Factbook names the same city."""
    want = SEAT.get(i, (WBC.get(i, {}).get("capital", ""),) * 2); mine = CITY.get(i, [])
    hit = [x for x in mine if plain(want[1]) in (plain(x["NAME"]), plain(x["NAME_EN"]))] or ([x for x in mine if x["ADM0CAP"] == "1"] if not want[1] else [])
    if not hit and i not in ("NRU", "MHL"): hit = [x for x in mine if x["ADM0CAP"] == "1"]
    if i == "NRU": return {"v": "Yaren District", "source": "cia", "date": "no official capital, seat of government", "status": "estimated"}, [float(x) for x in WBC[i]["at"]]
    if not hit: print("no place for the capital of", i, want); return missing, None
    x = max(hit, key=lambda x: x["ADM0CAP"]); shown = want[0] if i in SEAT else (x["NAME_EN"] if plain(x["NAME_EN"]) == plain(want[1]) else want[1] or x["NAME_EN"])
    same = plain(shown).split()[0] in plain(FB[i].get("capital", {}).get("name", "")).split() or i == "MMR"
    return {"v": shown, "source": "wbc" if i not in SEAT or plain(WBC.get(i, {}).get("capital", "")) == plain(shown) else "cia", "date": "listed " + raw("wb_countries")["retrieved"][:10], "status": "verified" if same else "estimated"}, [round(float(x["LONGITUDE"]), 4), round(float(x["LATITUDE"]), 4)]
# --- Organisations, wars, elections ------------------------------------------
# name in Wikidata -> (name in the game, bond, mutual defence). Bond and defence are game design, membership is data.
BLOCS = {"NATO": ("NATO", 30, True), "European Union": ("European Union", 30, False), "Collective Security Treaty Organization": ("CSTO", 28, True), "African Union": ("African Union", 8, False),
  "Association of Southeast Asian Nations": ("ASEAN", 18, False), "ASEAN": ("ASEAN", 18, False), "Arab League": ("Arab League", 14, False), "Gulf Cooperation Council": ("GCC", 22, True),
  "Cooperation Council for the Arab States of the Gulf": ("GCC", 22, True), "Shanghai Cooperation Organisation": ("SCO", 12, False), "BRICS": ("BRICS", 12, False), "Caribbean Community": ("CARICOM", 20, False),
  "Mercosur": ("Mercosur", 16, False), "Economic Community of West African States": ("ECOWAS", 14, False), "OPEC": ("OPEC", 8, False), "Commonwealth of Nations": ("Commonwealth", 6, False),
  "Group of Seven": ("G7", 16, False), "G7": ("G7", 16, False), "Eurasian Economic Union": ("EAEU", 16, False), "Organisation of Islamic Cooperation": ("OIC", 6, False), "Pacific Islands Forum": ("Pacific Islands Forum", 14, False),
  "Alliance of Sahel States": ("Alliance of Sahel States", 30, True), "Organization of American States": ("OAS", 6, False)}
BLOCS.update({"Cooperation Council for the Arab States of the Persian Gulf": BLOCS["Gulf Cooperation Council"], "Organization of the Petroleum Exporting Countries": BLOCS["OPEC"], "Association of Southeast Asian Nations": BLOCS["ASEAN"]})
del BLOCS["Pacific Islands Forum"]   # Wikidata records a single member
member = {i: set() for i in ids}; un_members = set(); left = set()
for x in raw("wikidata_members")["data"]:
    i = ISO2.get(x["iso"], x["iso"])
    if i not in member or x["name"] not in BLOCS or re.search("observer|partner|suspend|candidate|associate|applicant|hanging", x.get("roleLabel", ""), re.I) or x.get("s", "") > START: continue
    if x.get("e") and x["e"] <= START: left.add((i, BLOCS[x["name"]][0]))
    else: member[i].add(BLOCS[x["name"]][0])
for i in ids:
    for r in current(COUNTRY.get(i, {}).get("member_of", [])):
        org = LABEL.get(r["v"], ""); role = LABEL.get(r["role"], "")
        if re.search("observer|partner|suspend|candidate|associate", role, re.I): continue
        if org == "United Nations": un_members.add(i)
        elif org in BLOCS and (i, BLOCS[org][0]) not in left: member[i].add(BLOCS[org][0])

for m in CUR["members"]: member[m["c"]] |= set(m["blocs"])
# Which office the player holds where there is both an executive president and a prime minister (game design).
PRESIDENT = {"FRA", "KGZ", "KOR", "UKR", "LKA", "SEN", "MOZ", "TZA", "NAM", "PER", "GUY", "RUS", "EGY", "DZA", "TUN", "CMR", "UGA", "KAZ", "UZB", "AZE", "BLR", "TGO", "CIV", "MRT", "RWA", "ZWE", "ZMB", "TJK", "TWN"}
NO_VOTE = re.compile(r"transitional|absolute monarchy|communist|military regime|single-party|federation of monarchies")
def appointed(i):
    """True where no national vote decides who governs: absolute monarchies, one-party states, and kingdoms whose ruler picks the government."""
    return bool(NO_VOTE.search(FB[i].get("system", "")) or re.search(r"(prime minister|minister of state) appointed by the (monarch|amir|king)\b", FB[i].get("how", "")))
PRESIDENT |= {i for i in ids if re.search(r"(?<!semi-)presidential republic", FB[i].get("system", ""))}   # a president who governs, even where there is also a prime minister
I2 = {NE[i]["ISO_A2_EH"]: i for i in ids}; PARL = {}
for code, c in raw("ipu")["data"].items():
    i = I2.get(code[:2])
    got = [d for d in c["elections"] if d < START]
    # Some countries list old chambers beside the present one: the latest vote counts.
    if i and c["kind"] == "lower_chamber" and got and (i not in PARL or got[-1] > PARL[i]["dates"][-1]): PARL[i] = {"term": c["term"], "dates": got, "rule": c.get("rule")}
def election(i, hos, hog):
    """The next vote with where the date comes from. "Verified" means the month itself was published; a date counted from the last vote is an estimate."""
    for c in CUR["votes"]:
        if c["c"] == i: return {**{k: c[k] for k in ("year", "month", "term")}, "office": "president" if i in PRESIDENT else "parliament", "source": "vote_" + i, "date": c["note"], "status": "verified"}
    if appointed(i): return {}
    v = regular_vote(i, hos, hog)
    return {**v, **{k: x for k, x in {"source": "wd", "date": "counted from the inauguration", "status": "estimated"}.items() if k not in v}} if v else v
def regular_vote(i, hos, hog):
    """Next regular polling month, counted from the last one. Early elections are for the simulation to decide."""
    def roll(y, m, term, shift=0):
        at = y * 12 + m - 1 + shift
        while at < 2026 * 12: at += term * 12
        return {"year": at // 12, "month": at % 12 + 1, "term": term}
    if hog.get("v") == "No separate office" or i in PRESIDENT:
        t = FB[i]; n = re.search(r"(\w+|\d)-year (?:single )?term", t.get("how", "")); m = lambda s: [(int(y), MONTH.index(x) + 1) for x, y in re.findall("(" + "|".join(MONTH) + r")(?: \d{1,2},?)? (\d{4})", s)]
        # In a two-round vote the first date is the first round, which opens the election.
        past, ahead = [d for d in m(t.get("last", "")) if d < (2026, 1)], [d for d in m(t.get("next", "")) + m(t.get("last", "")) if d >= (2026, 1)]
        term = {"four": 4, "five": 5, "six": 6, "seven": 7}.get(n[1], int(n[1]) if n[1].isdigit() else 0) if n else 0
        if past and ahead and past[0][0] == 2025: term = ahead[0][0] - 2025   # the newest vote says how long the term now is
        if not term and past and ahead: term = ahead[0][0] - past[0][0]
        year = re.search(r"20\d\d", t.get("next", ""))
        if 3 <= term <= 7 and ahead: return {"year": ahead[0][0], "month": ahead[0][1], "term": term, "office": "president", "source": "cia", "date": raw("factbook")["data"]["edition"], "status": "verified"}
        if 3 <= term <= 7 and past and year and int(year[0]) >= 2026: return {"year": int(year[0]), "month": past[0][1], "term": term, "office": "president", "source": "cia", "date": "year published, month as in the last vote", "status": "estimated"}
        if 3 <= term <= 7 and past and past[0][0] + term + 2 < 2026: return {}   # a vote long overdue, with no date: none is being held
        if 3 <= term <= 7 and past: return {**roll(*past[0], term), "office": "president", "source": "cia", "date": "counted from the vote of %d-%02d" % past[0], "status": "estimated"}
    terms = [int(float(t)) for o in COUNTRY.get(i, {}).get("hos_office", []) for t in WD["terms"].get(o["v"], []) if re.fullmatch(r"\+?\d+(\.0)?", t)]
    terms = [t for t in terms if 3 <= t <= 7]
    began = re.search(r"\d{4}-\d\d", hos.get("date", ""))
    if "presidential" in FB[i].get("system", "") and (hog.get("v") == "No separate office" or i in PRESIDENT) and terms and began:
        y, m = map(int, began.group().split("-")); return {**roll(y, m, terms[0], -2), "office": "president"}   # polls open about two months before inauguration
    p = PARL.get(i)
    if p and p["term"] and int(p["dates"][-1][:4]) + p["term"] + 2 >= 2026:   # no set term, or a vote long overdue: none is being held
        y, m = int(p["dates"][-1][:4]), int(p["dates"][-1][5:7]); return {**roll(y, m, min(7, max(2, int(p["term"] or 5)))), "office": "president" if i in PRESIDENT or (hog.get("v") == "No separate office" and "presidential" in FB[i].get("system", "")) else "parliament", "source": "ipu", "date": "counted from the vote of " + p["dates"][-1][:7], "status": "estimated"}
    return {}
# Parliaments: seats by party from the World Factbook, and who governs.
GROUP = re.compile(r"^(others?|independents?|non-?partisan|vacant|none|appointed|reserved|.*\bother parties|groups of citizens|unaffiliated.*)$", re.I)
def parties(text):
    out = []
    for t in re.split(r"[;,](?![^(]*\))", text or ""):
        m = re.match(r"\s*(.+?)\s*(?:\((\d+)\)|\s(\d+))\s*$", t)
        if not m or not int(m[2] or m[3]): continue
        name, short = m[1].strip(" ,"), ""
        for b in re.findall(r"\(([^()]*)\)", name):
            if re.fullmatch(r"[A-ZÀ-Þ0-9][\w\-/&+.]{1,11}", b) and sum(c.isupper() for c in b) >= 2 and not short: short = b
        name = re.sub(r"\s*\([^()]*\)?", "", name).replace("/UG", "").strip(" /,")
        out.append({"name": "Independents" if re.match("independent", name, re.I) else "Others" if GROUP.match(name) else name, "short": short, "seats": int(m[2] or m[3])})
    return out
def months(d): return int(d[:4]) * 12 + int(d[5:7])
def parliament(i, hos, hog):
    """{house, seats, parties, governing, ...}. Who governs: read on the page of a source, else the parties the Inter-Parliamentary Union names for the
    sitting chamber, else the president's party, else the largest one. Only the first two are published as such, so the rest counts as an estimate."""
    houses = [h for h in FB[i].get("houses", []) if "upper" not in h["kind"] and parties(h.get("parties elected and seats per party"))]
    if not houses: return {}
    h = houses[-1]; P = parties(h["parties elected and seats per party"]); real = [p for p in P if p["name"] not in ("Independents", "Others")]
    seats = int((re.match(r"[\d,]+", h.get("number of seats", "")) or ["0"])[0].replace(",", "")); total = sum(p["seats"] for p in P)
    if not real or total < 5: return {}
    last_ = PARL.get(i, {}).get("dates", [""])[-1]; rule = PARL.get(i, {}).get("rule")
    def called(p, t): return bool(p["short"] and re.search(r"(?<!\w)" + re.escape(p["short"]) + r"(?!\w)", t)) or plain(p["name"]) in plain(t)
    who, src = [], ""
    for c in CUR["governments"]:
        if c["c"] == i: who, src = [p for p in real if p["short"] in c["parties"] or p["name"] in c["parties"]], "gov_" + i
    if not who and rule and last_ and abs(months(rule[0]) - months(last_)) <= 2: who, src = [p for p in real if called(p, rule[1])], "ipu"
    if i in PRESIDENT or hog.get("v") == "No separate office":   # the president's own party, from the latest result
        names = {x for x in plain(hos.get("v") or "").split() if len(x) > 2}
        for a, b in re.findall(r"([^,;:()%]+?) \(([^()]+)\),? [\d.]+%", FB[i].get("result", "")):
            if names & set(plain(a).split()):
                own = [p for p in real if called(p, b) or p["short"] and p["short"] in re.split(r"[-/ ]", b)]
                if own and not any(o in who for o in own): who, src = own + who, src or "cia"
                break
    if not who: who, src = [max(real, key=lambda p: p["seats"])], "largest"
    return {"house": re.sub(r"\s*\([^()]*(\([^()]*\))?[^()]*\)", "", h.get("chamber name") or h.get("legislature name") or next((x["legislature name"] for x in FB[i]["houses"] if x.get("legislature name")), "Parliament")).strip(), "seats": max(seats, total) if seats < total * 1.25 else total,
            "parties": [[p["name"], p["short"], p["seats"], int(p in who)] for p in P], "governing": src, "source": "cia", "date": raw("factbook")["data"]["edition"], "status": "verified" if src in ("ipu", "gov_" + i) else "estimated"}
def renewal(i, e):
    """When the legislature is renewed, where that is not the day the government itself is chosen."""
    if e.get("office") != "president": return {}
    for h in [h for h in FB[i].get("houses", []) if "upper" not in h["kind"] and h.get("expected date of next election")][-1:]:
        m = re.search("(" + "|".join(MONTH) + r")? ?\b(20\d\d)", h["expected date of next election"]); t = re.match(r"(\d) years", h.get("term in office", ""))
        if not m or not m[1] or not t: return {}
        at, term = int(m[2]) * 12 + MONTH.index(m[1]), int(t[1])
        if at < 2025 * 12 + 11: return {}   # long overdue: none is being held
        while at < 2026 * 12: at += term * 12
        if abs(at - e["year"] * 12 - e["month"] + 1) <= 2 and term == e["term"]: return {}
        return {"year": at // 12, "month": at % 12 + 1, "term": term}
    return {}
# Trade: the five largest buyers and sellers, and what a country sells.
PLACE = {"USA": "USA", "US": "USA", "United States": "USA", "UK": "GBR", "UAE": "ARE", "Turkey": "TUR", "S. Korea": "KOR", "South Korea": "KOR", "NZ": "NZL", "DRC": "COD", "Cote d'Ivoire": "CIV", "Republic of the Congo": "COG", "Czechia": "CZE", "Burma": "MMR", "The Gambia": "GMB", "The Bahamas": "BHS", "Micronesia": "FSM", "Cabo Verde": "CPV", "Swaziland": "SWZ", "N. Korea": "PRK", "Timor-Leste": "TLS"}
def trade(i, field):
    out = []
    for a, b in re.findall(r"([^,;()]+?) ([\d.]+)%", FB[i].get(field, "")):
        a = re.sub(r"^and ", "", a.strip()); j = PLACE.get(a) or ALIAS.get(re.sub(" +", " ", plain(a.replace("&", "and").replace("St.", "Saint"))).strip())
        if j in ids and j != i and float(b) > 0: out.append([j, float(b)])
        elif a not in LOST: LOST.append(a)
    return out
LOST = []
def goods(i):
    t = FB[i].get("goods", ""); y = re.search(r"\((20\d\d)", t); t = re.sub(r"\(20\d\d.*", "", t); return [x.strip() for x in t.split(",") if x.strip()][:5], y[1] if y else ""
def past(*options):
    """Yearly figures of the last ten years, for the charts: the first source that has at least five of them."""
    for s in options:
        got = {y: round(v, 2) for y, v in s.items() if 2016 <= y <= LAST}
        if len(got) >= 5: return [got.get(y) for y in range(2016, LAST + 1)]
    return []
UNV = raw("un_votes")["data"]["points"]
nuclear = set(CUR["nuclear"]["v"])

# --- Countries ---------------------------------------------------------------
def r(x, n=2): return None if x is None else round(x, n)
FAR = {"FRA": ["BRA", "SUR"], "BRA": ["FRA"], "SUR": ["FRA"]}   # borders of French Guiana: real, but not what "your neighbour" means to a reader
SHORT = {"CHN": "China", "COG": "Congo", "COD": "DR Congo", "CZE": "Czechia", "USA": "United States", "FSM": "Micronesia", "TUR": "Türkiye", "CPV": "Cabo Verde", "CIV": "Côte d’Ivoire", "TLS": "Timor-Leste", "BHS": "Bahamas", "GMB": "Gambia"}   # short names as the UN uses them, everyday ones where the UN form is long
def defence(i, sipri):
    """SIPRI first. Where it has nothing, the World Factbook: its latest estimate, or the middle of a range it gives."""
    f = choose("milex", [("sipri", sipri)])
    if f["v"] is not None: return f
    for k, t in sorted(FB[i].get("arms", {}).items(), reverse=True):
        y, v, span = re.search(r"(20\d\d)", k + t), re.search(r"([\d.]+)% of GDP", t), re.search(r"between 2010 and (20\d\d).*?(\d+)-(\d+)% of", t)
        if span: return {"v": (int(span[2]) + int(span[3])) / 2, "source": "cia", "date": "middle of %s to %s percent, 2010 to %s" % (span[2], span[3], span[1]), "status": "estimated"}
        if y and v and int(y[1]) <= 2025: return {"v": float(v[1]), "source": "cia", "date": y[1], "status": "estimated"}
    force = FB[i].get("forces", "")
    if re.search(r"no (regular )?military forces|not permitted a conventional military", force) or force and not re.search(r"army|defen[cs]e force|armed forces|military corps", force, re.I):
        return {"v": 0.0, "source": "cia", "date": "no regular armed forces, 2025", "status": "estimated"}
    return f
ISSUER = {"DKK": "DNK", "NOK": "NOR", "CHF": "CHE", "NZD": "NZL", "AUD": "AUS"}
CODE = {i: (re.findall(r"\(([A-Z]{3})\)", FB[i].get("money", "")) or [""])[0] for i in ids}
def own_money(i):
    """Whether the country runs its own currency, so that its central bank sets its interest rate."""
    if i == "BGR": return False   # the euro replaced the lev on the start date: https://www.ecb.europa.eu/press/pr/date/2025/html/ecb.pr250708~b9676a9fa8.en.html
    return i == "USA" or bool(FB[i].get("money")) and (not CODE[i] or ISSUER.get(CODE[i], i) == i and (CODE[i] in ISSUER or list(CODE.values()).count(CODE[i]) == 1))
UP = json.loads((MAP / "upstream.json").read_text())   # from tools/map/rivers.js
rows = {}
ID = {}   # id() of a row -> country
for i in ids:
    m = IMFID.get(i, i); I = {k: IMF[k].get(m, {}) for k in IMF}; W = {k: WB[k].get(i, {}) for k in WB}
    real = un(i, "constant", GDP)
    un_growth = {y: (v / real[y - 1] - 1) * 100 for y, v in real.items() if real.get(y - 1)}
    f = {"gdp": choose("gdp", [("wb", scaled(W["gdp"], 1e-9)), ("imf", I["gdp"]), ("un", scaled(un(i, "current", GDP), 1e-9))]),
         "population": choose("population", [("wb", scaled(W["population"], 1e-6)), ("imf", I["population"])]),
         "growth": choose("growth", [("wb", W["growth"]), ("imf", I["growth"]), ("un", un_growth)]),
         "inflation": from_factbook(curated(i, "inflation", choose("inflation", [("wb", W["inflation"]), ("imf", I["inflation"])])), factbook_share(i, "prices", 2020)),
         "unemployment": from_factbook(curated(i, "unemployment", choose("unemployment", [("imf", I["unemployment"]), ("ilo", W["unemployment_ilo"])], ("ilo",))), factbook_share(i, "jobless", 2012)),
         "debt": from_factbook(curated(i, "debt", choose("debt", [("imf", I["debt"]), ("wb", W["debt"])])), factbook_share(i, "debt")),
         "balance": curated(i, "balance", choose("balance", [("imf", I["balance"]), ("wb", W["balance"])])),
         "milex": defence(i, W["milex"]),
         "head_of_state": leader(i, "head_of_state"), "head_of_government": leader(i, "head_of_government"), "capital": capital(i)[0]}
    f["levels"] = {k: level(i, k) for k in LEVELS}
    for k, got in (("revenue", factbook_budget(i, "revenues")), ("spending", factbook_budget(i, "expenditures")), ("health", factbook_share(i, "health")), ("schools", factbook_share(i, "schools"))): f["levels"][k] = from_factbook(f["levels"][k], got)
    if f["population"]["v"] is not None: f["population"]["status"] = "estimated"   # the World Bank itself calls these midyear estimates
    for k in WGI:
        v, y = last(WGI[k].get(i, {}))
        f[k] = {"v": r(min(99, max(1, (v + 2.5) * 20)), 1), "source": "wgi", "date": str(y), "status": "estimated"} if v is not None else missing
    growths = [v for y, v in (W["growth"] or I["growth"]).items() if y >= 2016]
    x, mm, gdp_un = un(i, "current", "Exports of goods and services"), un(i, "current", "Imports of goods and services"), un(i, "current", GDP)
    open_, oy = last(W["openness"]); osrc = "wb"
    if open_ is None: open_, oy = last({y: (x[y] + mm[y]) / gdp_un[y] * 100 for y in x if y in mm and gdp_un.get(y)}); osrc = "un"
    rents = (last(W["oil_rents"], 2016)[0] or 0) + (last(W["gas_rents"], 2016)[0] or 0); imp = last(W["energy_imports"], 2015)[0]
    if imp is None: energy = rents * .7 if rents > 1 else -2.0
    elif imp < 0: energy = rents * -imp / (100 - imp)
    else: energy = -4.0 * imp / 100
    pg = last(W["pop_growth"])[0]
    if pg is None: p = I["population"]; pg = (p[2025] / p[2024] - 1) * 100 if 2024 in p and 2025 in p else None
    n = NE[i]
    at = capital(i)[1]
    rows[i] = {"name": SHORT.get(i, n["NAME_EN"]), "official": n["FORMAL_EN"] or n["NAME_LONG"], "capital": f["capital"]["v"] or n["NAME_EN"], "region": n["SUBREGION"], "blocs": sorted(member[i]), "neighbors": sorted(neighbors[i]), **({"far_neighbors": FAR[i]} if i in FAR else {}), "coastal": i not in landlocked, **({"capital_at": at} if at else {}),
               "openness": r(open_, 1), "energy_exports": r(energy, 1), "pop_growth": r(pg), **({"un_votes": r(UNV[i])} if i in UNV else {}), "nuclear": i in nuclear, "own_money": own_money(i), "upstream": [j for j in UP.get(i, []) if j in ids], "system": FB[i].get("system", "").split(";")[0].strip().replace("formerly, ", "formerly ") or {"PSE": "semi-presidential, under the Palestinian Authority"}.get(i, ""), "election": election(i, f["head_of_state"], f["head_of_government"]), "parliament": parliament(i, f["head_of_state"], f["head_of_government"]),
               "renewal": renewal(i, election(i, f["head_of_state"], f["head_of_government"])), "buyers": trade(i, "buyers"), "sellers": trade(i, "sellers"), "goods": goods(i)[0], "goods_year": goods(i)[1],
               "past": {"growth": past(W["growth"], I["growth"], un_growth), "inflation": past(W["inflation"], I["inflation"]), "unemployment": past(I["unemployment"], W["unemployment_ilo"]), "debt": past(I["debt"], W["debt"]), "balance": past(I["balance"], W["balance"])}, "facts": f, "trend": r(statistics.median(growths)) if growths else None}
ID.update({id(c): i for i, c in rows.items()})
# What no office publishes comes from the most similar countries. Parts of the budget keep the proportions found there.
PARTS = {"income_tax": "revenue", "sales_tax": "revenue", "interest": "spending", "transfers": "spending", "wages": "spending"}
EU = [i for i in ids if "European Union" in rows[i]["blocs"]]; filled = {}
def middle(i, get, **how):
    near_ = similar(i, get, **how); return statistics.median(get(rows[j]) for j in near_), len(near_)
known = {i: json.loads(json.dumps(c["facts"])) for i, c in rows.items()}   # estimates are made from published figures only, never from other estimates of this kind
def of(j, k): return known[j]["levels"][k]["v"]
for i, c in rows.items():
    me = c["facts"]; L = me["levels"]
    for k in ("debt", "balance", "inflation", "unemployment", "milex"):
        if me[k]["v"] is None: me[k] = peers(*middle(i, lambda x, k=k: known[ID[id(x)]][k]["v"], small=k == "milex"))
    for k in ("revenue", "spending", *[k for k in LEVELS if k not in ("revenue", "spending")]):
        if L[k]["v"] is not None: continue
        if k == "tariff" and i in EU: L[k] = {**next(known[j]["levels"][k] for j in EU if of(j, k) is not None), "status": "estimated"}; continue   # one customs union, one tariff
        whole_ = PARTS.get(k)
        if whole_: share, n = middle(i, lambda x: of(ID[id(x)], k) / of(ID[id(x)], whole_) if of(ID[id(x)], k) is not None and of(ID[id(x)], whole_) else None); L[k] = peers(share * L[whole_]["v"], n)
        elif k == "spending": L[k] = peers(max(5, L["revenue"]["v"] - me["balance"]["v"]), 15); L[k]["date"] = "revenue and the budget balance"
        else: L[k] = peers(*middle(i, lambda x: of(ID[id(x)], k)))
def median(get): return statistics.median(v for v in map(get, rows.values()) if v is not None)
KEYS = {"gdp": "gdp", "pop": "population", "growth": "growth", "inflation": "inflation", "unemployment": "unemployment", "debt": "debt", "balance": "balance", "milex": "milex", "stability": "stability", "integrity": "integrity", "freedom": "freedom"}
med = {k: median(lambda c, k=k: c["facts"][k]["v"]) for k in KEYS.values()}; med_open, med_pg, med_trend = (median(lambda c, k=k: c[k]) for k in ("openness", "pop_growth", "trend"))
for c in rows.values():
    assumed = [k for k, v in KEYS.items() if c["facts"][v]["v"] is None or c["facts"][v].get("source") == "peers"]
    s = {k: c["facts"][v]["v"] if c["facts"][v]["v"] is not None else r(med[v]) for k, v in KEYS.items()}
    for k, m in (("openness", med_open), ("pop_growth", med_pg)):
        if c[k] is None: c[k] = r(m); assumed.append(k)
    t = c.pop("trend"); s["trend"] = r(min(7.0, max(-1.0, t if t is not None else med_trend)))
    # No comparable approval poll exists for 196 countries. Derived: order and growth help, prices and joblessness hurt.
    s["approval"] = r(min(64.0, max(30.0, 46 + .12 * (s["stability"] - 50) + 1.1 * max(-4, min(5, s["growth"] - 2)) - .35 * min(30, max(0, s["inflation"] - 3)) - .3 * max(0, s["unemployment"] - 7))), 1)
    c["start"] = s; c["assumed"] = assumed
    for k in ("stability", "integrity", "freedom"): c["facts"].pop(k)

def when(n): return raw(n)["retrieved"][:10]
sources = {
 "wb": {"title": "World Bank, World Development Indicators, updated " + raw("wb_gdp")["data"]["updated"], "short": "World Bank", "url": "https://data.worldbank.org", "retrieved": when("wb_gdp")},
 "sipri": {"title": "Stockholm International Peace Research Institute, through World Development Indicators", "short": "SIPRI via World Bank", "url": "https://data.worldbank.org/indicator/MS.MIL.XPND.GD.ZS", "retrieved": when("wb_milex")},
 "ilo": {"title": "International Labour Organization modelled estimates, through World Development Indicators", "short": "ILO via World Bank", "url": "https://data.worldbank.org/indicator/SL.UEM.TOTL.ZS", "retrieved": when("wb_unemployment_ilo")},
 "imf": {"title": "International Monetary Fund, World Economic Outlook, October 2026", "short": "IMF", "url": "https://www.imf.org/external/datamapper", "retrieved": when("imf_gdp")},
 "un": {"title": "United Nations Statistics Division, National Accounts Main Aggregates", "short": "United Nations", "url": "https://data.un.org/legacy/Data.aspx?d=SNAAMA", "retrieved": when("un_PRK")},
 "wgi": {"title": "World Bank, Worldwide Governance Indicators", "short": "World Bank WGI", "url": "https://www.worldbank.org/en/publication/worldwide-governance-indicators", "retrieved": when("wgi_stability")},
 "unp": {"title": "United Nations Protocol and Liaison Service, list of heads of state and government", "short": "UN Protocol", "url": raw("un_protocol")["url"], "retrieved": when("un_protocol")},
 "ipu": {"title": "Inter-Parliamentary Union, Parline (CC BY-NC-SA 4.0): dates of parliamentary elections and terms", "short": "IPU Parline", "url": "https://data.ipu.org", "retrieved": when("ipu")},
 "wbc": {"title": "World Bank, country list", "short": "World Bank", "url": "https://api.worldbank.org/v2/country", "retrieved": when("wb_countries")},
 "ne": {"title": "Natural Earth 5.1.1, populated places", "short": "Natural Earth", "url": "https://www.naturalearthdata.com", "retrieved": "2027-01-01"},
 "sipri_nuclear": {"title": CUR["nuclear"]["source"], "short": "SIPRI Yearbook", "url": CUR["nuclear"]["url"], "retrieved": "2027-01-01"},
 "war": {"title": CUR["wars"][0]["source"], "short": "UN News", "url": CUR["wars"][0]["url"], "retrieved": "2027-01-01"},
 "cia": {"title": "Central Intelligence Agency, The World Factbook (public domain), JSON edition of " + raw("factbook")["data"]["edition"], "short": "World Factbook", "url": raw("factbook")["url"], "retrieved": when("factbook")},
 "unv": {"title": "Bailey, Strezhnev and Voeten (2017), Estimating dynamic state preferences from United Nations voting data; estimates to 2019", "short": "UN votes", "url": "https://github.com/evoeten/United-Nations-General-Assembly-Votes-and-Ideal-Points", "retrieved": when("un_votes")},
 "pacts": {"title": CUR["pacts"]["source"], "short": "Avalon Project", "url": CUR["pacts"]["url"], "retrieved": "2027-01-01"},
 **{"sanctions_" + x["on"]: {"title": "Sanctions on " + NE[x["on"]]["NAME_EN"] + ": " + x["source"], "short": "Sanctions", "url": x["url"], "retrieved": "2027-01-01"} for x in CUR["sanctions"]},
 **{"tension_" + t["a"] + t["b"]: {"title": t["what"] + ". " + t["source"], "short": "Tension", "url": t["url"], "retrieved": "2027-01-01"} for t in CUR["tensions"]},
 **{"vote_" + c["c"]: {"title": NE[c["c"]]["NAME_EN"] + " votes: " + c["note"], "short": "Announced date", "url": c["url"], "retrieved": "2027-01-01"} for c in CUR["votes"]},
 **{"lead_" + c["c"]: {"title": c["source"], "short": re.sub(r"[,:].*", "", c["source"]), "url": c["url"], "retrieved": "2027-01-01"} for c in CUR["leaders"]},
 **{"gov_" + c["c"]: {"title": NE[c["c"]]["NAME_EN"] + ", governing parties: " + c["source"], "short": re.sub(r"[,:].*", "", c["source"]), "url": c["url"], "retrieved": "2027-01-01"} for c in CUR["governments"]},
 "peers": {"title": "No office publishes this figure. The game uses the middle of the most similar countries, by income per head and, for armies, size", "short": "Estimated by this game", "url": "", "retrieved": when("wb_gdp")},
 **{"fig_%s_%s" % (c["c"], c["k"]): {"title": c["source"], "short": re.sub(r"[,:(].*", "", c["source"]).strip(), "url": c["url"], "retrieved": "2027-01-01"} for c in CUR["figures"]},
 "wikidata": {"title": "Wikidata, statements valid on 1 January 2026", "short": "Wikidata", "url": "https://www.wikidata.org", "retrieved": when("wikidata")}}
print("Factbook disagrees:", *DISAGREE, sep="\n  ")
blocs = {name: {"bond": bond, "defence": d} for name, bond, d in BLOCS.values()}
wars = [{"a": w["a"], "b": w["b"], "months": (2026 - int(w["since"][:4])) * 12 + 1 - int(w["since"][5:7]) - 1} for w in CUR["wars"]]
(OUT / "world.json").write_text(json.dumps({"blocs": blocs, "wars": wars, "pacts": CUR["pacts"]["v"], "sanctions": [{"on": x["on"], "by": x["by"], "what": x["what"]} for x in CUR["sanctions"]], "tensions": [{"a": t["a"], "b": t["b"], "level": t["level"], "what": t["what"]} for t in CUR["tensions"]]}, ensure_ascii=False, separators=(",", ":")))
(OUT / "countries.json").write_text(json.dumps({"start": START, "retrieved": when("wb_gdp"), "sources": sources, "countries": rows}, ensure_ascii=False, separators=(",", ":")))
import collections
for k in ("gdp", "population", "growth", "inflation", "unemployment", "debt", "balance", "milex", "head_of_state", "head_of_government", "capital"):
    print(k, dict(collections.Counter(c["facts"][k]["status"] for c in rows.values())), "missing:", [i for i in ids if rows[i]["facts"][k]["status"] == "missing"][:12])
print("levels known:", {k: sum(c["facts"]["levels"][k]["v"] is not None for c in rows.values()) for k in LEVELS})
print("coast:", sum(c["coastal"] for c in rows.values()), "elections:", sum(bool(c["election"]) for c in rows.values()), "members:", {b: sum(b in c["blocs"] for c in rows.values()) for b in blocs}, "UN:", len(un_members))
print("assumed:", {i: c["assumed"] for i, c in rows.items() if c["assumed"]})
print("leaders taken from the UN list instead:", *CHANGED, sep="\n  ")
