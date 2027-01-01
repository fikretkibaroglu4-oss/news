class_name SimReason
extends RefCounted
## Thinks a question through by trying it out. A copy of the country model, without dice, elections or foreign affairs, plays the coming
## months with and without a set of decisions; the difference is what the decisions do, knock-on effects included.
## On top of it: a search for the best set of up to three decisions for what is wanted, within what must not be harmed, and an account of
## what each of them contributes. The same game always gives the same answer.
## The numbers are the model's expectation. What the dice can add is the forecast's business (SimForecast).

const MONTHS := 12
const FIRST := 26         ## choices looked at in full
const KEPT := 5           ## plans carried to the next step of the search
const MISFIT := 0.3        ## what a decision that fits badly has to bring beyond one that fits fully
const SIZE := 3           ## decisions in one plan: what a month allows
## A change people would call one step. Lets different figures be weighed against each other.
const UNIT := {"growth": 0.6, "inflation": 1.5, "unemployment": 1.0, "balance": 1.0, "debt": 3.0, "approval": 4.0, "stability": 5.0, "integrity": 5.0, "freedom": 5.0, "milex": 0.5}
const FADES := {"oil": 0.9, "demand": 0.93, "tension": 0.95}   ## how shocks abroad pass, as in SimWorld
const SHOWN := ["approval", "growth", "inflation", "unemployment", "balance", "debt", "stability", "integrity", "freedom"]

var _g: Sim
var _pid := ""
var _c := {}
var _b := {}
var _mods := []
var _need := {}
var _was := {}
var _base := []          ## the months ahead without any decision: [{figure: value}, ...]
var months := MONTHS


func _init(sim: Sim, ahead := MONTHS) -> void:
	months = clampi(ahead, 3, 84)
	_need = SimCouncil.needs(sim)
	_need["freedom"] = 1.0
	_need["integrity"] = 1.0
	_g = Sim.new(sim.data, sim.content)
	_pid = sim.s["player"]
	_g.s = sim.snapshot()
	_g.s.erase("rng")
	_c = (_g.s["c"][_pid] as Dictionary).duplicate()
	_b = (_g.s["b"][_pid] as Dictionary).duplicate()
	_mods = (_g.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m["c"] == _pid)
	_was = {"month": _g.s["month"], "office": _g.s["office"], "flags": _g.s["flags"], "world": _g.s["world"]}
	# Each decision already in the plan belongs to what is expected anyway.
	var given := []
	for p: Dictionary in sim.s["chosen"]: given.append(_sure(timed(sim, {"p": p, "effects": SimMemory.effects_of(sim, p)}), chance_of(sim, p)))
	_base = _play(given)
	_given = given


var _given := []


static func chance_of(sim: Sim, p: Dictionary) -> float:
	match String(p["kind"]):
		"lever": return SimLevers.chance(sim, p["id"])
		"policy": return sim.pass_chance(p["id"])
		"own": return SimOwn.chance(sim, p)
		"made": return SimMade.chance(sim, p["acts"]) if p.get("way", "") != "end" else 1.0   # player-written
		"event":
			var e := sim.desk_item(p["id"])
			return 1.0 if e.is_empty() else float(sim.content["events"][e["id"]]["options"][int(p["option"])].get("chance", 1.0))
	return 1.0


## The effects of a choice in the order they come: a project costs money from the first month and gives nothing until it stands.
static func timed(sim: Sim, x: Dictionary) -> Array:
	if not x.has("p") or x["p"]["kind"] != "project": return x["effects"]
	var d := SimProjects.spec(sim, x["p"]["id"])
	var wait := int(d["months"])
	var out := [{"m": "balance", "shift": -float(d["bill"]), "for": wait}]
	for e: Dictionary in d["effects"]:
		if e.has("shift"): out.append(e.merged({"lag": int(e.get("lag", 0)) + wait}, true))
	return out


## Effects at home as they are expected: what has a chance counts for that share.
static func _sure(effects: Array, chance: float) -> Array:
	var out := []
	for e: Dictionary in effects:
		if not e.has("m") or e.get("to", "") == "other": continue
		var k := chance * float(e.get("p", 1.0))
		var x := e.duplicate()
		x.erase("p")
		x.erase("size")
		if x.has("now"): x["now"] = float(x["now"]) * k
		if x.has("shift"): x["shift"] = float(x["shift"]) * k
		out.append(x)
	return out


