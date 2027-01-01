class_name SimImpact
extends RefCounted
## How large a decision's effect is in this country. Each decision is written down once, as it works in a typical country. Here its
## size follows from who is exposed to it (many old people, few who pay income tax), from how well the state carries things out, and
## from how the economy stands. The table is data/content/impact.json; what each factor did can be told (`reasons`).
##
## The worked-out sizes replace the written ones in `sim.content`, so that every page, forecast and adviser sees the same. They are
## worked out again each month, because the country changes. `content["raw"]` keeps what was written.
## Static functions over a Sim: the state stays in one place, `sim.s`.

const LEAST := 0.2
const MOST := 2.6
const FACTOR := Vector2(0.35, 2.2)   ## how far one reason alone can go


## Whether `sim.content` fits the country and the month; if not, works it out anew.
static func localise(sim: Sim) -> void:
	var c: Dictionary = sim.content
	if not c.has("impact") or sim.calm: return
	var stamp := "%s %d %s" % [sim.s["player"], int(sim.s["month"]), sim.s["seed"]]
	if c.get("for", "") == stamp: return
	var raw: Dictionary = c.get("raw", {"levers": c["levers"], "policies": c["policies"], "measures": c["measures"], "projects": c["projects"]})
	var out := c.duplicate()
	out["raw"] = raw
	out["for"] = stamp
	var seen := {}
	for kind: String in ["levers", "policies", "measures", "projects"]:
		var list := {}
		for id: String in raw[kind]:
			var d: Dictionary = (raw[kind][id] as Dictionary).duplicate()
			var ch := channel(c, kind, id)
			if d.has("effects"): d["effects"] = fit(sim, d["effects"], ch, seen)
			for way: String in ["up", "down"]:
				if d.has(way): d[way] = (d[way] as Dictionary).merged({"effects": fit(sim, d[way]["effects"], ch, seen)}, true)
			list[id] = d
		out[kind] = list
	sim.content = out


static func channel(content: Dictionary, kind: String, id: String) -> Dictionary:
	return content["impact"]["channels"].get(content["impact"]["items"].get(kind, {}).get(id, "general"), {})


static func fit(sim: Sim, effects: Array, ch: Dictionary, seen := {}) -> Array:
	var slow := clampf(1.5 - 0.01 * capacity(sim, sim.s["player"]), 0.6, 1.5)
	return effects.map(func(e: Dictionary) -> Dictionary:
		if not e.has("m") or e.get("to", "") == "other": return e
		var v := float(e.get("shift", e.get("now", 0.0)))
		var f := factor(sim, e["m"], v, ch, seen)
		var out := e.duplicate()
		for k: String in ["now", "shift"]:
			if e.has(k): out[k] = snappedf(float(e[k]) * f, 0.001)
		if e.has("ramp"): out["ramp"] = maxi(2, roundi(float(e["ramp"]) * slow))   # a weak state takes longer
		return out)


static func factor(sim: Sim, m: String, v: float, ch: Dictionary, seen := {}) -> float:
	var f := 1.0
	for p: Array in parts(sim, m, v, ch, seen): f *= float(p[1])
	return clampf(f, LEAST, MOST)


## The reasons for the size of one effect: [[trait, factor], ...].
static func parts(sim: Sim, m: String, v: float, ch: Dictionary, seen := {}) -> Array:
	var out := []
	var rules: Dictionary = (ch.get(m, {}) as Dictionary).duplicate()
	# Two things hold for every decision: fast prices move further, and where many are out of work more can find some.
	if m == "inflation": rules["prices"] = 0.45
	if m == "unemployment" and not rules.has("jobless"): rules["jobless"] = 0.4
	for t: String in rules:
		var power := float(rules[t])
		var name_ := t
		if t == "good":   # what a state has to deliver; a cut is felt in full
			if float(Sim.BETTER.get(m, 1)) * v <= 0.0: continue
			name_ = "capacity"
		elif t == "take":
			if v <= 0.0: continue
			name_ = "capacity"
			power *= 0.4
		var got := fact(sim, name_, seen)
		if got.is_empty(): continue
		out.append([name_, clampf(pow(maxf(float(got["v"]), float(got["mid"]) * 0.02) / float(got["mid"]), power), FACTOR.x, FACTOR.y)])
	return out


