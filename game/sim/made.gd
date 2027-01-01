class_name SimMade
extends RefCounted
## Laws the player wrote, once they have been put into terms (docs/ai-interface.md). Nothing here reads text: who is paid, what is banned, how much
## and from what money arrives as plain fields. Here it is worked out what that costs in this country, what the named source can raise, whom it wins
## and loses, what it does over time, and whether it passes.
##
## An act may carry a `sense`: what the language model takes to follow from it in general, as {better, worse, for, against, reach, felt, why}.
## It only says which way things go. How far they go is decided here, from the money, the number of people, and how bad the matter is in the
## country. Without a `sense` the subject's own entry in data/content/society.json is used.
##
## Laws in force are in `s.made`: [{id, title, acts, words, since, until, paid, told}, ...]. Static functions over a Sim.
## The sizes are this game's own judgement.

const DO := ["pay", "spend", "save", "tax", "untax", "ban", "allow", "require", "cap", "own", "sell", "talk", "force", "speak", "probe", "wait"]
const COSTS := ["pay", "spend", "untax"]
const LONG := 240           ## months a law without an end counts
const MAX_COST := 20.0      ## percent of GDP a year
const MOST := 12            ## laws of their own a player can have in force
## How many people something touches, as a share of the population, and how much of the economy is sold of it, in %.
const REACH := {"all": 0.95, "half": 0.5, "many": 0.18, "some": 0.05, "few": 0.01, "rare": 0.0012, "handful": 0.00005}
const TRADE := {"huge": 5.0, "large": 1.4, "medium": 0.25, "small": 0.04, "tiny": 0.006, "none": 0.0}
const FELT := {"strongly": 1.5, "somewhat": 0.6, "hardly": 0.2}
const PRINCIPLE := ["freedom", "honesty", "order", "defence"]   ## what concerns the whole country, however few it touches directly
## What one full unit of "better" does, the problem in needs.json it works on, and the channel of impact.json that gives it its size in this country.
const AREAS := {
	"incomes": [[["approval", 1.2]], "poverty", "support"], "jobs": [[["unemployment", -0.3]], "joblessness", "jobs"], "prices": [[["inflation", -0.3]], "prices", "food"],
	"business": [[["growth", 0.3, 3]], "slump", "firms"], "health": [[["approval", 1.0]], "health", "health"], "education": [[["growth", 0.2, 24], ["approval", 0.5]], "schooling", "schools"],
	"housing": [[["approval", 1.0]], "housing", "housing"], "safety": [[["stability", 2.4], ["approval", 0.5]], "crime", "policing"], "order": [[["stability", 3.2]], "unrest", "policing"],
	"freedom": [[["freedom", 5.0]], "unfreedom", "liberties"], "fairness": [[["approval", 0.8]], "inequality", "support"], "honesty": [[["integrity", 3.2]], "corruption", "oversight"],
	"environment": [[["approval", 0.5]], "pollution", "green"], "defence": [[["stability", 0.8]], "threat", "defence"], "community": [[["stability", 0.9], ["approval", 0.4]], "unrest", "support"],
	"supply": [[["inflation", -0.12], ["growth", 0.06, 3]], "electricity", "energy"]}


static func society(sim: Sim) -> Dictionary:
	return sim.content.get("society", {"groups": {}, "things": {}})


static func group(sim: Sim, id: String) -> Dictionary:
	return society(sim)["groups"].get(id, {})


static func thing(sim: Sim, id: String) -> Dictionary:
	return society(sim)["things"].get(id, {})


static func all(sim: Sim) -> Array:
	return sim.s.get("made", [])


static func law(sim: Sim, id: String) -> Dictionary:
	for l: Dictionary in all(sim):
		if l["id"] == id: return l
	return {}


# --- What is missing, and what cannot be done ------------------------------------------

