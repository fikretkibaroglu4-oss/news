#!/usr/bin/env python3
"""build.py [year]: where every country stands on 1 January of a year (2026 for the game, 2000 for the replay), from raw.json.gz.
Writes game/core/data/start.json or research/core2/start2000.json: for each country the numbers the core starts from, and `src`: for each published
figure its value, the year it is from and whether it is published or a stand-in (middle of the 15 countries most alike in income and age). A stand-in is
only used inside; whoever asks for the figure is told that it is unknown.
Everything is in millions of dollars of the start date, people, and years. Shares written as D are judgement; docs/core/assumptions.md lists them."""
import json, math, sys
from statistics import NormalDist, median
from panel import RAW, ROOT, ALPHA, WEAR, CONDS, to_z, at, near, capital, finished
N = NormalDist(); YEAR = int(sys.argv[1]) if len(sys.argv) > 1 else 2026; LAST = YEAR - 1
GAME = json.loads((ROOT / "game/data/countries.json").read_text())["countries"]
AGES = 21; STRATA = 5; LIFE = [0, 1] + list(range(5, 101, 5))
src = {}; notes = {}


# ---- figures: published, or a stand-in that says so --------------------------------------------------------------
def most_alike(c):
    i, o = income[c], old_share[c]; return sorted((d for d in income if d != c), key=lambda d: abs(income[d] - i) + 4 * abs(old_share[d] - o))
FAULTY = {("ZWE", "schools_gov"), ("VEN", "research")}      # the second: billions of percent of GDP at the source      # 60 percent of GDP is published for 2020, every other year 2 to 9: a unit error at the source
def get(c, key, name, scale=1.0, reach=25):
    """Published value up to the start, else the middle of the 15 most alike that have one."""
    v, y = near(name, c, LAST, reach) if (c, name) not in FAULTY else (None, None)
    if v is None and YEAR < 2026 and RAW[name].get(c): y = min(map(int, RAW[name][c])); v = RAW[name][c][str(y)]      # for the replay only: the first year anybody counted it, even if that is later
    if v is not None: src[c][key] = [round(v * scale, 5), y, 1]; return v * scale
    got = [x for d in most_alike(c) if (x := near(name, d, LAST, reach)[0]) is not None][:15] or [RAW[name][d][min(RAW[name][d], key=int)] for d in most_alike(c) if RAW[name].get(d)][:15]
    v = median(got) * scale; src[c][key] = [None, LAST, 0]; return v


def people(c):
    p = RAW["people"][c]; a, b = p[str(LAST)], p[str(YEAR)]
    return [sum(a[i]) * 500 + sum(b[i]) * 500 for i in range(AGES)], [(a[i][0] + b[i][0]) / max(1e-9, sum(a[i]) + sum(b[i])) for i in range(AGES)]
def deaths_of(c, year):
    t = RAW["deaths_by_age"][c]; y = min(t, key=lambda q: abs(int(q) - year)); return t[y]
