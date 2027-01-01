class_name SimDesk
extends RefCounted
## Chooses what reaches the player's desk each month: events that fit the country, and proposals.
## Static functions over a Sim: the state stays in one place, `sim.s`.


static func prepare(sim: Sim) -> void:
	sim.s["chosen"] = []
	sim.s["desk"] = []
	var due := []
	for q: Dictionary in sim.s["queue"]:
		if int(q["at"]) <= int(sim.s["month"]):
			due.append(q)
	for q: Dictionary in due:
		sim.s["queue"].erase(q)
		if q["vars"].has("project") and SimProjects.find(sim, q["vars"]["project"]).is_empty():
			continue   # finished or given up in the meantime
		if sim.content["events"].has(q["id"]): put(sim, q["id"], q["vars"])   # a saved game may wait for one that no longer exists
	# Dates that were already fixed on the real calendar when the game starts.
	for eid: String in sim.content["events"]:
		var ev: Dictionary = sim.content["events"][eid]
		if ev.has("at") and int(ev["at"]) == int(sim.s["month"]) and all_true(sim, ev.get("when", []), sim.s["player"]):
			var who: String = ev.get("vars", {}).get(sim.s["player"], "")
			put(sim, eid, {"other": who} if sim.data.has(who) else {})
		if ev.has("story") and int(ev["story"]) == int(sim.s["month"]) and all_true(sim, ev.get("when", []), sim.s["player"]):
			put(sim, eid, {})
	var rels := _player_relations(sim)
	var pool := []
	for eid: String in sim.content["events"]:
		var ev: Dictionary = sim.content["events"][eid]
		if ev.get("chained", false) or ev.has("at") or ev.has("story") or int(sim.s["cool"].get("ev:" + eid, -1)) > int(sim.s["month"]):
			continue
		if all_true(sim, ev.get("when", []), sim.s["player"]):
			var vars := cast_for(sim, ev, rels)
			if not vars.has("none"):
				var after := SimMemory.echo(sim, ev)
				if not after.is_empty(): vars["after"] = [int(after["at"]), after["title"]]
				pool.append([float(ev.get("weight", 1.0)) * urgency(sim, ev) * (1.0 if after.is_empty() else 1.6) * pow(0.4, mini(3, int((sim.s.get("met", {}) as Dictionary).get(eid, [0])[0]))), eid, vars])   # what has been on the desk before gives way to what has not
	# Requests interrupt the plan, they are not the plan: about two months in three bring one.
	var want := 1 if sim.s["month"] == 0 else int(sim.rng.randf() < 0.55) + int(sim.rng.randf() < 0.15)
	while sim.s["desk"].size() < want and not pool.is_empty():
		var i := pick(sim, pool)
		put(sim, pool[i][1], pool[i][2])
		pool.remove_at(i)
	sim.s["desk"] = sim.s["desk"].slice(0, 3)
	sim.s["agenda"] = make_agenda(sim)
	SimOrders.step(sim)


## Whether a request can be left for a month without harm: only once, and never a threat, a follow-up or a fixed date.
static func can_wait(sim: Sim, e: Dictionary) -> bool:
	var ev: Dictionary = sim.content["events"][e["id"]]
	return not ev.get("chained", false) and not ev.has("at") and not ev.has("story") and not (e["vars"] as Dictionary).has("waited")


## Remembers what was decided, for the next time the same question comes up.
static func remember(sim: Sim, eid: String, label: String) -> void:
	var met: Dictionary = sim.s.get_or_add("met", {})
	met[eid] = [int(met.get(eid, [1])[0]), int(sim.s["month"]), label]


## "You faced this in March 2027 and chose “Raise pay”.", or "".
static func last_time(sim: Sim, e: Dictionary) -> String:
	var was: Array = (sim.s.get("met", {}) as Dictionary).get(e["id"], [0])
	return "You faced this in %s and chose “%s”." % [sim.date_text(int(was[1]) - int(sim.s["month"])), was[2]] if was.size() == 3 and int(was[1]) < int(sim.s["month"]) else ""