## {gaps: [{act, field, why}], barred}. A gap is something only the player can know.
static func check(sim: Sim, acts: Array) -> Dictionary:
	var out := {"gaps": [], "barred": ""}
	for i in acts.size():
		var a: Dictionary = acts[i]
		if not a["do"] in DO:
			out["barred"] = "A government has no way to do this."
			return out
		if a["do"] in ["wait", "speak"]: continue
		var named: bool = a.get("what", "") != "" or a.get("who", "") != "" or a.get("about", "") != ""
		if not named: out["gaps"].append({"act": i, "field": "what", "why": {"pay": "Who should get the money?", "tax": "What should be taxed?", "untax": "Which tax should fall?"}.get(a["do"], "What is this about?")})
		elif a["do"] == "pay" and a.get("who", "") == "" and a.get("sense", {}).get("reach", "") == "": out["gaps"].append({"act": i, "field": "who", "why": "Who should get it?"})
		if a["do"] in ["ban", "sell"] and a.get("what", "") == "elections" and a["do"] == "sell": out["barred"] = "This cannot be sold."
	for a: Dictionary in acts:
		if a["do"] in ["untax", "tax"] and a.get("what", "") == "elections": out["barred"] = "There is nothing to tax here."
	if out["barred"] == "" and (out["gaps"] as Array).is_empty():
		var c := cost(sim, acts)
		if float(c["out"]) > MAX_COST: out["barred"] = "This would cost %s of the whole economy every year. No state could pay that." % SimText.percent(float(c["out"])) if float(c["out"]) < 100.0 else "This would cost more every year than the whole country earns."
	return out


# --- Money ------------------------------------------------------------------------------

## The people an act is for, as a share of the population.
static func heads(sim: Sim, a: Dictionary) -> float:
	var g := group(sim, a.get("who", ""))
	var guess: float = REACH.get((a.get("sense", {}) as Dictionary).get("reach", ""), 0.0)
	var v := float(a["heads"]) if a.has("heads") else (float(g["share"]) / 100.0 * (1.0 if not a.get("part", false) else 0.4) if not g.is_empty() and (not a.get("part", false) or guess == 0.0) else (guess if guess > 0.0 else 0.05))
	if not g.is_empty() and a.get("part", false) and guess > 0.0 and not a.has("heads"): v = minf(guess, float(g["share"]) / 100.0)
	return clampf(v, 0.000001, 1.0)


## What is sold of a subject in a year, in % of GDP.
static func trade(sim: Sim, id: String, size := "") -> float:
	if size != "": return float(TRADE[size])
	return float(thing(sim, id).get("base", 0.2))


## What one act costs (above 0) or brings in (below 0) a year, in % of GDP, and whether that had to be assumed.
static func bill(sim: Sim, a: Dictionary) -> Array:
	var gdp := maxf(0.001, float(sim.me()["gdp"])) * 1e9
	var people := maxf(0.001, float(sim.me()["pop"])) * 1e6
	var size := float(a.get("size", 1.0))
	var known := float(a.get("sum", 0.0)) > 0.0
	var rate := float(a.get("rate", 0.0))
	var can := 0.55 + 0.45 * float(sim.me()["integrity"]) / 100.0   # what a tax office gets of what it is owed
	match String(a["do"]):
		"pay", "spend":
			if known and a.get("each", false): return [float(a["sum"]) * heads(sim, a) * people / gdp * 100.0, false]
			if known: return [float(a["sum"]) / gdp * 100.0, false]
			if a["do"] == "pay" and rate > 0.0 and a.get("market", "") == "": return [rate * 0.5 * heads(sim, a) * 100.0, true]   # a share of what people earn
			if a["do"] == "pay" and a.get("what", "") == "": return [0.06 * heads(sim, a) * 100.0 * size, true]                   # six percent of an income
			if a["do"] == "pay": return [maxf(0.0005, trade(sim, a.get("what", ""), a.get("market", ""))) * (rate if rate > 0.0 else 1.0) * clampf(heads(sim, a) * 1.6, 0.02, 1.0) * size, true]
			return [maxf(0.002, minf(0.6, trade(sim, a.get("what", ""), a.get("market", "")) * 0.6 if a.has("market") else 0.3)) * size, true]
		"save":
			if known: return [-float(a["sum"]) / gdp * 100.0, false]
			return [-minf(1.2, maxf(0.002, trade(sim, a.get("what", ""), a.get("market", "")) if a.has("market") else 0.5) * (rate if rate > 0.0 else 0.25)) * size, true]
		"tax", "untax":
			var base := trade(sim, a.get("what", ""), a.get("market", "")) if a.get("what", "") != "" else 0.0
			if base <= 0.0 and a.get("who", "") == "rich": base = 9.0
			elif base <= 0.0: base = heads(sim, a) * 45.0
			if known and a.get("each", false): return [clampf(float(a["sum"]) * heads(sim, a) * people / gdp * 100.0, 0.0, base * 0.5) * (-can if a["do"] == "tax" else 1.0), false]
			if known and a.get("total", false): return [minf(float(a["sum"]) / gdp * 100.0, base * 0.5) * (-can if a["do"] == "tax" else 1.0), false]
			var r := rate if rate > 0.0 else 0.1 * size
			if a["do"] == "untax": return [base * clampf(r if rate > 0.0 else 0.15, 0.0, 0.3), rate <= 0.0]
			return [-yielded(base, r) * can, rate <= 0.0]
		"own": return [float(a["sum"]) / gdp * 100.0 if known else clampf(trade(sim, a.get("what", ""), a.get("market", "")) * 0.8, 0.002, 4.0) * (rate if rate > 0.0 else 1.0), not known]
		"sell": return [-float(a["sum"]) / gdp * 100.0 if known else -clampf(trade(sim, a.get("what", ""), a.get("market", "")) * 0.7, 0.002, 4.0) * (rate if rate > 0.0 else 1.0), not known]
		"require", "cap", "force", "probe", "talk": return [0.004 * size, true]
	return [0.0, false]