## A fact about the player's country: {v, mid}, or {} if nobody knows it.
static func fact(sim: Sim, t: String, seen := {}) -> Dictionary:
	if seen.has(t): return seen[t]
	var spec: Dictionary = sim.content["impact"]["traits"][t]
	var pid: String = sim.s["player"]
	var from: PackedStringArray = String(spec["src"]).split(" ")
	var v: Variant = null
	match from[0]:
		"level": v = sim.data[pid].get("facts", {}).get("levels", {}).get(from[1], {}).get("v")
		"living":
			var row: Array = sim.content.get("circumstances", {}).get("countries", {}).get(pid, {}).get(from[1], [])
			if not row.is_empty(): v = row[0]
		"fact": v = sim.data[pid].get(from[1])
		"figure": v = clampf(float(sim.s["c"][pid][from[1]]), 0.5, 60.0)
		"capacity": v = capacity(sim, pid)
		"poor": v = lerpf(85.0, 8.0, riches(sim.value("income", pid)))
		"rooms": v = lerpf(95.0, 15.0, riches(sim.value("income", pid)))
	seen[t] = {} if v == null else {"v": float(v), "mid": float(spec["mid"])}
	return seen[t]


## 0 in the poorest countries, 1 in the richest, by income per person.
static func riches(income: float) -> float:
	return clampf((log(maxf(300.0, income)) - log(500.0)) / (log(90000.0) - log(500.0)), 0.0, 1.0)


## How much of what it decides a state gets done, 0 to 100: little corruption, order, and the means to act.
static func capacity(sim: Sim, id: String) -> float:
	var c: Dictionary = sim.s["c"][id]
	var take: Variant = sim.data[id].get("facts", {}).get("levels", {}).get("revenue", {}).get("v")
	return clampf(0.55 * float(c["integrity"]) + 0.2 * float(c["stability"]) + 0.25 * minf(100.0, 2.5 * (float(take) if take != null else 20.0)), 2.0, 98.0)


## Why a decision weighs more or less here than in a typical country, strongest first: [{title, text, more, by}, ...]. `by` is the factor.
static func reasons(sim: Sim, kind: String, id: String, effects: Array, most := 3) -> Array:
	if not sim.content.has("impact"): return []
	var ch := channel(sim.content, kind, id)
	var found := {}
	for e: Dictionary in effects:
		if not e.has("m") or e.get("to", "") == "other": continue
		for p: Array in parts(sim, e["m"], float(e.get("shift", e.get("now", 0.0))), ch):
			var k := "%s %s" % [p[0], float(p[1]) > 1.0]
			if absf(log(float(p[1]))) < 0.16: continue
			if not found.has(k): found[k] = {"trait": p[0], "by": float(p[1]), "on": []}
			if not e["m"] in found[k]["on"]: found[k]["on"].append(e["m"])
			if absf(log(float(p[1]))) > absf(log(float(found[k]["by"]))): found[k]["by"] = float(p[1])
	var out := []
	for k: String in found:
		var spec: Dictionary = sim.content["impact"]["traits"][found[k]["trait"]]
		var got := fact(sim, found[k]["trait"])
		var v := float(got["v"])
		var at := "%s%s, against %s in a typical country" % [_plain(v), spec["unit"], _plain(float(got["mid"]))]
		if String(spec["unit"]).begins_with(" on a scale"): at = "%d %s, a typical country %d" % [roundi(v), String(spec["unit"]).strip_edges(), roundi(float(got["mid"]))]
		out.append({"title": spec["high"] if v > float(got["mid"]) else spec["low"], "text": at, "by": found[k]["by"], "on": found[k]["on"]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(log(float(a["by"]))) > absf(log(float(b["by"]))))
	return out.slice(0, most)


static func _plain(v: float) -> String:
	return SimText.number(v, 0 if absf(v) >= 20.0 else (2 if absf(v) < 1.0 else 1))