## The country's figures month by month with a list of decisions taken now.
func _play(list: Array) -> Array:
	_g.s["c"][_pid] = _c.duplicate()
	_g.s["b"][_pid] = _b.duplicate()
	_g.s["mods"] = _mods.map(func(m: Dictionary) -> Dictionary: return m.duplicate())
	_g.s["month"] = _was["month"]
	_g.s["office"] = _was["office"]
	_g.s["flags"] = (_was["flags"] as Dictionary).duplicate()
	_g.s["world"] = (_was["world"] as Dictionary).duplicate()
	_g.s["report"] = {"causes": {}}
	_g.rng.seed = 1
	for effects: Array in list: SimEffects.apply(_g, effects, _pid, {}, "x")
	var out := []
	for i in months:
		SimEffects.index_mods(_g)
		_g.calm = true
		SimEconomy.step(_g, _pid)
		SimEffects.age_mods(_g)
		for w: String in FADES: _g.s["world"][w] = float(_g.s["world"][w]) * float(FADES[w])
		_g.s["month"] = int(_g.s["month"]) + 1
		_g.s["office"] = int(_g.s["office"]) + 1
		out.append((_g.s["c"][_pid] as Dictionary).duplicate())
	return out


## What decisions change, against not taking them: {figure: [at the end, on average over the months]}.
func difference(list: Array) -> Dictionary:
	var with := _play(_given + list)
	var out := {}
	for m: String in UNIT:
		var mean := 0.0
		for i in months: mean += float(with[i][m]) - float(_base[i][m])
		out[m] = [float(with[-1][m]) - float(_base[-1][m]), mean / months]
	return out


## {figure: [now, at the end if nothing else is decided]}
func baseline() -> Dictionary:
	var out := {}
	for m: String in UNIT: out[m] = [float(_c[m]), float(_base[-1][m])]
	return out


## How well a set of changes serves `aims` {figure: weight}. `keep` must not suffer: losses there count four times beyond a small one.
## `limits` {figure: [sign, value]}: once the target is reached, more of it is worth little.
func score(d: Dictionary, aims: Dictionary, keep: Array, limits := {}) -> float:
	var v := 0.0
	for m: String in UNIT:
		var better := float(Sim.BETTER.get(m, 1)) if m != "milex" else 0.0
		var got := (float(d[m][0]) * 0.6 + float(d[m][1]) * 0.4) * better / float(UNIT[m])
		if aims.has(m):
			var gain := got * float(aims[m]) * (1.0 if float(aims[m]) > 0.0 or better != 0.0 else 0.0)
			if limits.has(m):
				var short := (float(limits[m][1]) - float(_base[-1][m])) * better / float(UNIT[m])
				if short > 0.0 and got > short: gain = (short + (got - short) * 0.15) * float(aims[m])
			v += gain
		elif m in keep: v += minf(got + 0.15, 0.0) * 4.0 + clampf(got, 0.0, 1.0) * 0.1
		else: v += got * (0.1 + 0.35 * float(_need.get(m, 0.3)) if got < 0.0 else 0.08)   # nothing is free, least of all what the country needs
	# A plan that lenders would not finance is no plan.
	var room := float(_base[-1]["balance"]) + float(d["balance"][0]) - SimEconomy.lending_limit(_g, _pid)
	return v + minf(room - 1.0, 0.0) * 1.5