## What a tax brings in: the higher the rate, the more people avoid it. Above about 60% a higher rate brings in less.
static func yielded(base: float, rate: float) -> float:
	return base * rate * maxf(0.0, 1.0 - 0.8 * rate)


## The most a source of money can give a year, in % of GDP.
static func source(sim: Sim, f: Dictionary) -> float:
	match String(f.get("by", "")):
		"tax": return yielded(trade(sim, f.get("what", ""), f.get("market", "")) if f.get("what", "") != "" else (9.0 if f.get("who", "") == "rich" else heads(sim, f) * 45.0), 0.35) * (0.55 + 0.45 * float(sim.me()["integrity"]) / 100.0)
		"cut": return float(sim.me()["milex"]) * 0.3 if f.get("what", "") == "army" else (0.5 * TRADE.get(f.get("market", ""), 1.0) if f.has("market") else 0.5)
		"sale": return clampf(trade(sim, f.get("what", ""), f.get("market", "")) * 0.7, 0.002, 4.0)
		"fines": return 0.03
		"profits": return maxf(0.02, trade(sim, f.get("what", ""), f.get("market", "")) * 0.1)
	return 0.0


## {out, in, short, debt, assumed} in % of GDP a year. `short` is what the named source cannot raise.
static func cost(sim: Sim, acts: Array) -> Dictionary:
	var out := {"out": 0.0, "in": 0.0, "short": 0.0, "debt": 0.0, "assumed": false}
	for a: Dictionary in acts:
		var b := bill(sim, a)
		out["assumed"] = out["assumed"] or b[1] and absf(b[0]) > 0.01
		if b[0] < 0.0:
			out["in"] -= b[0]
			continue
		out["out"] += b[0]
		var f: Dictionary = a.get("fund", {})
		if f.get("by", "") == "": continue
		if f["by"] == "debt":
			out["debt"] += b[0]
			continue
		var got := minf(b[0], source(sim, f))
		out["in"] += got
		out["short"] += b[0] - got
	return out


# --- Who wins, who loses, and what it does ------------------------------------------------

## What the law does in general: the model's reading, or the entry of its subject.
static func sense(sim: Sim, a: Dictionary) -> Dictionary:
	if not (a.get("sense", {}) as Dictionary).is_empty(): return a["sense"]
	var who: String = a.get("who", "")
	var good: bool = a["do"] in ["pay", "spend", "untax", "allow", "talk"]
	return {"better": [], "worse": [], "for": [who] if good and who != "" else [], "against": [who] if not good and who != "" else [], "reach": "", "felt": "somewhat", "why": ""}


