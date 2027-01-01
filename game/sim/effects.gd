class_name SimEffects
extends RefCounted
## Turns authored effects into state changes, and books every change under its cause.
## Static functions over a Sim: the state stays in one place, `sim.s`.


const SLOW := ["ramp", "fades", "via"]   ## how an influence comes and goes, and what it builds up: infrastructure, skills or state capacity


## How much of an influence is at work: some build up over `ramp` months, some are felt less and less over `fades` months.
static func at_work(mod: Dictionary) -> float:
	var age := float(mod.get("age", 0)) + 1.0
	return minf(1.0, age / float(mod["ramp"])) if mod.has("ramp") else maxf(0.0, 1.0 - (age - 1.0) / float(mod["fades"])) if mod.has("fades") else 1.0


## Third parties judge an act by how they feel about its target. Strong feelings only.
static func bystanders(sim: Sim, actor: String, target: String, weight: float, title: String) -> void:
	var moved := []
	for id: String in sim.data:
		if id == actor or id == target:
			continue
		var r := sim.rel(id, target)
		if absf(r) < 25.0:
			continue
		var d := weight * r / 100.0
		shift_rel(sim, actor, id, d)
		if absf(d) >= 2.0:
			moved.append([absf(d) * sqrt(float(sim.s["c"][id]["gdp"])), id, d])
	moved.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for row: Array in moved.slice(0, 2):
		SimWorld.report_news(sim, "%s %s." % [sim.country_name(row[1]), "welcomes the move" if float(row[2]) > 0.0 else "objects"], title, [row[1]], 2)


static func apply(sim: Sim, effects: Array, id: String, vars: Dictionary, cause: String) -> void:
	for e: Dictionary in effects:
		if e.has("p") and sim.rng.randf() >= float(e["p"]):
			continue
		var who: String = vars.get("other", "") if e.get("to", "") == "other" else id
		if who == "":
			continue
		var scale := size_of(sim, e, who, id if who != id else String(vars.get("other", id)))
		if e.has("m"):
			if e.has("now"):
				bump(sim, who, e["m"], float(e["now"]) * scale, cause)
			if e.has("shift"):
				var mod := {"c": who, "m": e["m"], "v": float(e["shift"]) * scale, "left": int(e.get("for", 12)), "lag": int(e.get("lag", 0)), "cause": cause}
				for k: String in SLOW:
					if e.has(k): mod[k] = e[k]
				sim.s["mods"].append(mod)
		elif e.has("rel"):
			shift_rel(sim, id, String(vars["other"]), float(e["rel"]))
		elif e.has("rel_foe"):
			if vars.has("foe"):
				shift_rel(sim, id, String(vars["foe"]), float(e["rel_foe"]))
		elif e.has("allies"):
			for o: String in sim.data:
				if o != id and sim.allied(id, o):
					shift_rel(sim, id, o, float(e["allies"]))
		elif e.has("bloc_rel"):
			for o: String in sim.data:
				if o != id and e["bloc_rel"] in sim.data[o]["blocs"]:
					shift_rel(sim, id, o, float(e["by"]))
		elif e.has("my_front"):
			for w: Dictionary in sim.s["wars"]:
				if w["a"] == id or w["b"] == id:
					w["front"] = float(w["front"]) + float(e["my_front"]) * (1.0 if w["a"] == id else -1.0)
		elif e.has("link"):
			sim.s["links"][String(e["link"]) + ":" + Sim.key(id, vars["other"])] = {"by": id if e.get("by", "me") == "me" else String(vars["other"]), "since": sim.s["month"]}
		elif e.has("unlink"):
			sim.s["links"].erase(String(e["unlink"]) + ":" + Sim.key(id, vars["other"]))
		elif e.has("flag"):
			sim.s["flags"][e["flag"]] = int(sim.s["month"]) + int(e.get("for", 1200))
		elif e.has("event"):
			sim.s["queue"].append({"id": e["event"], "at": int(sim.s["month"]) + sim.rng.randi_range(int(e["in"][0]), int(e["in"][1])), "vars": vars.duplicate()})
		elif e.has("world"):
			sim.s["world"][e["world"]] = clampf(float(sim.s["world"][e["world"]]) + float(e["by"]), -5.0, 5.0)
		elif e.has("partner_out"):
			SimParliament.walk_out(sim, id)
		elif e.has("war"):
			SimWorld.start_war(sim, id, vars["other"], cause)
		elif e.has("attacked"):   # they fired first, unless an ultimatum of yours brought it about
			if sim.s["flags"].has("provoked:" + String(vars["other"])): SimWorld.start_war(sim, id, vars["other"], cause)
			else: SimWorld.start_war(sim, vars["other"], id, cause)
		elif e.has("provoke"):
			sim.s["flags"]["provoked:" + String(vars["other"])] = int(sim.s["month"]) + 8
		elif e.has("menace"):
			SimWar.answer(sim, vars["other"], e["menace"])
		elif e.has("annex"):
			SimWar.take_land(sim, id, vars["other"])
		elif e.has("give_back"):
			SimWar.give_back(sim)
		elif e.has("loyalty"):
			var m := SimCabinet.at(sim, vars.get("post", "economy"))
			m["loyalty"] = clampf(float(m["loyalty"]) + float(e["loyalty"]), 0.0, 100.0)
		elif e.has("law"): SimMade.amend(sim, vars.get("law", ""), e["law"])   # player-written
		elif e.has("pact"): SimPact.enter(sim, vars["table"])   # player-written
		elif e.has("resign"):
			SimCabinet.resign(sim, vars.get("post", "economy"))
		elif e.has("rival"):
			SimRival.shift(sim, float(e["rival"]))
		elif e.has("project"):
			SimProjects.fix(sim, vars.get("project", ""), e["project"])
		elif e.has("legacy"):
			SimLegacy.award(sim, cause, int(e["legacy"]))
		elif e.has("peace"):
			SimWorld.end_war(sim, id, vars["other"], cause)
		elif e.has("mediate"):
			for foe: String in sim.at_war(vars["other"]):
				SimWorld.end_war(sim, vars["other"], foe, cause)
		elif e.has("front"):
			for w: Dictionary in sim.s["wars"]:
				if Sim.key(w["a"], w["b"]) == Sim.key(id, vars["other"]):
					w["front"] = float(w["front"]) + float(e["front"]) * (1.0 if w["a"] == id else -1.0)
		elif e.has("bystanders"):
			bystanders(sim, id, vars["other"], float(e["bystanders"]), cause)
		elif e.has("everyone"):
			for o: String in sim.data:
				if o != id:
					shift_rel(sim, id, o, float(e["everyone"]))
		else:
			push_error("Unknown effect %s" % e)


