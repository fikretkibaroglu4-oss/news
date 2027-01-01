class_name SimEffects
extends RefCounted
## Turns authored effects into state changes, and books every change under its cause.
## Static functions over a Sim: the state stays in one place, `sim.s`.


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
		var scale := 1.0
		if e.has("size"):   # effect of a foreign act scales with the weight of the sender
			var sender: String = id if who != id else String(vars.get("other", id))
			scale = clampf(sqrt(float(sim.s["c"][sender]["gdp"]) / maxf(0.01, float(sim.s["c"][who]["gdp"]))) * float(e["size"]), 0.02, 1.6)
		if e.has("m"):
			if e.has("now"):
				bump(sim, who, e["m"], float(e["now"]) * scale, cause)
			if e.has("shift"):
				sim.s["mods"].append({"c": who, "m": e["m"], "v": float(e["shift"]) * scale, "left": int(e.get("for", 12)), "lag": int(e.get("lag", 0)), "cause": cause})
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
		elif e.has("war"):
			SimWorld.start_war(sim, id, vars["other"], cause)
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
	if id != sim.s["player"] or is_zero_approx(v):
		return
	var t: Dictionary = sim.s["report"]["causes"]
	if not t.has(m):
		t[m] = {}
	t[m][cause] = float(t[m].get(cause, 0.0)) + v


static func shift_rel(sim: Sim, a: String, b: String, v: float) -> void:
	var k := Sim.key(a, b)
	sim.s["rel"][k] = clampf(float(sim.s["rel"].get(k, 0.0)) + v, -120.0, 120.0)


## Running measures by country, then metric, so the country model finds its own at once.
static func index_mods(sim: Sim) -> void:
	sim.mods_by = {}
	for mod: Dictionary in sim.s["mods"]:
		if int(mod["lag"]) <= 0:
			var mine: Dictionary = sim.mods_by.get_or_add(mod["c"], {})
			(mine.get_or_add(mod["m"], []) as Array).append(mod)


static func age_mods(sim: Sim) -> void:
	var keep := []
	for mod: Dictionary in sim.s["mods"]:
		if int(mod["lag"]) > 0:
			mod["lag"] = int(mod["lag"]) - 1
		else:
			mod["left"] = int(mod["left"]) - 1
		if int(mod["left"]) > 0:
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
	var out := []
	for m: String in sum:
		if absf(sum[m]) >= 0.4:
			out.append([m, sum[m]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	return out