## {for: [[group, weight], ...], against: [...]}, strongest first. A weight of 1 is a large group that feels it strongly.
static func sides(sim: Sim, acts: Array) -> Dictionary:
	var sum := {}
	for a: Dictionary in acts:
		var x := sense(sim, a)
		var b := bill(sim, a)
		var felt: float = FELT.get(x.get("felt", ""), 0.55) * float(a.get("size", 1.0))
		if a["do"] in COSTS: felt *= clampf(sqrt(absf(float(b[0])) / maxf(0.0001, heads(sim, a)) / 6.0), 0.15, 1.6)   # how much reaches each of them
		for side: Array in [["for", 1.0], ["against", -1.0]]:
			for id: String in x.get(side[0], []):
				if group(sim, id).is_empty(): continue
				var share := minf(float(group(sim, id)["share"]) / 100.0, maxf(0.002, heads(sim, a) * 3.0) if a.get("who", "") != "" or x.get("reach", "") != "" else 1.0)
				sum[id] = float(sum.get(id, 0.0)) + float(side[1]) * sqrt(share) * felt
		var f: Dictionary = a.get("fund", {})
		if f.get("by", "") in ["tax", "cut"]:
			var payer: String = f.get("who", "") if f.get("who", "") != "" else _payers(f.get("what", ""))
			if payer != "": sum[payer] = float(sum.get(payer, 0.0)) - 0.5 * sqrt(float(group(sim, payer)["share"]) / 100.0)
	var out := {"for": [], "against": []}
	for id: String in sum:
		if absf(sum[id]) > 0.01: out["for" if sum[id] > 0.0 else "against"].append([id, absf(sum[id])])
	for k: String in out: (out[k] as Array).sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
	return out


## Who feels it when this is taxed or cut.
static func _payers(what: String) -> String:
	return {"army": "soldiers", "luxury": "rich", "wealth": "rich", "high_pay": "rich", "land": "landlords", "empty_homes": "landlords", "cars": "drivers", "fuel": "drivers", "roads": "drivers", "banking": "banks", "profits": "firms", "tech": "firms", "factories": "firms", "farming": "farmers", "schools": "teachers", "health": "nurses", "culture": "artists", "public_offices": "officials", "food": "poor", "alcohol": "workers", "tobacco": "workers", "flights": "rich", "pollution": "firms", "tourism": "small_firms"}.get(what, "")


## How bad the matter is here, as a factor: a cure for a problem nobody has does little.
static func urgency(sim: Sim, problem: String, now: Dictionary) -> float:
	if not now.has(problem) or float(now[problem][0]) < 0.0: return 1.0
	return 0.55 + 0.95 * float(now[problem][0])