static func bump(sim: Sim, id: String, m: String, v: float, cause: String) -> void:
	var c: Dictionary = sim.s["c"][id]
	var old := float(c[m])
	if m == "gdp":
		c[m] = maxf(0.001, old * (1.0 + v / 100.0))
	elif m == "debt":
		c[m] = clampf(old + v, 0.0, 600.0)
	else:
		c[m] = clampf(old + v, Sim.METRICS[m][1], Sim.METRICS[m][2])
	book(sim, id, m, float(c[m]) - old, cause)


static func book(sim: Sim, id: String, m: String, v: float, cause: String) -> void:
	if id != sim.s["player"] or sim.calm or is_zero_approx(v):
		return
	var t: Dictionary = sim.s["report"]["causes"]
	if not t.has(m):
		t[m] = {}
	t[m][cause] = float(t[m].get(cause, 0.0)) + v


static func shift_rel(sim: Sim, a: String, b: String, v: float) -> void:
	var k := Sim.key(a, b)
	sim.s["rel"][k] = clampf(float(sim.s["rel"].get(k, 0.0)) + v, -120.0, 120.0)


## A lasting influence with one owner, such as a minister or a building site: each call replaces what that owner did before.
static func standing(sim: Sim, owner: String, cause: String, sums: Dictionary) -> void:
	sim.s["mods"] = (sim.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m.get("lever", "") != owner)
	for m: String in sums:
		if absf(float(sums[m])) > 0.001:
			sim.s["mods"].append({"c": sim.s["player"], "m": m, "v": float(sums[m]), "left": SimLevers.FOREVER, "lag": 0, "cause": cause, "lever": owner})


## Running measures by country, then metric, so the country model finds its own at once.
static func index_mods(sim: Sim) -> void:
	sim.mods_by = {}
	for mod: Dictionary in sim.s["mods"]:
		if int(mod["lag"]) <= 0:
			var mine: Dictionary = sim.mods_by.get_or_add(mod["c"], {})
			(mine.get_or_add(mod["m"], []) as Array).append({"v": float(mod["v"]) * at_work(mod), "cause": mod["cause"]} if mod.has("ramp") or mod.has("fades") else mod)


