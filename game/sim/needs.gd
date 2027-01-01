class_name SimNeeds
extends RefCounted
## Whether a decision fits the country. A decision can improve a figure and still be beside the point: talks with armed groups make no sense
## where nobody fights. So every decision names the problems it is an answer to (data/content/needs.json), and every problem the signs it is
## known by. From them follows, for the country as it stands this month:
##   yes      the problem exists: the decision fits, the more so the worse it is
##   no       the signs are known and say there is no such problem
##   unknown  nobody publishes the signs: neither assumed nor ruled out, and said so
## What the player wants counts as well: who asks for lower prices has made prices the problem.
## The thresholds are this game's own judgement. Static functions over a Sim.

const SEEN := 0.1         ## from here on a problem counts as one
const GRAVE := 0.6        ## what emergency powers and the like would need
const SORE := 0.5         ## a problem this bad is not made worse for the sake of something else
const ANSWERS := 0.15     ## a decision meant for one thing only needs at least this much of it
const WANTED := 0.5       ## how much a problem weighs because the player asked about it
## Words for the signs that are figures of the game.
const SIGNS := {"overinflation": ["Inflation", "inflation", "%"], "balance": ["Budget balance", "balance", "% of GDP"], "debt": ["Public debt", "debt", "% of GDP"], "slump": ["Growth", "growth", "%"], "trend": ["Usual growth", "", "%"], "unemployment": ["Unemployment", "unemployment", "%"],
	"stability": ["Stability", "stability", " of 100"], "integrity": ["Integrity", "integrity", " of 100"], "freedom": ["Freedom", "freedom", " of 100"]}


static func problem(sim: Sim, id: String) -> Dictionary:
	return sim.content["needs"]["problems"][id]


static func spec(sim: Sim, kind: String, id: String, way := "up") -> Dictionary:
	var x: Dictionary = (sim.content.get("needs", {}) as Dictionary).get("fits", {}).get(kind, {}).get(id, {})
	return x if kind in ["policy", "project"] else x.get(way, {})


## The problems a decision makes worse: those its opposite is an answer to.
static func hurts(sim: Sim, kind: String, id: String, way := "up") -> Array:
	if kind in ["policy", "project"]: return spec(sim, kind, id).get("hurts", [])
	var own: Array = spec(sim, kind, id, way).get("for", [])   # talks and a campaign are both answers to the same problem
	return (spec(sim, kind, id, "down" if way == "up" else "up").get("for", []) as Array).filter(func(p: String) -> bool: return not p in own)


static func way_of(p: Dictionary) -> String:
	return "down" if p.get("way", "up") == "down" or int(p.get("by", 1)) < 0 else "up"


## A sign as a number, or null where nobody publishes it.
static func sign_of(sim: Sim, k: String) -> Variant:
	if k == "threat": return _threat(sim)
	if k == "trend": return float(sim.s["b"][sim.s["player"]]["growth"])
	if sim.content["needs"]["life"].has(k): return SimLife.value(sim, k)
	return sim.value(k, sim.s["player"])


static func _threat(sim: Sim) -> float:
	if not sim.at_war(sim.s["player"]).is_empty(): return 1.0
	var top := 0.0
	for d: Array in SimCouncil.dangers(sim): top = maxf(top, clampf((-float(d[2]) - 20.0) / 60.0, 0.0, 1.0) * clampf(float(d[1]), 0.0, 1.5) * (0.4 if d[3] else 1.0))
	return top


## Every problem as it stands: {id: [how bad from 0 to 1, or -1 if unknown; the sign that shows it most]}.
static func survey(sim: Sim) -> Dictionary:
	var out := {}
	if not sim.content.has("needs"): return out
	for id: String in sim.content["needs"]["problems"]:
		var bad := -1.0
		var by := ""
		for w: Array in problem(sim, id)["when"]:
			var v: Variant = sign_of(sim, w[0])
			if v == null: continue
			var x := clampf((float(v) - float(w[1])) / (float(w[2]) - float(w[1])), 0.0, 1.0)
			if x > bad:
				bad = x
				by = w[0]
		out[id] = [bad, by]
	return out


## The problems behind what is wanted: {figure: weight} or ids of problems.
static func wanted(sim: Sim, aims: Dictionary) -> Dictionary:
	var out := {}
	if not sim.content.has("needs"): return out
	for id: String in sim.content["needs"]["problems"]:
		if aims.has(id) or (problem(sim, id).get("m", []) as Array).any(func(m: String) -> bool: return float(aims.get(m, 0.0)) > 0.0): out[id] = true
	return out