## The usual effect list, in the sizes this country would see.
static func effects(sim: Sim, acts: Array) -> Array:
	var out := []
	var now := SimNeeds.survey(sim)
	for a: Dictionary in acts:
		var x := sense(sim, a)
		var months := int(a.get("months", 0)) if int(a.get("months", 0)) > 0 else LONG
		var b := float(bill(sim, a)[0])
		var w: float = pow(heads(sim, a) if x.get("reach", "") == "" else float(REACH[x["reach"]]), 0.25) * float(FELT.get(x.get("felt", ""), 0.55)) * 1.6 * float(a.get("size", 1.0))
		if a["do"] in COSTS: w *= clampf(pow(absf(b) / 0.3, 0.4), 0.15, 1.8)
		var plain: bool = a["do"] == "ban" and a.get("about", "") == "" and not a.get("part", false) and not (thing(sim, a.get("what", "")).get("ban", []) as Array).is_empty()   # a whole subject is banned: its own entry knows best
		for side: Array in [] if plain else [["better", 1.0], ["worse", -1.0]]:
			for area: String in x.get(side[0], []):
				if not AREAS.has(area): continue
				var k: float = (maxf(w, 0.75 * float(FELT.get(x.get("felt", ""), 0.55)) * float(a.get("size", 1.0))) if area in PRINCIPLE and not a["do"] in COSTS else w) * float(side[1]) * (urgency(sim, AREAS[area][1], now) if side[1] > 0.0 else 1.0)
				var list: Array = (AREAS[area][0] as Array).map(func(e: Array) -> Dictionary: return {"m": e[0], "shift": float(e[1]) * k, "for": months, "lag": int(e[2]) if e.size() > 2 else 1})
				out.append_array(here(sim, list, AREAS[area][2]))
		if plain or (x.get("better", []) as Array).is_empty() and (x.get("worse", []) as Array).is_empty(): out.append_array(_by_subject(sim, a, b, months, now))
		if absf(b) > 0.0005:
			var once: bool = a["do"] in ["own", "sell"] or a.get("once", false)
			out.append({"m": "balance", "shift": -b, "for": 12 if once else months})
		var f: Dictionary = a.get("fund", {})
		if f.get("by", "") in ["tax", "cut", "sale", "fines", "profits"] and b > 0.0:
			var got := minf(b, source(sim, f))
			out.append({"m": "balance", "shift": got, "for": 12 if f["by"] == "sale" else months})
			if f["by"] == "cut" and f.get("what", "") == "army": out.append({"m": "stability", "shift": -got * 0.8, "for": months})
			if f["by"] == "cut":
				for e: Array in thing(sim, f.get("what", "")).get("spend", []):
					if e[0] != "milex": out.append({"m": e[0], "shift": -float(e[1]) * got * 0.8, "for": months, "lag": int(e[2]) if e.size() > 2 else 1})
			if f["by"] == "tax": out.append({"m": "approval", "shift": float(thing(sim, f.get("what", "")).get("liked", -0.3)) * minf(1.0, got / 0.4) * 2.0, "for": months})
	var s := sides(sim, acts)
	var mood := 0.0
	for g: Array in s["for"]: mood += float(g[1])
	for g: Array in s["against"]: mood -= float(g[1]) * 1.25   # a loss weighs more than a gain
	var longest: int = acts.map(func(a: Dictionary) -> int: return int(a.get("months", 0)) if int(a.get("months", 0)) > 0 else LONG).max() if not acts.is_empty() else 30
	if absf(mood) > 0.02: out.append({"m": "approval", "shift": clampf(mood * 2.4, -10.0, 5.5), "for": longest if acts.any(func(a: Dictionary) -> bool: return not a["do"] in ["talk", "force", "speak", "probe", "wait"]) else 12})
	return _joined(out)


static func _by_subject(sim: Sim, a: Dictionary, b: float, months: int, now: Dictionary) -> Array:
	var t := thing(sim, a.get("what", ""))
	var k := 0.0
	var list: Array = []
	match String(a["do"]):
		"pay", "spend", "save":
			list = t.get("spend", [])
			k = b * (urgency(sim, t.get("problem", ""), now) if b > 0.0 else 1.0)
			if list.is_empty() and a["do"] == "pay": list = [["approval", 3.0], ["stability", 0.6]]
		"ban": list = t.get("ban", []); k = 1.0 if not a.get("part", false) else 0.5
		"allow": list = t.get("ban", []); k = -0.5
		"require", "cap": list = [["growth", -0.12], ["freedom", -0.4]]; k = 1.0
		"tax", "untax": return [{"m": "approval", "shift": float(t.get("liked", -0.3)) * (1.0 if a["do"] == "tax" else -1.0) * clampf(absf(b) / 0.4, 0.1, 1.5) * 2.2, "for": months}, {"m": "inflation", "shift": -b * 0.35, "for": 18}]
		"own": list = [["growth", -0.2], ["stability", 0.5]]; k = 1.0
		"sell": list = [["growth", 0.15], ["approval", -1.5]]; k = 1.0
		"talk": list = [["stability", 1.5]]; k = 1.0
		"force": list = [["stability", 2.0], ["freedom", -2.0], ["approval", -1.0]]; k = 1.0
		"speak": list = [["approval", 0.8]]; k = 1.0
		"probe": list = [["integrity", 1.2], ["approval", 0.6]]; k = 1.0
	var out := list.map(func(e: Array) -> Dictionary: return {"m": e[0], "shift": float(e[1]) * k, "for": months if not a["do"] in ["talk", "force", "speak", "probe"] else 12, "lag": int(e[2]) if e.size() > 2 else 1})
	for area: String in AREAS:
		if AREAS[area][1] == t.get("problem", "-"): return here(sim, out, AREAS[area][2])
	return here(sim, out, "general")