## Two steps of one standing policy become one entry once both are at work, and none if they cancel out.
static func _joined(mod: Dictionary, others: Array) -> bool:
	if not mod.has("lever") or int(mod["lag"]) > 0 or mod.has("ramp") or mod.has("fades"):
		return false
	for o: Dictionary in others:
		if o.get("lever", "") == mod["lever"] and o["m"] == mod["m"] and o.get("via", "") == mod.get("via", "") and int(o["lag"]) == 0 and not o.has("ramp") and not o.has("fades"):
			o["v"] = float(o["v"]) + float(mod["v"])
			if absf(o["v"]) < 0.0015:
				others.erase(o)
			return true
	return false


static func age_mods(sim: Sim) -> void:
	var keep := []
	for mod: Dictionary in sim.s["mods"]:
		if int(mod["lag"]) > 0:
			mod["lag"] = int(mod["lag"]) - 1
		else:
			mod["left"] = int(mod["left"]) - 1
			if mod.has("ramp") or mod.has("fades"):
				mod["age"] = int(mod.get("age", 0)) + 1
				if mod.has("ramp") and int(mod["age"]) >= int(mod["ramp"]):   # built up: from here on it is simply there
					mod.erase("ramp")
					mod.erase("age")
				elif mod.has("fades") and int(mod["age"]) >= int(mod["fades"]): mod["left"] = 0
		if int(mod["left"]) > 0 and not _joined(mod, keep):
			keep.append(mod)
	sim.s["mods"] = keep
	for f: String in sim.s["flags"].keys():
		if int(sim.s["flags"][f]) <= int(sim.s["month"]):
			sim.s["flags"].erase(f)


static func fade_relations(sim: Sim) -> void:
	for k: String in sim.s["rel"].keys():
		var v := float(sim.s["rel"][k]) * 0.985
		if absf(v) < 0.05:
			sim.s["rel"].erase(k)
		else:
			sim.s["rel"][k] = v


## The effect of a foreign act scales with the weight of the country it comes from.
static func size_of(sim: Sim, e: Dictionary, who: String, sender: String) -> float:
	return clampf(sqrt(float(sim.s["c"][sender]["gdp"]) / maxf(0.01, float(sim.s["c"][who]["gdp"]))) * float(e["size"]) * (clampf(0.7 + sim.trade_share(who, sender) * 0.03, 0.7, 1.5) if e.has("m") and e["m"] == "growth" else 1.0), 0.02, 1.6) if e.has("size") else 1.0


## What one more measure adds on top of those already taken.
static func marginal(sim: Sim, id: String, m: String, v: float) -> float:
	var sum := 0.0
	for mod: Dictionary in sim.s["mods"]:
		if mod["c"] == id and mod["m"] == m:
			sum += float(mod["v"])
	return (sum + v) * SimEconomy.diminish(sim, id, m, sum + v) - sum * SimEconomy.diminish(sim, id, m, sum)


## What a choice is expected to do, with sizes and timing: [{m, now, later, months, stays, p}, ...] and the same for relations.
## `later` is how far a figure really gets, because each one moves only part of the way every month.
static func estimate(sim: Sim, effects: Array, other := "") -> Array:
	var out := []
	var pid: String = sim.s["player"]
	var all := effects.duplicate()
	for e: Dictionary in effects:   # the armed forces are paid from the budget
		if e.get("m", "") == "milex" and e.has("shift") and e.get("to", "") != "other":
			all.append(e.merged({"m": "balance", "shift": -float(e["shift"])}, true))
	for e: Dictionary in all:
		var who := "them" if e.get("to", "") == "other" else "us"
		var p := float(e.get("p", 1.0))
		for k: String in ["rel", "rel_foe", "allies", "everyone", "by"]:
			if e.has(k) and (k != "by" or e.has("bloc_rel")):
				out.append({"m": k if k != "by" else String(e["bloc_rel"]), "who": "ties", "now": float(e[k]), "later": 0.0, "months": 0, "stays": false, "p": p})
		if e.has("rival"):
			out.append({"m": "rival", "who": "ties", "now": float(e["rival"]), "later": 0.0, "months": 0, "stays": false, "p": p})
		if not e.has("m"):
			continue
		var id := pid if who == "us" else other
		if id == "": continue
		var scale := size_of(sim, e, id, (pid if who == "them" else other)) if other != "" else 1.0
		var row := {"m": e["m"], "who": who, "now": float(e.get("now", 0.0)) * scale, "later": 0.0, "months": 0, "stays": true, "p": p}
		if e.has("shift"):
			var rate := float(Sim.METRICS[e["m"]][0])
			var standing := not e.has("for")
			var n := int(e.get("for", 1200))
			if e.has("fades"):   # felt most after the first months, then less and less
				standing = false
				n = int(e["fades"])
			row["later"] = marginal(sim, id, e["m"], float(e["shift"]) * scale) * (1.0 - pow(1.0 - rate, n)) * (peak(rate, n) if e.has("fades") else 1.0)
			row["months"] = (ceili(log(0.1) / log(1.0 - rate)) if standing else n) + int(e.get("lag", 0)) + (int(e.get("ramp", 0)) if standing else 0)
			row["stays"] = standing
		out.append(row)
	out.append_array(_knock_on(sim, all, other))
	return _merged(out)