## What the player is after without saying so: open goals and promises.
static func intent(sim: Sim) -> Dictionary:
	var aims := {}
	for g: Dictionary in SimPolitics.open_goals(sim): aims[g["m"]] = 1.0
	for q: Dictionary in sim.s.get("pledges", []): aims[q["m"]] = 1.0
	return wanted(sim, aims)


## {f: how well it fits from 0 to 1, state: yes, no, unknown or general, why: the problem it answers best, sore: what it would make worse, out: whether nobody should bring it up unasked}
static func fit(sim: Sim, p: Dictionary, now: Dictionary, want := {}) -> Dictionary:
	var kind := String(p["kind"])
	var way := way_of(p)
	var x := spec(sim, kind, p["id"], way)
	var out := {"f": 0.5, "state": "general", "why": "", "sore": "", "out": false}
	if now.is_empty() or not kind in ["lever", "policy", "own", "project"]: return out
	var top := -1.0
	var figure := false     # one of the nine figures: weighed by the model itself, so never ruled out
	for id: String in x.get("for", []):
		var bad := float(now[id][0])
		if want.has(id): bad = maxf(bad, WANTED)
		figure = figure or problem(sim, id).has("m")
		if bad > top or out["why"] == "":
			top = bad
			out["why"] = id
	if not (x.get("for", []) as Array).is_empty():
		out["state"] = "unknown" if top < 0.0 else ("yes" if top >= SEEN else "no")
		if out["state"] == "no" and (x["for"] as Array).any(func(id: String) -> bool: return float(now[id][0]) < 0.0): out["state"] = "unknown"
		out["f"] = {"unknown": 0.45, "no": 0.25, "yes": 0.6 + 0.4 * minf(1.0, top * 1.5)}[out["state"]]
	if x.get("grave", false): out["out"] = top < GRAVE
	elif x.get("only", false): out["out"] = top < ANSWERS
	elif out["state"] == "no" and not figure: out["out"] = true
	for id: String in hurts(sim, kind, p["id"], way):
		var bad := float(now[id][0])
		if problem(sim, id).has("m") or bad < SEEN or id in x.get("for", []): continue
		if out["sore"] == "" or bad > float(now[out["sore"]][0]): out["sore"] = id
	if out["sore"] != "":
		var bad := float(now[out["sore"]][0])
		out["f"] = float(out["f"]) * (1.0 - 0.8 * bad)
		if bad >= SORE: out["out"] = true
	if kind == "own" and way == "up" and SimLife.has(sim, p["id"]) == "yes": out["out"] = true   # the country has it
	return out


## Whether a decision is meant for one of these problems.
static func answers(sim: Sim, p: Dictionary, problems: Array) -> bool:
	return (spec(sim, p["kind"], p["id"], way_of(p)).get("for", []) as Array).any(func(id: String) -> bool: return id in problems)


## The same figures read as a sentence: "Homicides per 100,000 people: 24.4".
static func evidence(sim: Sim, id: String, now: Dictionary) -> String:
	var k: String = now[id][1]
	if k == "": return ""
	if sim.content["needs"]["life"].has(k): return SimLife.line(sim, k)
	if k == "income": return "Income per person: $%s" % SimText.number(sim.value("income", sim.s["player"]), 0)
	if k == "energy": return "Energy %s: %s%% of GDP" % ["imports" if sim.value("energy", sim.s["player"]) < 0.0 else "exports", SimText.number(absf(sim.value("energy", sim.s["player"])), 1)]
	if k == "threat":
		var foes := sim.at_war(sim.s["player"])
		if not foes.is_empty(): return "Your country is at war with %s" % sim.country_name(foes[0])
		var d := SimCouncil.dangers(sim)
		return "No neighbour is hostile enough to attack" if d.is_empty() else "Relations with %s stand at %d, and its forces are %s times yours" % [sim.country_name(d[0][0]), roundi(float(d[0][2])), SimText.number(float(d[0][1]), 1)]
	var s: Array = SIGNS[k]
	return "%s: %s%s" % [s[0], SimText.number(float(sign_of(sim, k)) if s[1] == "" else float(sim.me()[s[1]]), 1), s[2]]


## The worst of the known problems, worst first: [[id, how bad], ...].
static func worst(now: Dictionary, count := 3) -> Array:
	var out := now.keys().filter(func(id: String) -> bool: return float(now[id][0]) >= 0.3).map(func(id: String) -> Array: return [id, float(now[id][0])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out.slice(0, count)


## The problem a text names, or "". Figures of the game are left to the figures.
static func named(sim: Sim, text: String) -> String:
	var best := ""
	var size := 0
	for id: String in sim.content["needs"]["problems"]:
		for w: String in problem(sim, id).get("words", []):
			if w.length() > size and (" " + text + " ").contains(" " + w + " "):
				best = id
				size = w.length()
	return best