## The sizes as they are in this country. What little freedom or honesty there is can only be lost once.
static func here(sim: Sim, list: Array, channel: String) -> Array:
	if not sim.content.has("impact"): return list
	return SimImpact.fit(sim, list, sim.content["impact"]["channels"].get(channel, {})).map(func(e: Dictionary) -> Dictionary:
		if e["m"] in ["freedom", "integrity"] and float(e["shift"]) < 0.0: return e.merged({"shift": float(e["shift"]) * clampf(float(sim.me()[e["m"]]) / 60.0, 0.1, 1.2)}, true)
		return e)


static func _joined(list: Array) -> Array:
	var out := []
	for e: Dictionary in list:
		if absf(float(e["shift"])) < 0.002: continue
		var same := out.filter(func(o: Dictionary) -> bool: return o["m"] == e["m"] and o["for"] == e["for"] and absi(int(o.get("lag", 0)) - int(e.get("lag", 0))) <= 1)
		if same.is_empty(): out.append(e.duplicate())
		else: same[0]["shift"] = float(same[0]["shift"]) + float(e["shift"])
	return out.filter(func(e: Dictionary) -> bool: return absf(float(e["shift"])) >= 0.002)


## How the legislature sees it: whom it costs, what it takes from freedom and honesty, and money nobody has found.
static func chance(sim: Sim, acts: Array) -> float:
	if acts.all(func(a: Dictionary) -> bool: return a["do"] in ["talk", "speak", "wait", "probe", "force"]): return 1.0
	var s := sides(sim, acts)
	var v := 0.04
	for g: Array in s["against"]: v += float(g[1]) * 0.3
	for g: Array in s["for"]: v -= float(g[1]) * 0.14
	for a: Dictionary in acts:
		for area: String in sense(sim, a).get("worse", []): v += {"freedom": 0.1, "honesty": 0.1, "order": 0.05}.get(area, 0.02)
	v += float(cost(sim, acts)["short"]) * 0.15
	return sim.passing(clampf(v, -0.1, 0.75))


static func area(acts: Array, sim: Sim) -> String:
	var t: String = acts[0].get("what", "")
	if t in ["army", "borders", "cyber", "police", "guns", "crime"]: return "security"
	if t in ["courts", "corruption", "lobbying", "elections", "press", "protests", "public_offices", "prisons"]: return "state"
	if t in ["factories", "small_trade", "banking", "profits", "high_pay", "tourism", "farming", "mining", "oil", "coal", "tech", "roads", "electricity", "fuel", "cars"]: return "economy"
	return "economy" if t == "" and group(sim, acts[0].get("who", "")).is_empty() else "society"


# --- In force ------------------------------------------------------------------------------

static func why_not(sim: Sim, p: Dictionary) -> String:
	var c := check(sim, p["acts"])
	if c["barred"] != "": return c["barred"]
	if not (c["gaps"] as Array).is_empty(): return c["gaps"][0]["why"]
	if p.get("way", "") == "end": return "" if not law(sim, p["id"]).is_empty() else "This law is no longer in force."
	if all(sim).size() >= MOST and p.get("of", "") == "": return "You have twelve laws of your own in force. End one first."
	if all(sim).any(func(l: Dictionary) -> bool: return l["title"] == p["title"] and l["id"] != p.get("of", "")): return "This is already in force."
	if SimEconomy.unaffordable(sim, sim.s["player"], effects(sim, p["acts"])): return "The rescue allows no new spending before the money for it is found."
	return ""