def moves(c):
    """People who came or left, by age: what the numbers of two cohort counts five years apart leave once deaths are taken off. Mean of ten years."""
    p = RAW["people"][c]; out = [0.0] * AGES; spans = [(2015, 2020), (2020, 2025)] if YEAR > 2010 else [(1990, 1995), (1995, 2000)]
    for a, b in spans:
        m = deaths_of(c, (a + b) // 2)
        for i in range(AGES - 2):
            x, y = sum(p[str(a)][i]), sum(p[str(b)][i + 1])
            if x > 0.2 and y > 0.2: out[i] += (math.log(y / x) + 2.5 * (m[max(1, i + 1)] + m[i + 2])) / 5 / len(spans)
    for i in range(16, AGES): out[i] = 0.0      # few people, and deaths of the old are themselves estimates
    return [max(-0.15, min(0.15, v)) for v in out]


income, old_share = {}, {}
def basics():
    for c in GAME:
        g = near("gdp", c, LAST)[0]; g = g / 1e6 if g else (near("imf_NGDPD", c, LAST)[0] or 0) * 1000
        if YEAR == 2026: g = GAME[c]["start"]["gdp"] * 1000
        h, _ = people(c)
        if not g: continue
        r = near("gdp_ppp", c, LAST)[0]; r = r / 1e6 / (near("gdp", c, near("gdp_ppp", c, LAST)[1])[0] / 1e6) if r and near("gdp", c, LAST)[0] else None
        base[c] = [g, h, r]
    for c, (g, h, r) in base.items():
        like = [v[2] for d, v in base.items() if v[2] and abs(math.log(v[0] / sum(v[1]) / (g / sum(h)))) < 0.4]
        if r is None: base[c][2] = median(like or [v[2] for v in base.values() if v[2]])
        income[c] = math.log(g * 1e6 * base[c][2] / sum(h)); old_share[c] = sum(h[13:]) / sum(h)
base = {}


# ---- who lives where, by age, fifth of income and place -------------------------------------------------------------
def cells(c, heads, kids_bend):
    """Heads of 21 ages x 5 fifths x (country, town): fifths are fifths, ages and towns as published; poorer homes have more children."""
    urban = get(c, "urban", "urban", 0.01); w = [[math.exp((-kids_bend if a < 3 else 0.15 if a > 12 else 0.0) * (s / 4 - 0.5)) for s in range(STRATA)] for a in range(AGES)]
    total = sum(heads)
    for _ in range(60):
        for a in range(AGES): k = heads[a] / max(1e-12, sum(w[a])); w[a] = [v * k for v in w[a]]
        for s in range(STRATA):
            k = total / STRATA / sum(w[a][s] for a in range(AGES))
            for a in range(AGES): w[a][s] *= k
    for a in range(AGES): k = heads[a] / max(1e-12, sum(w[a])); w[a] = [v * k for v in w[a]]
    lo, hi = -12.0, 12.0; u = lambda m: [1 / (1 + math.exp(-(m + 0.55 * (s - 2)))) for s in range(STRATA)]   # 0.55 a fifth: D, rural homes are poorer everywhere
    for _ in range(60):
        m = (lo + hi) / 2
        if sum(u(m)) / STRATA < urban: lo = m
        else: hi = m
    t = u((lo + hi) / 2) if 0.0005 < urban < 0.9995 else [round(urban)] * STRATA
    return [w[a][s] * (t[s] if p else 1 - t[s]) for a in range(AGES) for s in range(STRATA) for p in (0, 1)]


WORK = [0, 0, 0, .35, .75, 1, 1, 1, 1, 1, .95, .88, .6, .3, .18, .08, .04, 0, 0, 0, 0]      # share at work or looking for it, by age, before it is scaled to the published rate (C: pattern of ILO rates)
CARE = [1.4, .6, .6, .6, .7, .8, .9, .9, 1, 1.1, 1.3, 1.5, 1.8, 2.3, 3, 3.8, 4.5, 5, 5, 5, 5]    # what a person of this age costs in care (C: profile of the EU Ageing Report)
def still_at_school(age, e): return 1 / (1 + math.exp((age - 6 - e) / 1.5)) if age >= 5 else 0.0


def country(c):
    s = src[c] = {}; gdp, heads, ppp = base[c]; pop = sum(heads); women = people(c)[1]; n = notes[c] = []
    game = GAME[c]["start"] if YEAR == 2026 else {}
    s["gdp"] = [round(gdp, 3), LAST, 1]; s["pop"] = [round(pop), YEAR, 1]
    p, x = {}, {}
    # --- conditions, as published
    kids = [get(c, "child_deaths", "child_deaths"), (get(c, "adult_m", "adult_m") + get(c, "adult_f", "adult_f")) / 2, get(c, "births", "births")]
    s["adult_deaths"] = [round(kids[1], 2) if s["adult_m"][2] else None, s["adult_m"][1], s["adult_m"][2]]; s.pop("adult_m"); s.pop("adult_f")
    cond = {"child_deaths": kids[0], "adult_deaths": kids[1], "births": kids[2], "water": get(c, "water", "water"), "power": get(c, "power", "power"), "homicides": get(c, "homicides", "homicides"), "road_deaths": get(c, "road_deaths", "road_deaths"),
            "integrity": get(c, "integrity", "wgi_integrity"), "order": get(c, "order", "wgi_order"), "learning": get(c, "learning", "test_scores")}
    life, years = near("school_life", c, LAST)[0], near("school_years", c, LAST)[0]
    cond["attendance"] = min(18.0, get(c, "attendance", "school_life") if life else get(c, "attendance", "school_years"))
    # --- people
    tfr = cond["births"]; bend = max(0.0, 0.1 + 0.6 * math.log(tfr / 1.6))     # poorest against richest fifth: about twice the births at five a woman, none below 1.4 (C: Demographic and Health Surveys)
    x["heads"] = cells(c, heads, bend); h = x["heads"]; cell = lambda f: [sum(h[a * 10 + k] * f(a) for a in range(AGES)) for k in range(10)]
    p["women"] = women; p["bend_births"] = bend
    asfr = RAW["births_by_age"][c]["2025" if YEAR == 2026 else "2000"]; k = tfr / max(1e-9, sum(asfr) * 5 / 1000); p["fertility"] = [v * k / 1000 for v in asfr]
    m = deaths_of(c, LAST); p["mortality"] = [m[1]] + m[2:22]; p["moves"] = moves(c)
    a_, b_ = near("urban", c, LAST - 10)[0], near("urban", c, LAST)[0]; grew = max(0.0, (b_ - a_) / 1000) if a_ and b_ else 0.003; young = sum(heads[3:7]) / pop; town = sum(h[1::2]) / pop
    p["to_town"] = min(0.2, grew / max(0.02, 1 - town) / max(0.1, young)) if town < 0.995 else 0.0       # share of the young in the country who move to town in a year, from the last ten years
    get(c, "active", "active"); act = (s["active"][0] or near_active(c)) / 100; over15 = sum(heads[3:]); k = act * over15 / sum(heads[a] * WORK[a] for a in range(AGES)); p["work"] = [min(0.97, WORK[a] * k) for a in range(AGES)]
    force = sum(heads[a] * p["work"][a] for a in range(AGES))
    u = get(c, "unemployment", "unemployment") / 100; p["jobless"] = u; p["jobless_young"] = get(c, "jobless_young", "youth_unemployment") / 100; workers = force * (1 - u)
    # --- schooling of each cohort: the young from the years they can expect, the old so that the mean is the published one
    mean = get(c, "schooling", "attained"); e = cond["attendance"]; top = max(mean, finished(e)); w15 = heads[5:]
    lo, hi = 0.0, 1.0
    for _ in range(40):
        b = (lo + hi) / 2; m_ = sum(v * max(0.3, top - b * i * 5) for i, v in enumerate(w15)) / sum(w15)
        if m_ > mean: lo = b
        else: hi = b
    x["years"] = [0.0] * AGES
    for a in range(AGES): x["years"][a] = max(0.3, top - lo * (a - 5) * 5) if a >= 5 else min(top, finished(e) / e * sum(still_at_school(q / 4, e) / 4 for q in range(20, a * 20 + 10)))
    p["return"] = 0.09 * cond["learning"] / 470       # a year of school adds 9 percent to pay (Psacharopoulos and Patrinos 2018), more where pupils learn more (C)
    pupils = sum(heads[a] * still_at_school(a * 5 + 2.5, e) for a in range(AGES))
    # --- what is made and what it is used for
    g = {k: get(c, k, k, 0.01) for k in ("cons", "gov_cons", "exports", "imports", "invest")}; g["invest"] = max(g["invest"], 0.05); g["remit"] = get(c, "remit", "remit", 0.01, 8)
    gi = get(c, "gov_invest", "gov_invest", 0.01); gi = min(max(gi, 0.005), 0.15, g["invest"] * 0.7)
    rev = min(0.9, get(c, "revenue", "imf_GGR_G01_GDP_PT", 0.01)); exp = min(1.1, get(c, "spending", "imf_G_X_G01_GDP_PT", 0.01))
    debt = get(c, "debt", "imf_GGXWDG_NGDP", 0.01); owed = get(c, "interest", "imf_ie", 0.01, 12)
    if not s["interest"][2] or LAST - s["interest"][1] > 6:      # the rate carries over better than the sum
        rates = [near("imf_ie", d, LAST, 12)[0] / near("imf_GGXWDG_NGDP", d, near("imf_ie", d, LAST, 12)[1])[0] for d in most_alike(c) if near("imf_ie", d, LAST, 12)[0] and near("imf_GGXWDG_NGDP", d, near("imf_ie", d, LAST, 12)[1])[0]][:15]; owed = min(owed, debt * 0.15) if s["interest"][2] else debt * median(rates)
    owed = min(owed, 0.25 * debt + 1e-4, 0.5 * rev, 0.5 * exp)
    health, hall, hext = get(c, "health_money", "health_gov", 0.01), get(c, "health_all", "health_all", 0.01), get(c, "health_ext", "health_ext", 0.01)
    school, arms = get(c, "school_money", "schools_gov", 0.01), get(c, "arms_money", "milex", 0.01)
    social = get(c, "protection_share", "protection_share", 0.01) * exp
    wage = max(0.25, min(0.72, get(c, "labour_share", "labour_share", 0.01)))     # of output, the self-employed counted in
    police = get(c, "police", "police") / 1000 * pop; wage1 = wage * gdp / workers; safe = min(0.03, max(0.006, police * 1.3 * wage1 / 0.65 / gdp))   # officers at 1.3 times usual pay, two thirds of the cost of police, courts and prisons (D); world mean about 1.7 percent
    rest = exp - gi - owed - health - school - arms - safe - social
    if rest < 0.05 * exp:      # functions from several publishers do not fit under one total: they give way in proportion
        k = (0.95 * exp - owed) / max(1e-9, gi + health + school + arms + safe + social); n.append("functions scaled by %.2f to fit under the published total" % k)
        gi, health, school, arms, safe, social = [v * k for v in (gi, health, school, arms, safe, social)]; rest = exp - gi - owed - health - school - arms - safe - social
    # Money published for schools is sometimes that of the centre alone (Nigeria: an eighth of usual pay for a teacher). Nobody teaches for less than six tenths of usual pay (D): the rest is moved from what has no published purpose.
    t1, t2 = get(c, "pupils_1", "ptr_primary"), get(c, "pupils_2", "ptr_secondary"); teach = pupils / (0.55 * t1 + 0.45 * t2); short = min(max(0.0, 0.6 * teach * wage1 / 0.76 / gdp - school), 0.5 * rest)
    if short > 0: school += short; rest -= short; n.append("%.1f%% of GDP moved to schools, since teachers would else earn under six tenths of usual pay" % (short * 100))
    services = health + school + arms + safe; admin = min(rest * 0.9, max(0.25 * rest, g["gov_cons"] - services)); other = rest - admin      # other: subsidies and grants to firms and bodies
    used = services + admin; slack = 1 - g["cons"] - used - g["invest"] - g["exports"] + g["imports"]
    if abs(slack) > 0.001:
        n.append("uses of output miss it by %.1f%% of GDP, put into trade and consumption" % (slack * 100)); g["imports"] = g["imports"] - slack * 0.5; g["cons"] += slack * 0.5
        if g["imports"] < 0.05: g["exports"] += 0.05 - g["imports"]; g["imports"] = 0.05
        if g["cons"] < 0.15: n.append("consumption under 15%"); g["exports"] -= 0.15 - g["cons"]; g["cons"] = 0.15
    private_i = g["invest"] - gi
    # --- what the state takes, by base
    part = {k: get(c, k, k, 0.01) for k in ("income_tax", "goods_tax", "trade_tax", "social_tax", "grants")}; part["grants"] = 0.0 if income[c] > math.log(15000) else max(0.0, part["grants"]) * 0.4    # the series holds fees too: two fifths taken as aid, in poorer countries (D)
    known = sum(part.values())
    if known > 0.97: part = {k: v * 0.97 / known for k, v in part.items()}
    firms = 0.35 + 0.2 * max(0.0, min(1.0, (math.log(40000) - income[c]) / math.log(20)))      # share of income tax paid by firms: a third in rich, half in poor countries (OECD Revenue Statistics)
    take = {"pay": rev * (part["income_tax"] * (1 - firms) + part["social_tax"]), "profit": rev * part["income_tax"] * firms, "goods": rev * part["goods_tax"], "trade": rev * part["trade_tax"], "aid": rev * part["grants"]}; take["other"] = rev - sum(take.values())
    # --- households: what they live on must add up to what is published, and come from somewhere
    q = [get(c, "q%d" % i, "q%d" % i, 0.01) for i in range(1, 6)]; k = sum(q); q = [v / k for v in q]
    per = [sum(h[a * 10 + i] for a in range(AGES)) for i in range(10)]; live = []
    for f in range(5):
        a, b = per[2 * f], per[2 * f + 1]; r = 1.1; z = a + r * b; live += [q[f] * g["cons"] * a / z, q[f] * g["cons"] * r * b / z]       # in town a tenth more, within the same fifth (D)
    save = [0.0, 0.0, 0.02, 0.02, 0.05, 0.05, 0.10, 0.10, 0.22, 0.22]; olds = cell(lambda a: 1.0 if a >= 13 else 0.0); job = cell(lambda a: p["work"][a]); rel = [1.5, 1.2, 1.0, 0.75, 0.55]
    pens = social * (0.40 + 0.20 * min(1.0, old_share[c] / 0.2)); ben = social - pens; lean = 0.7     # old age and survivors take three fifths of social protection in Europe (Eurostat COFOG 2022), less where few are old (D); pensions follow former pay (D)
    for cut in range(40):
        have = [live[i] / (1 - save[i] * 0.9 ** cut) for i in range(10)]; lv = [have[i] / per[i] if per[i] else 0 for i in range(10)]
        pw = [olds[i] * lv[i] ** lean if per[i] else 0 for i in range(10)]; bw = [per[i] * (lv[i] + 1e-12) ** -0.3 if per[i] else 0 for i in range(10)]
        P = [pens * v / sum(pw) for v in pw]; B = [ben * v / sum(bw) for v in bw]; R = [g["remit"] * v / sum(have) for v in have]
        for _ in range(30):      # no home lives on transfers for more than four fifths: what is over goes to the others
            over = 0.0; room = []
            for i in range(10):
                t = P[i] + B[i] + R[i]; most = 0.8 * have[i]
                if t > most > 0: f = most / t; over += t - most; P[i] *= f; B[i] *= f; R[i] *= f
                room.append(max(0.0, most - (P[i] + B[i] + R[i])))
            if over < 1e-9 or sum(room) < 1e-9: break
            for i in range(10): B[i] += over * room[i] / sum(room)
        net = [have[i] - P[i] - B[i] - R[i] for i in range(10)]; avg = sum(net) / pop; prog = [(net[i] / per[i] / avg) ** 0.5 if per[i] else 0 for i in range(10)]
        tau = take["pay"] / (sum(net) + take["pay"])
        for _ in range(40):
            T = [min(0.6, tau * v) for v in prog]; gross = [net[i] / (1 - T[i]) for i in range(10)]; paid = sum(t * v for t, v in zip(T, gross)); tau *= (take["pay"] / paid) ** 0.7 if paid > 0 else 1
        own = sum(gross) - wage
        if own >= 0.02: break
    if own < 0.02: n.append("labour share lowered from %.2f to %.2f: households do not live on more than that" % (wage, max(0.15, sum(gross) - 0.02))); wage = max(0.15, sum(gross) - 0.02); own = sum(gross) - wage; wage1 = wage * gdp / workers
    top_heavy = [gross[i] * (gross[i] / per[i] if per[i] else 0) for i in range(10)]; O = [min(0.9 * gross[i], own * v / sum(top_heavy)) for i, v in enumerate(top_heavy)]
    for _ in range(50):
        gapp = own - sum(O)
        if gapp < 1e-9: break
        room = [0.9 * gross[i] - O[i] for i in range(10)]; O = [O[i] + gapp * room[i] / sum(room) for i in range(10)]
    pay = [gross[i] - O[i] for i in range(10)]; out_of = [min(0.9, u * rel[i // 2]) for i in range(10)]; k = u * sum(job) / max(1e-12, sum(j * o for j, o in zip(job, out_of))); out_of = [min(0.95, o * k) for o in out_of]
    emp = [job[i] * (1 - out_of[i]) for i in range(10)]; workers = sum(emp); wage1 = wage * gdp / workers
    p["skill"] = [pay[i] / max(1e-12, emp[i]) / (wage / workers) if per[i] else 0 for i in range(10)]; p["idle"] = [o / u if u > 1e-9 else 1.0 for o in out_of]
    p["owners"] = [v / own for v in O]; p["pay_tax"] = T; p["pension"] = [P[i] * gdp / max(1e-9, olds[i]) / wage1 if per[i] and olds[i] else 0 for i in range(10)]; p["benefit"] = [B[i] * gdp / per[i] / wage1 if per[i] else 0 for i in range(10)]
    p["remit"] = [v for v in R]; p["spend_rate"] = [live[i] / have[i] if have[i] else 1 for i in range(10)]; x["living"] = [v * gdp for v in live]
    # --- firms
    profit = 1 - wage - take["goods"] - take["trade"] - take["other"] - take["profit"] + other
    if profit < own + 0.01: n.append("profits %.3f do not cover what owners live on %.3f: part of it is taken to be pay of their own work abroad or from wealth" % (profit, own))
    p["payout"] = min(0.95, own / max(0.01, profit)); p["owners_extra"] = max(0.0, own - p["payout"] * profit)      # income from wealth abroad
    wgov_goods = {}
    # --- services: money, staff, goods, buildings. Cost of a place = pay and support that go with one doctor, nurse, teacher or officer
    med = (get(c, "doctors", "doctors") + get(c, "nurses", "nurses")) / 1000 * pop; public = health / max(hall, health + 1e-9);
    shares = {"health": (0.60, 0.33, 0.07), "schools": (0.76, 0.16, 0.08), "safety": (0.75, 0.18, 0.07)}       # pay, goods, buildings (health: OECD and WHO; schools: UNESCO; safety: D)
    growth = min(0.05, max(-0.01, growth_of(c)))
    for name, money, staff, own_share in (("health", health, med, public), ("schools", school, teach, 1.0), ("safety", safe, max(police, 1.0), 1.0)):
        a, b, d = shares[name]; mine = staff * own_share
        most = 8.0 * mine * wage1 / max(1e-9, money * gdp)      # a place with its support costs eight times usual pay at most (D); in the poorest countries the rest is medicine and campaigns
        if a > most: b += a - most; a = most
        p[name] = [money * gdp * a / max(mine, 1e-6) / wage1, a, b, d]; x[name] = [mine, staff - mine]
    p["private_health"] = (hall - health) * (1 - hext / max(1e-9, 1 - public) if hext < 1 - public else 0.1); p["buildings_age"] = growth
    p["need_health"] = sum(heads[a] * CARE[a] for a in range(AGES)); p["pupils"] = pupils
    k = capital(c, LAST if YEAR < 2026 else min(2024, LAST)); r = near("gdp_real", c, min(2024, LAST))[0]; ky = k / r if k and r else None
    if ky is None: ky = median([v for d in most_alike(c) if (v := ratio(d)) is not None][:15])
    s["capital"] = [round(ky, 3) if k else None, min(2024, LAST), 1 if k else 0]
    public_k = gi / (0.04 + max(0.0, growth)); ky = max(ky, public_k * 1.3); x["capital"] = [(ky - public_k) * gdp, public_k * gdp]
    p["use"] = [private_i, g["exports"], g["imports"], g["cons"]]; p["take"] = [take[k] for k in ("profit", "goods", "trade", "other", "aid")]; p["give"] = [health, school, safe, gi, admin, arms, other, social]
    p["ppp"] = ppp; p["wage"] = wage; p["output0"] = gdp; p["growth_past"] = growth; p["swing"] = swing(c)
    # --- debts. Who holds them: foreigners hold what the World Bank counts as external public debt; for rich countries about a third (D)
    ext = near("debt_ext_public", c, LAST)[0]; ext = min(0.95, ext / 1e6 / max(1e-9, debt * gdp)) if ext and debt else 0.33; s["debt_abroad"] = [round(ext, 4), LAST, 1] if near("debt_ext_public", c, LAST)[0] else [None, LAST, 0]
    net = near("imf_GGXWDN_G01_GDP_PT", c, LAST, 5)[0]; s["assets"] = [round(debt * 100 - net, 2) if net is not None else None, LAST, int(net is not None)]; p["assets"] = owned(c, debt, gdp, exp - rev)[0]
    p["money"] = moneys(c); p["banking"] = banking(c, s, debt, ext); p["pension_law"] = pension_law(c); p["research"] = max(0.0005, get(c, "research", "research", 0.01, 12))
    infl = expected_inflation(c); nominal = owed / debt if debt > 0.02 else 0.05; s["inflation"] = [round(infl * 100, 2), LAST, 1]
    p["inflation"] = infl; p["rate"] = nominal; x["debt"] = [debt * gdp * (1 - ext), debt * gdp * ext]; s["rate"] = [round(nominal * 100, 3), s["interest"][1], s["interest"][2]]
    # --- habits
    smoke = get(c, "smoking", "smoking", 0.01); cw = get(c, "child_work", "child_work", 0.01) if income[c] < math.log(25000) else 0.0
    if income[c] >= math.log(25000) and not near("child_work", c, LAST)[0]: s["child_work"] = [None, LAST, 0]
    p["habits"] = [smoke, 1.0, cw]
    # --- poverty: surveys find less than the national accounts; one factor for each country closes the gap at the start
    poor = near("poverty", c, LAST)[0]; get(c, "poverty", "poverty"); p["survey"] = survey(live, per, gdp, ppp, poor, q)
    p["spread"] = [v * sigma(q) for v in (0.45, 0.45, 0.15, 0.15, 0.13, 0.13, 0.15, 0.15, 0.45, 0.45)]
    s["conditions"] = None; s.pop("conditions"); cond["invest"] = private_i; made = sum(heads[a] * p["work"][a] * math.exp(p["return"] * x["years"][a]) for a in range(AGES)) * (1 - u)
    cond["knowhow"] = gdp * ppp / (x["capital"][0] * ppp) ** ALPHA / (made / 1e6) ** (1 - ALPHA); p["level"] = {k: cond[k] for k in CONDS}
    return {"x": x, "p": p}


def near_active(c): return median([v for d in most_alike(c) if (v := near("active", d, LAST)[0]) is not None][:15])
def ratio(c): k = capital(c, min(2023, LAST)); r = near("gdp_real", c, min(2023, LAST))[0]; return k / r if k and r else None
def growth_of(c):
    v = [RAW["imf_NGDP_RPCH"].get(c, {}).get(str(y)) for y in range(LAST - 9, LAST + 1)]; v = [q for q in v if q is not None]; return median(v) / 100 if v else 0.02
def swing(c):
    """How much growth scatters from year to year, half drawn to what is usual."""
    v = [q for y in range(max(1991, LAST - 24), LAST + 1) if (q := RAW["imf_NGDP_RPCH"].get(c, {}).get(str(y))) is not None]
    if len(v) < 8: return 0.03
    m = median(v); return 0.5 * 0.03 + 0.5 * min(0.1, 1.48 * median([abs(q - m) for q in v]) / 100)
def expected_inflation(c):
    """What lenders can expect: the publisher's outlook for the next five years where there is one, else the last five years."""
    s = RAW["imf_PCPIPCH"].get(c, {}); v = [s[str(y)] for y in range(YEAR, YEAR + 5) if str(y) in s] if YEAR == 2026 else [s[str(y)] for y in range(YEAR - 3, YEAR) if str(y) in s]
    return max(-0.01, min(1.5, median(v) / 100)) if v else 0.03
def sigma(q): return max(0.25, N.inv_cdf(.8) - N.inv_cdf(max(0.21, min(0.79, 1 - q[4]))))
def below(line, live, per, gdp, ppp, f, sp): return sum(per[i] * N.cdf((math.log(line / (live[i] * gdp * 1e6 * ppp * f / per[i])) ) / sp[i // 2]) for i in range(10) if per[i] > 0 and live[i] > 0) / sum(per)
def survey(live, per, gdp, ppp, poor, q):
    if poor is None: return 0.8
    sp = [v * sigma(q) for v in (0.45, 0.15, 0.13, 0.15, 0.45)]; lo, hi = 0.15, 3.0
    if poor < 2: return 0.8      # too few poor to tell
    for _ in range(50):
        f = math.sqrt(lo * hi)
        if below(3 * 365 * 1.2, live, per, gdp, ppp, f, sp) > poor / 100: lo = f      # the line is in dollars of 2021; prices rose by a fifth since
        else: hi = f
    return math.sqrt(lo * hi)


# ---- money, banks, research, what states own ---------------------------------------------------------------------------
ANCHORS = ["USA", "FRA", "AUS", "ZAF", "IND", "SGP"]      # one country for each money that others use or follow; the core only sees the number of the group
SINCE = {"HRV": 2023, "BGR": 2026}                       # joined the euro later than the published years show
SAID = {"AND": ("FRA", 1), "GIN": None}                  # no rate published: Andorra uses the euro by treaty of 2011
def moneys(c):
    """Own money, or that of others: read from the yearly rates of eight years. [1 own, group, base money, 1 if it counts for the group]"""
    s = RAW["dollar"]; ys = [y for y in range(LAST - 9, LAST - 1)]; v = lambda q: [s.get(q, {}).get(str(y)) for y in ys]; a = v(c)
    if c in ANCHORS: return [0.0 if c == "FRA" and YEAR > 2001 else 1.0, float(ANCHORS.index(c)), BASE_MONEY, 1.0]
    if YEAR == 2026 and c in SAID and SAID[c] or c in SINCE and YEAR >= SINCE[c]: return [0.0, 1.0, 0.0, 1.0]
    if None in a or len(a) < 5: return [1.0, -1.0, BASE_MONEY, 0.0]
    best = None
    for b in ANCHORS:
        w = v(b)
        if None in w: continue
        r = [math.log(p / q) for p, q in zip(a, w)]; m = sum(r) / len(r); sd = math.sqrt(sum((x - m) ** 2 for x in r) / len(r))
        if best is None or sd < best[0]: best = (sd, b, max(map(abs, r)))
    if best[0] < 0.0015 and best[2] < 0.003: return [0.0, float(ANCHORS.index(best[1])), 0.0, 1.0 if best[1] == "FRA" else 0.0]
    if best[0] < 0.008: return [0.0, float(ANCHORS.index(best[1])), 0.0, 0.0]
    return [1.0, -1.0, BASE_MONEY, 0.0]
BASE_MONEY = 0.10      # cash and what banks keep at the central bank, part of output (C: 5 to 15 percent where money is not much hoarded)
# What states own where the IMF publishes no net debt: percent of output or billions of dollars, with who says so. Estimates of others, not accounts: only used inside.
OWNS = {"KIR": ("%", 340, "World Bank, MPO April 2025"), "NRU": ("%", 152, "World Bank, MPO April 2025"), "TUV": ("%", 261, "Tuvalu Trust Fund 2021"), "KWT": ("bn", 1000, "estimate, universalassetowners.com 2026"), "QAT": ("bn", 574, "estimate, Global SWF 2026"),
        "ARE": ("bn", 1110, "estimate, Zawya 2025, ADIA alone"), "BRN": ("bn", 78, "estimate, Caproasia 2025"), "SGP": ("bn", 1088, "estimates, GIC and Temasek, Caproasia 2025")}
LASTS = {"TLS": (9, "World Bank, MPO April 2025: Petroleum Fund used up within ten years")}
def owned(c, debt, gdp, lack):
    """Claims of the state on others, part of output, and whether an accountant published them."""
    net = near("imf_GGXWDN_G01_GDP_PT", c, LAST, 5)[0]
    if net is not None: return max(0.0, debt - net / 100), 1
    if YEAR == 2026 and c in OWNS: k, v, _ = OWNS[c]; return (v / 100 if k == "%" else v * 1000 / gdp), 0
    if YEAR == 2026 and c in LASTS: return LASTS[c][0] * max(0.0, lack), 0
    # Else from what flowed: surpluses that did not go into paying back debt, minus deficits that were not borrowed, in dollars, since anybody counted.
    f = 0.0
    for y in range(max(1990, LAST - 30), LAST + 1):
        b, g, d0, d1, g0 = (RAW[k].get(c, {}).get(str(q)) for k, q in (("imf_GGXCNL_NGDP", y), ("gdp", y), ("imf_GGXWDG_NGDP", y - 1), ("imf_GGXWDG_NGDP", y), ("gdp", y - 1)))
        if b is None or not g: continue
        new = d1 / 100 * g - d0 / 100 * g0 if None not in (d0, d1, g0) else 0.0; surplus = b / 100 * g
        f = max(0.0, f + (surplus + min(0.0, new) if surplus > 0 else min(0.0, surplus + max(0.0, new))))
    return f / 1e6 / gdp, 0
EU = set("AUT BEL BGR HRV CYP CZE DNK EST FIN FRA DEU GRC HUN IRL ITA LVA LTU LUX MLT NLD POL PRT ROU SVK SVN ESP SWE NOR".split())
def pension_law(c):
    """How much of ageing reaches pensions under present law. In the EU spending goes from 11.4 percent of output in 2022 to 12.1 in 2045 while the old for each worker rise by half: an eighth of it
    (2024 Ageing Report); OECD 8.8 to 10.0 in 2050, three tenths (Pensions at a Glance 2025). Others: 0.33 +-0.17, all spending of states against the share of old people 1995 to 2015 (B)."""
    return 0.15 if c in EU else 0.3
def banking(c, s, debt, ext):
    """Credit to firms and homes, part not served, own capital against what was lent, part of state debt at home that banks hold, part not served at the peak of a crisis."""
    cr = max(0.02, get(c, "credit", "credit", 0.01)); bad = max(0.003, get(c, "bad_loans", "bad_loans", 0.01)); k = max(0.04, get(c, "bank_capital", "bank_capital", 0.01)); st = get(c, "bank_state", "bank_state", 0.01)
    rich = max(0.0, min(1.0, (income[c] - math.log(8000)) / math.log(4)))      # 11 percent in rich, 30 in other countries (Laeven and Valencia 2018)
    return [cr, bad, k, min(0.9, st / max(0.01, debt * (1 - ext))), 0.30 - 0.19 * rich]


def tidy(v):
    if isinstance(v, float): return float("%.7g" % v)
    if isinstance(v, list): return [tidy(q) for q in v]
    if isinstance(v, dict): return {k: tidy(q) for k, q in v.items()}
    return v


def usual(out):
    """How far each country lies from what is usual for its income, and how far its income puts it from the middle: what fades at the fitted speed."""
    fit = json.loads((ROOT / "tools/core/fitted.json").read_text()); scatter = math.sqrt(sum(v["p"]["swing"] ** 2 for v in out.values()) / len(out))
    for v in out.values(): v["p"].update({"far": [], "poorer": [], "luck": [], "z0": []})
    for k in CONDS:
        ys = {c: to_z(k, v["p"]["level"][k]) for c, v in out.items()}; known = [c for c in ys if src[c].get(k, [0, 0, 1])[2]]; f = fit.get(k, {"own": 0, "poor": 0, "walk": 0})
        xs = {c: income[c] for c in out}; mx = sum(xs[c] for c in known) / len(known); my = sum(ys[c] for c in known) / len(known)
        slope = sum((xs[c] - mx) * (ys[c] - my) for c in known) / sum((xs[c] - mx) ** 2 for c in known)
        for c, v in out.items():
            p = v["p"]; p["far"].append(my + slope * (xs[c] - mx) - ys[c]); p["poorer"].append(slope * (mx - xs[c])); p["luck"].append(f["walk"] * (p["swing"] / scatter if k == "knowhow" else 1.0)); p["z0"].append(ys[c])
    # What moved a country in the last ten years for reasons nobody has named goes on for a while, where history says so.
    import fit as F
    for v in out.values(): v["p"]["drift"] = []
    for k in CONDS:
        keep = F.SPEC["conditions"][k].get("keep", 0.0); seen = {}
        for b in range(LAST - 1, LAST - 7, -1):
            if keep > 0:
                for c, s in F.unexplained(k, (b - 10, b)).items(): seen.setdefault(c, s)
        mid = median(seen.values()) if seen else 0.0; wide = 2.5 * sorted(abs(s - mid) for s in seen.values())[int(len(seen) * 0.8)] if seen else 0.0
        for c, v in out.items(): v["p"]["drift"].append(max(-wide, min(wide, seen.get(c, mid) - mid)) * keep / (1 - math.exp(-10 / F.STAY)) * 10 / F.STAY)
    for v in out.values(): v["p"].pop("level")


if __name__ == "__main__":
    basics(); out = {}
    for c in sorted(base): out[c] = country(c)
    usual(out); know = sorted(v["p"]["z0"][list(CONDS).index("knowhow")] for c, v in out.items() if src[c]["capital"][2]); front = know[int(len(know) * 0.9)] + 0.3      # Know.ABOVE
    to = ROOT / ("game/core/data/start.json" if YEAR == 2026 else "research/core2/start%d.json" % YEAR); to.parent.mkdir(parents=True, exist_ok=True)
    to.write_text(json.dumps(tidy({"year": YEAR, "moneys": ANCHORS, "front": front, "countries": {c: {**v, "src": src[c]} for c, v in out.items()}}), separators=(",", ":")))
    pub = {}; 
    for c in out:
        for k, v in src[c].items(): pub.setdefault(k, [0, 0])[v[2]] += 1
    print(len(out), "countries", to.stat().st_size // 1024, "KB;", "stand-ins:", ", ".join("%s %d" % (k, v[0]) for k, v in sorted(pub.items(), key=lambda q: -q[1][0]) if v[0]))
    if "-v" in sys.argv:
        for c in out: print(c, "; ".join(notes[c]))