static func urgency(sim: Sim, ev: Dictionary) -> float:
	var u := 1.0
	for pull: Array in ev.get("pull", []):
		u += maxf(0.0, (sim.value(pull[0], sim.s["player"]) - float(pull[1])) * float(pull[2]))
	return minf(u, 12.0)


static func pick(sim: Sim, pool: Array) -> int:
	var total := 0.0
	for p: Array in pool:
		total += float(p[0])
	var x := sim.rng.randf() * total
	for i in pool.size():
		x -= float(pool[i][0])
		if x <= 0.0:
			return i
	return pool.size() - 1


static func put(sim: Sim, eid: String, vars: Dictionary) -> void:
	var ev: Dictionary = sim.content["events"][eid]
	sim.s["cool"]["ev:" + eid] = int(sim.s["month"]) + int(ev.get("cooldown", 24))
	if not vars.has("waited"):
		var met: Dictionary = sim.s.get_or_add("met", {})
		met[eid] = [int(met.get(eid, [0])[0]) + 1] + (met.get(eid, [0]) as Array).slice(1)   # [times, month of the last answer, what it was]
	sim.s["desk"].append({"uid": "%s@%d" % [eid, int(sim.s["month"])], "id": eid, "vars": vars, "title": SimText.fill(sim, ev["title"], vars), "text": SimText.fill(sim, ev["text"], vars), "why": (SimText.fill(sim, vars.get("motive", ev.get("why", "")), vars) + ("" if not vars.has("after") else " It comes after your decision “%s” in %s." % [vars["after"][1], sim.date_text(int(vars["after"][0]) - int(sim.s["month"]))])).strip_edges()})


## Every reform that fits the country now. The five that matter most come first, no more than two of them from one area.
static func make_agenda(sim: Sim) -> Array:
	var pool := []
	var now := SimNeeds.survey(sim)
	var want := SimNeeds.intent(sim)
	for pid: String in sim.content["policies"]:
		var p: Dictionary = sim.content["policies"][pid]
		if int(sim.s["cool"].get("pol:" + pid, -1)) > int(sim.s["month"]) or not all_true(sim, p.get("when", []), sim.s["player"]):
			continue
		var fit := SimNeeds.fit(sim, {"kind": "policy", "id": pid}, now, want)
		pool.append([(0.5 + float(fit["f"])) * float(p.get("weight", 1.0)) * urgency(sim, p) * sim.rng.randf_range(0.75, 1.25) * (1.0 + 1.5 * helps_goals(sim, p["effects"])), pid, p["area"], fit["out"]])
	pool.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var first := []
	var rest := []
	var areas := {}
	for row: Array in pool:
		var fits: bool = not row[3] and int(areas.get(row[2], 0)) < 2 and first.size() < 5   # what answers no problem here can still be decided, but nobody suggests it
		if fits:
			areas[row[2]] = int(areas.get(row[2], 0)) + 1
		(first if fits else rest).append(row[1])
	return first + rest


## What the cabinet puts on the front page: the first reforms of the agenda that still answer something here.
static func suggested(sim: Sim, count := 3) -> Array:
	var now := SimNeeds.survey(sim)
	var want := SimNeeds.intent(sim)
	return (sim.s["agenda"] as Array).filter(func(pid: String) -> bool: return not SimNeeds.fit(sim, {"kind": "policy", "id": pid}, now, want)["out"]).slice(0, count)


## How many of the player's open goals a set of effects moves the right way, less those it moves the wrong way.
static func helps_goals(sim: Sim, effects: Array) -> float:
	var n := 0.0
	var moves := SimEffects.forecast(effects)
	for g: Dictionary in sim.s["goals"]:
		if g["state"] == "open":
			for f: Array in moves:
				if f[0] == g["m"]:
					n += 1.0 if (float(f[1]) > 0.0) == (g["op"] == ">") else -1.0
	return clampf(n, 0.0, 2.0)


static func all_true(sim: Sim, conds: Array, id: String) -> bool:
	for c: Array in conds:
		if not test(sim, c, id):
			return false
	return true