static func resolve(sim: Sim, p: Dictionary) -> void:
	if p.get("way", "") == "end":
		sim._outcome("End of “%s”" % p["title"], "The law is repealed. What it has done so far does not vanish at once.", "done")
		end(sim, p["id"], true)
		return
	var title: String = p["title"]
	if sim.rng.randf() >= chance(sim, p["acts"]):
		var s := sides(sim, p["acts"])
		sim._outcome(title, "The legislature rejected your law.%s" % ("" if (s["against"] as Array).is_empty() else " The loudest objection came from %s." % group(sim, s["against"][0][0])["name"]), "failed")
		SimEffects.bump(sim, sim.s["player"], "approval", -1.2, "Defeat in the legislature")
		return
	if p.get("of", "") != "": end(sim, p["of"], false)   # an older form of the same law gives way
	enact(sim, p, SimCabinet.deliver(sim, area(p["acts"], sim)))
	var c := cost(sim, p["acts"])
	sim._outcome(title, "“%s” Now in force.%s" % [p["words"], " The money found for it covers %s of the cost." % SimText.percent(float(c["in"]) / maxf(0.001, float(c["out"])) * 100.0) if float(c["short"]) > 0.02 else ""], "done")
	SimCabinet.judge(sim, effects(sim, p["acts"]))


static func enact(sim: Sim, p: Dictionary, f: float) -> void:
	if not sim.s.has("made"): sim.s["made"] = []
	var n := (sim.s["mods"] as Array).size()
	SimEffects.apply(sim, SimCabinet.carried_out(effects(sim, p["acts"]), f), sim.s["player"], {}, p["title"])
	if p.has("more"): SimEffects.apply(sim, p["more"], sim.s["player"], sim.desk_item(p.get("event", "")).get("vars", {}), p["title"])
	for i in range(n, (sim.s["mods"] as Array).size()): sim.s["mods"][i]["law"] = p["id"]
	var now := SimNeeds.survey(sim)
	for a: Dictionary in p["acts"]:
		for x: String in sense(sim, a).get("better", []):
			if AREAS.has(x) and now.has(AREAS[x][1]): SimLife._work(sim, SimLife.of(sim)["push"], {"for": [AREAS[x][1]]}, [], FELT.get(sense(sim, a).get("felt", ""), 0.5) * 0.8)
	var months := 0
	for a: Dictionary in p["acts"]: months = maxi(months, int(a.get("months", 0)) if int(a.get("months", 0)) > 0 else LONG * 10)
	if p["acts"].any(func(a: Dictionary) -> bool: return not a["do"] in ["talk", "force", "speak", "probe", "wait"]):
		sim.s["made"].append({"id": p["id"], "title": p["title"], "acts": p["acts"], "words": p["words"], "since": int(sim.s["month"]), "until": int(sim.s["month"]) + months, "told": []})


## A law ends. Those it was for remember it, if the player took it from them.
static func end(sim: Sim, id: String, felt: bool) -> void:
	var l := law(sim, id)
	if l.is_empty(): return
	sim.s["made"].erase(l)
	sim.s["mods"] = (sim.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m.get("law", "") != id)
	if not felt: return
	var mood := 0.0
	var s := sides(sim, l["acts"])
	for g: Array in s["for"]: mood -= float(g[1])
	for g: Array in s["against"]: mood += float(g[1]) * 0.6
	SimEffects.bump(sim, sim.s["player"], "approval", clampf(mood * 2.5, -6.0, 3.0), "End of “%s”" % l["title"])