## The best plan: {steps: [{...choice, part: {figure: what it adds}}, ...], total: {figure: [end, mean]}, score, base}. Empty steps if nothing helps.
## Only what fits the country is considered (SimNeeds), and what fits less has to bring more. `problems` narrows it to answers to those.
func plan(sim: Sim, aims: Dictionary, keep := [], limits := {}, avoid := [], most := SIZE, problems := []) -> Dictionary:
	var want := SimNeeds.wanted(sim, aims.merged(limits))
	for id: String in problems: want[id] = true
	var all := SimCouncil.fitting(sim, want).filter(func(x: Dictionary) -> bool: return not _barred(x, avoid) and (problems.is_empty() or SimNeeds.answers(sim, x["p"], problems)))
	# A quick look picks who is tried out: those that serve the aim, and those that make up for what it costs.
	var side := {}
	for m: String in keep + ["balance", "approval"]: side[m] = 1.0
	for x: Dictionary in all:
		x["quick"] = (SimCouncil.worth(x["effects"], aims) + 0.25 * SimCouncil.worth(x["effects"], side)) * float(x["chance"])
		x["cure"] = SimCouncil.worth(x["effects"], side) * float(x["chance"])
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["quick"] > b["quick"])
	var tried := all.slice(0, FIRST)
	var rest := all.slice(FIRST)
	for x: Dictionary in rest: x["cure"] = float(x["cure"]) + 0.3 * float(x["quick"])
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cure"] > b["cure"])
	tried.append_array(rest.slice(0, FIRST / 3))
	tried = tried.filter(func(x: Dictionary) -> bool: return sim.why_not(x["p"]) == "")
	for x: Dictionary in tried: x["sure"] = _sure(timed(sim, x), float(x["chance"]))
	var best := {"steps": [], "total": difference([]), "score": 0.05}
	var near := []
	var open := [best.merged({"score": 0.0}, true)]
	for n in mini(most, sim.decisions_left()):
		var next := []
		var seen := {}
		for o: Dictionary in open:
			for x: Dictionary in tried:
				if (o["steps"] as Array).any(func(y: Dictionary) -> bool: return y["title"] == x["title"] or (y["p"]["id"] == x["p"]["id"])): continue
				var steps: Array = o["steps"] + [x]
				var names: Array = steps.map(func(y: Dictionary) -> String: return y["title"])
				names.sort()
				var key := "|".join(names)
				if seen.has(key): continue
				seen[key] = true
				var d := difference(steps.map(func(y: Dictionary) -> Array: return y["sure"]))
				next.append({"steps": steps, "total": d, "score": score(d, aims, keep, limits) - steps.reduce(func(sum: float, y: Dictionary) -> float: return sum + 0.12 + MISFIT * (1.0 - float(y["fit"]["f"])), 0.0), "hope": score(d, aims, [], limits) if not keep.is_empty() else 0.0})
		next.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
		if next.is_empty(): break
		if n == 0:   # what comes closest, should nothing be worth its price
			near = next.filter(func(o: Dictionary) -> bool: return aims.keys().any(func(m: String) -> bool: return float(o["total"][m][0]) * float(Sim.BETTER.get(m, 1)) * float(aims[m]) >= 0.1 * float(UNIT[m]))).slice(0, 2)
		open = next.slice(0, KEPT)
		if not keep.is_empty() and n < SIZE - 1:   # what serves the aim but breaks a condition may be made good by the next decision
			var bold := next.duplicate()
			bold.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["hope"] > b["hope"])
			for o: Dictionary in bold.slice(0, KEPT - 1):
				if not o in open: open.append(o)
		if float(open[0]["score"]) > float(best["score"]) + 0.03: best = open[0]   # one more decision has to be worth its place
		if n == 0: tried = next.slice(0, 16).map(func(o: Dictionary) -> Dictionary: return o["steps"][0]) + tried.filter(func(x: Dictionary) -> bool: return float(x["cure"]) > 1.0).slice(0, 8)
	# What each one adds: the plan without it, compared with the plan.
	for x: Dictionary in best["steps"]:
		var others: Array = (best["steps"] as Array).filter(func(y: Dictionary) -> bool: return y != x).map(func(y: Dictionary) -> Array: return y["sure"])
		var d := difference(others)
		var part := {}
		for m: String in UNIT: part[m] = float(best["total"][m][0]) - float(d[m][0])
		x["part"] = part
	best["base"] = baseline()
	best["near"] = near.map(func(o: Dictionary) -> Dictionary:
		var x: Dictionary = (o["steps"][0] as Dictionary).duplicate()
		x["part"] = {}
		for m: String in UNIT: x["part"][m] = float(o["total"][m][0])
		return x)
	return best


static func _barred(x: Dictionary, avoid: Array) -> bool:
	for a: String in avoid:
		if x["p"]["id"] == a or x["title"] == a or x["area"] == a: return true
		if a == "taxes" and x["p"]["id"] in TAXES and not (x["p"].get("way", "") == "down" or int(x["p"].get("by", 0)) < 0): return true
		if a == "cuts" and x["p"]["kind"] != "project" and _saves(x) and not x["p"]["id"] in TAXES: return true
		if a == "borrowing" and not _saves(x): return true
	return false


const TAXES := ["income_tax", "sales_tax", "business_tax", "wealth_tax", "taxes", "carbon_tax", "tariffs"]


static func _saves(x: Dictionary) -> bool:
	return SimDelegation.cost(x["effects"]) < -0.02


## What the country needs, with the rule of law counted as more than a means.
static func weights(sim: Sim) -> Dictionary:
	var w := SimCouncil.needs(sim)
	w["freedom"] = maxf(float(w["freedom"]), 0.5)
	w["integrity"] = maxf(float(w["integrity"]), 0.4)
	return w


## The same decision, judged: {total, good: [[figure, change], ...], bad: [...], verdict, score}. Weighs it by what the country needs now.
func judge(sim: Sim, choices: Array) -> Dictionary:
	var d := difference(choices.map(func(x: Dictionary) -> Array: return _sure(timed(sim, x), 1.0)))
	var need := weights(sim)
	var sum := 0.0
	var good := []
	var bad := []
	for m: String in SHOWN:
		var got := float(d[m][0]) * 0.6 + float(d[m][1]) * 0.4
		var v := got * float(Sim.BETTER[m]) / float(UNIT[m])
		sum += v * float(need.get(m, 0.1))
		if absf(v) >= 0.12: (good if v > 0.0 else bad).append([m, float(d[m][0]), v])
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return {"total": d, "good": good, "bad": bad, "score": sum, "base": baseline()}