static func test(sim: Sim, c: Array, id: String) -> bool:
	match String(c[0]):
		"lever": return SimLevers.at(sim, c[1]) > int(c[2]) if id == sim.s["player"] else false
		"holds_land": return (sim.s["held"] as Array).any(func(h: Dictionary) -> bool: return h["by"] == id) == bool(c[1])
		"rival_above": return float(SimRival.me(sim)["standing"]) > float(c[1]) if sim.s.has("rival") else false
		"flag": return sim.s["flags"].has(c[1])
		"no_flag": return not sim.s["flags"].has(c[1])
		"democracy": return sim.is_democracy(id) == bool(c[1])
		"parliamentary": return (sim.data[id].get("election", {}).get("office", "") == "parliament") == bool(c[1])
		"partner": return (SimParliament.partner(sim, id) >= 0) == bool(c[1])
		"parties": return SimParliament.known(sim, id) == bool(c[1])
		"own_money": return bool(sim.data[id].get("own_money", true)) == bool(c[1])
		"invaded": return sim.invaded(id) == bool(c[1])
		"is_not": return not id in c[1]
		"coastal": return bool(sim.data[id]["coastal"]) == bool(c[1])
		"is": return id in c[1]
		"bloc": return c[1] in sim.data[id]["blocs"]
		"region": return sim.data[id]["region"] in c[1]
		"life":   # what nobody publishes is not taken to be so
			var x: Variant = SimLife.value(sim, c[1], id)
			return x != null and (float(x) > float(c[3]) if c[2] == ">" else float(x) < float(c[3]))
	var v := sim.value(c[0], id)
	return v < float(c[2]) if c[1] == "<" else v > float(c[2])


static func pair_test(sim: Sim, c: Array, other: String) -> bool:
	var pid: String = sim.s["player"]
	match String(c[0]):
		"their_land": return (sim.s["held"] as Array).any(func(h: Dictionary) -> bool: return h["by"] == pid and h["from"] == other)
		"i_fight": return not sim.at_war(pid).is_empty()
		"has_army": return sim.military(other) > 0.05 * sim.military(pid)
		"no_link": return not sim.has_link(c[1], pid, other)
		"link": return sim.has_link(c[1], pid, other)
		"my_sanction": return sim.sanctions_by(pid, other) == pid
		"war": return (other in sim.at_war(pid)) == bool(c[1])
		"neighbor": return (other in sim.data[pid]["neighbors"]) == bool(c[1])
		"not_allied": return not sim.allied(pid, other)
		"at_war": return not sim.at_war(other).is_empty()
		"needs_aid": return sim.value("income", other) < 12000.0 or sim.s["flags"].has("disaster:" + other) or sim.invaded(other)
		"upstream": return other in sim.data[pid].get("upstream", [])
		"other_free": return sim.is_democracy(other) == bool(c[1])
		"trades": return sim.trade_share(pid, other) >= float(c[1])
		"other_flag": return sim.s["flags"].has(String(c[1]) + ":" + other)
		"is_not": return not (other in c[1])
		"great_power": return float(sim.s["c"][other]["gdp"]) > 1000.0 and SimLife.nuclear(sim, other)
		"would_ask": return other in sim.data[pid]["neighbors"] or (sim.value("income", other) < 15000.0 and float(sim.me()["gdp"]) > float(sim.s["c"][other]["gdp"]) * 0.2)
		"can_reach":   # a neighbour, or a country the armed forces could really threaten from afar
			return other in sim.data[pid]["neighbors"] or (float(sim.me()["gdp"]) * float(sim.me()["milex"]) > 1000.0 and sim.military(pid) > sim.military(other) * 0.3)
	push_error("Unknown pair test %s" % c)
	return false


static func _partners(sim: Sim, side: String) -> Array:
	return (sim.data[sim.s["player"]].get(side, []) as Array).map(func(p: Array) -> String: return p[0])


static func _sold(list: Array, id: String) -> float:
	for p: Array in list:
		if p[0] == id: return float(p[1])
	return 0.0