## Random numbers of its own, so that nothing here shifts what else happens in a game.
static func own_dice(sim: Sim, what: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d %s" % [sim.s["seed"], int(sim.s["month"]), what])
	return r


## Once a month: laws run out, and what they set off comes back to the desk.
static func step(sim: Sim) -> void:
	for l: Dictionary in all(sim).duplicate():
		if int(l["until"]) <= int(sim.s["month"]):
			sim._outcome(l["title"], "The law has run out, as it was written.", "done")
			end(sim, l["id"], true)
	if int(sim.s["cool"].get("made", -1)) > int(sim.s["month"]): return
	var list := echoes(sim)
	var dice := own_dice(sim, "made")
	if list.is_empty() or dice.randf() > 0.25: return
	var x: Dictionary = list[dice.randi() % mini(3, list.size())]
	sim.s["cool"]["made"] = int(sim.s["month"]) + 4
	law(sim, x["law"])["told"].append(x["id"])
	sim.s["queue"].append({"id": x["id"], "at": int(sim.s["month"]) + 1, "vars": {"law": x["law"], "law_title": x["title"], "group": x["who"], "motive": x["why"]}})


## What could come of the laws in force, likeliest first: [{id, title, law, who, why, weight}, ...]. Each happens once to a law.
static func echoes(sim: Sim) -> Array:
	var out := []
	for l: Dictionary in all(sim):
		var age := int(sim.s["month"]) - int(l["since"])
		if age < 5: continue
		var s := sides(sim, l["acts"])
		var c := cost(sim, l["acts"])
		var add := func(id: String, who: String, why: String, weight: float) -> void:
			if sim.content["events"].has(id) and not id in l["told"]: out.append({"id": id, "title": l["title"], "law": l["id"], "who": who, "why": why, "weight": weight})
		if not (s["against"] as Array).is_empty() and float(s["against"][0][1]) > 0.12: add.call("law_protest", group(sim, s["against"][0][0])["name"], "Your law has cost them for %d months." % age, float(s["against"][0][1]))
		if not (s["for"] as Array).is_empty() and float(s["for"][0][1]) > 0.12 and float(c["out"]) > 0.01: add.call("law_more", group(sim, s["for"][0][0])["name"], "Your law works for them, and prices have moved on.", float(s["for"][0][1]) * 0.7)
		if float(c["out"]) > 0.15 and age >= 9: add.call("law_costly", "", "More people make use of it than the ministry had counted on.", float(c["out"]) * 0.5)
		if age >= 12 and l["acts"].any(func(a: Dictionary) -> bool: return a.get("fund", {}).get("by", "") == "tax"): add.call("law_dry", "", "Those who pay for it have begun to avoid the tax.", 0.3)
		if age >= 18 and not (s["for"] as Array).is_empty() and (s["against"] as Array).is_empty(): add.call("law_copied", "", "It is talked about abroad.", 0.2)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["weight"] > y["weight"])
	return out


## What an answer to such an event does to the law: end, grow, trim or gone (the money found for it is gone).
static func amend(sim: Sim, id: String, how: String) -> void:
	var l := law(sim, id)
	if l.is_empty(): return
	if how == "end":
		end(sim, id, true)
		return
	var acts: Array = (l["acts"] as Array).duplicate(true)
	for a: Dictionary in acts:
		if how == "gone": a.erase("fund")
		else: for k: String in ["sum", "size"]:
			if a.has(k) or k == "size": a[k] = float(a.get(k, 1.0)) * (1.25 if how == "grow" else 0.75)
	end(sim, id, false)
	enact(sim, l.merged({"acts": acts}, true), 1.0)
	law(sim, id)["told"] = l["told"]
	law(sim, id)["since"] = l["since"]
	law(sim, id)["until"] = l["until"]


## How far an answer in the player's own words settles a matter, from 0 to 1. `who` and `what` are what the matter is about.
static func settles(sim: Sim, acts: Array, who: String, what: String) -> Dictionary:
	var best := 0.0
	var why := "It does not touch what this is about."
	for a: Dictionary in acts:
		var x := sense(sim, a)
		var v := 0.0
		if who != "" and (a.get("who", "") == who or who in x.get("for", [])): v = 0.7
		if what != "" and (a.get("what", "") == what or a.get("fund", {}).get("what", "") == what): v = maxf(v, 0.6) + 0.2
		if who != "" and who in x.get("against", []): v *= 0.3
		if a["do"] == "talk": v = maxf(v, 0.45)
		if a["do"] == "force": v = maxf(v, 0.35)
		if v > best:
			best = v
			why = "It gives them part of what they want." if v < 0.75 else "It goes to the heart of the matter."
	return {"settles": clampf(best, 0.0, 1.0), "why": why}


## What is left of a matter after an answer that settles it only in part: some of what would happen if nobody answered.
static func aftermath(_sim: Sim, ev: Dictionary, settled: float) -> Array:
	var out := []
	for e: Dictionary in (ev.get("ignored", {}) as Dictionary).get("effects", []):
		var x := e.duplicate()
		for k: String in ["now", "shift", "rel"]:
			if x.has(k) and (x[k] is float or x[k] is int): x[k] = float(x[k]) * (1.0 - settled)
		if settled < 0.8 or not (x.has("now") or x.has("shift") or x.has("rel")) and settled < 0.3: out.append(x)
	if settled >= 0.3: out.append({"m": "approval", "now": settled * 1.2})
	return out