## One line for each figure: prices moved by a measure and by its deficit are one number to the reader.
static func _merged(rows: Array) -> Array:
	var out := []
	for r: Dictionary in rows:
		var same := out.filter(func(o: Dictionary) -> bool: return r["who"] == "us" and o["who"] == "us" and o["m"] == r["m"] and o["p"] == r["p"] and r["m"] == "inflation")
		if same.is_empty():
			out.append(r)
		else:
			same[0]["now"] = float(same[0]["now"]) + float(r["now"])
			same[0]["later"] = float(same[0]["later"]) + float(r["later"])
			same[0]["months"] = maxi(same[0]["months"], r["months"])
			same[0]["stays"] = same[0]["stays"] or r["stays"]
	return out


## The highest point of a figure pushed by something that fades over n months, as a share of the push.
static func peak(rate: float, n: int) -> float:
	var x := 0.0
	var best := 0.0
	for i in n:
		x += rate * (1.0 - float(i) / n - x)
		if x < best: break
		best = x
	return best


## A wider deficit feeds demand for a while and then prices, and growth brings jobs. Shown with the rest, because the month ahead will include it.
static func _knock_on(sim: Sim, effects: Array, other: String) -> Array:
	var push := 0.0
	var money := 0.0
	var months := 0
	var standing := false
	var pid: String = sim.s["player"]
	for e: Dictionary in effects:
		if e.get("to", "") == "other" or not e.has("shift") or not e["m"] in ["balance", "growth"] or e.has("p") or e.has("fades") or e.has("ramp"):
			continue
		var v := marginal(sim, pid, e["m"], float(e["shift"]) * (size_of(sim, e, pid, other) if other != "" else 1.0))
		push += v * (-0.3 if e["m"] == "balance" else 0.25)
		if e["m"] == "balance": money += v
		months = maxi(months, int(e.get("for", 0)))
		standing = standing or not e.has("for")
	var out := []
	var demand := -money * SimEconomy.multiplier(sim, pid) * 0.55   # the height it reaches before the economy has adjusted
	if absf(demand) >= 0.1: out.append({"m": "growth", "who": "us", "now": 0.0, "later": demand, "months": 14, "stays": false, "p": 1.0, "why": "demand"})
	push += demand * 0.1
	if absf(push) >= 0.2:
		out.append({"m": "inflation", "who": "us", "now": 0.0, "later": push * (1.0 if standing else 1.0 - pow(1.0 - float(Sim.METRICS["inflation"][0]), months)), "months": 24 if standing else months, "stays": standing, "p": 1.0})
	return out


## What a set of effects should do at home, strongest first: [[metric or "rel", size with sign], ...]. For showing before a choice.
static func forecast(effects: Array) -> Array:
	var sum := {}
	for e: Dictionary in effects:
		if e.get("to", "") == "other":
			continue
		if e.has("rel"):
			sum["rel"] = float(sum.get("rel", 0.0)) + float(e["rel"]) / 4.0
		elif e.has("m"):
			# In points people would notice: a percent of growth weighs more than a percent of approval.
			var weight: float = {"growth": 4.0, "inflation": 2.5, "unemployment": 3.0, "balance": 3.0, "debt": 1.0}.get(e["m"], 1.0)
			sum[e["m"]] = float(sum.get(e["m"], 0.0)) + (float(e.get("now", 0.0)) + float(e.get("shift", 0.0))) * weight * float(e.get("p", 1.0))
	if sum.has("milex"):   # the armed forces are paid from the budget
		sum["balance"] = float(sum.get("balance", 0.0)) - float(sum["milex"]) * 3.0
	var out := []
	for m: String in sum:
		if absf(sum[m]) >= 0.4:
			out.append([m, sum[m]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	return out