## The player's relation with everyone, worked out once a month because every event with a partner asks for it.
static func _player_relations(sim: Sim) -> Dictionary:
	var out := {}
	for id: String in sim.data:
		out[id] = sim.rel(sim.s["player"], id)
	return out


## Picks the other country an event is about.
static func cast_for(sim: Sim, ev: Dictionary, rels: Dictionary) -> Dictionary:
	if not ev.has("cast"):
		return {}
	var pid: String = sim.s["player"]
	var pool := []
	var foes_now := sim.at_war(pid)
	var far: Array = sim.data[pid].get("far_neighbors", [])
	# Only neighbours, customers, suppliers or enemies can be meant by some events: no need to look at the whole world.
	var ids: Array = {"neighbor": sim.data[pid]["neighbors"], "tense_neighbor": sim.data[pid]["neighbors"], "coastal_neighbor": sim.data[pid]["neighbors"], "attacked_neighbor": sim.data[pid]["neighbors"], "enemy": foes_now,
		"buyer": _partners(sim, "buyers"), "seller": _partners(sim, "sellers")}.get(ev["cast"], sim.data.keys())
	for id: String in ids:
		if id == pid or id in far and "neighbor" in ev["cast"]:
			continue
		var r: float = rels[id]
		if r > float(ev.get("max_rel", 100.0)) or r < float(ev.get("min_rel", -100.0)):
			continue
		if ev["cast"] != "enemy" and id in foes_now:
			continue   # countries at war with each other do not trade, ask favours or quarrel over fish
		if not (ev.get("pair", []) as Array).all(func(c: Array) -> bool: return pair_test(sim, c, id)):
			continue
		var near: bool = id in sim.data[pid]["neighbors"]
		var size := sqrt(float(sim.s["c"][id]["gdp"]))
		var w := 0.0
		match String(ev["cast"]):
			"neighbor": w = 1.0 if near else 0.0
			"tense_neighbor": w = maxf(0.0, 12.0 - r) if near else 0.0
			"rival": w = maxf(0.0, -10.0 - r) * (4.0 if near else 1.0) * size
			"friend": w = maxf(0.0, r - 25.0) * size
			"power": w = size * size if float(sim.s["c"][id]["gdp"]) > 1000.0 else 0.0
			"coastal_neighbor": w = (1.0 if near and sim.data[id]["coastal"] else 0.0) if float(sim.s["c"][id]["pop"]) > 0.3 else 0.0   # no fishing fleet in Monaco
			"buyer": w = _sold(sim.data[pid].get("buyers", []), id)
			"seller": w = _sold(sim.data[pid].get("sellers", []), id)
			"enemy": w = 1.0
			"sanctioner": w = 1.0 if sim.sanctions_by(pid, id) == id else 0.0
			"struck": w = (3.0 if near else 1.0) if sim.s["flags"].has("disaster:" + id) else 0.0
			"attacked_neighbor": w = 1.0 if near and sim.invaded(id) else 0.0
		if w > 0.0:   # friends who can rely on the player come forward first, and so do those with a grievance
			if ev["cast"] in ["friend", "power"]: w *= 1.0 + 0.6 * SimMemory.trust(sim, id)
			elif ev["cast"] in ["rival", "tense_neighbor"]: w *= 1.0 - 0.6 * SimMemory.trust(sim, id)
			pool.append([w, id])
	if pool.is_empty():
		return {"none": true}
	var vars := {"other": pool[pick(sim, pool)][1]}
	if ev.get("foe", false):
		# The country the other one is really at odds with: an enemy at war first, then the worst relation of weight.
		var foes := []
		for id: String in sim.data:
			var r := sim.rel(vars["other"], id)
			if id != pid and id != vars["other"] and (r < -12.0 or id in sim.at_war(vars["other"])):
				foes.append([(400.0 if id in sim.at_war(vars["other"]) else 0.0) - r * sqrt(float(sim.s["c"][id]["gdp"])), id])
		if foes.is_empty():
			return {"none": true}
		foes.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		vars["foe"] = foes[0][1]
	return vars
