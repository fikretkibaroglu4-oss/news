class_name SimWorld
extends RefCounted
## World markets, wars, disasters and what other governments do on their own.
## Static functions over a Sim: the state stays in one place, `sim.s`.


static func war_weight(sim: Sim, id: String) -> float:
	var w := 0.0
	for foe: String in sim.at_war(id):
		w += clampf(sqrt(sim.military(foe) / maxf(0.0001, sim.military(id))), 0.1, 2.0)
	return minf(w, 2.5)


static func war_months(sim: Sim, id: String) -> float:
	var n := 0
	for w: Dictionary in sim.s["wars"]:
		if w["a"] == id or w["b"] == id:
			n = maxi(n, int(w["months"]))
	return n


static func step(sim: Sim) -> void:
	var w: Dictionary = sim.s["world"]
	w["oil"] = clampf(float(w["oil"]) * 0.9 + sim.rng.randfn(0.0, 0.22), -3.0, 4.0)
	w["demand"] = clampf(float(w["demand"]) * 0.93 + sim.rng.randfn(0.0, 0.14), -4.0, 2.5)
	w["tension"] = clampf(float(w["tension"]) * 0.95, 0.0, 5.0)
	for war: Dictionary in sim.s["wars"].duplicate():
		war["months"] = int(war["months"]) + 1
		var mine: bool = war["a"] == sim.s["player"] or war["b"] == sim.s["player"]
		var ground := SimWar.fallen(sim, war) if mine else {}
		var o: Dictionary = SimWar.orders(sim, war["b"] if war["a"] == sim.s["player"] else war["a"]) if mine else {"stance": 1}
		var a_str := war_strength(sim, war["a"], war["b"])
		var b_str := war_strength(sim, war["b"], war["a"])
		war["front"] = float(war["front"]) * 0.985 + (a_str / maxf(1e-9, a_str + b_str) - 0.5) * 0.13 * float(SimWar.DRIFT[o["stance"]]) + sim.rng.randfn(0.0, 0.03) * float(SimWar.LUCK[o["stance"]])
		if mine: SimWar.report_ground(sim, war, ground)
		if absf(float(war["front"])) >= 1.0:
			var won: bool = float(war["front"]) > 0.0
			settle_war(sim, war["a"] if won else war["b"], war["b"] if won else war["a"])
		elif not mine and sim.rng.randf() < 0.012 + 0.0006 * float(war["months"]):
			end_war(sim, war["a"], war["b"], "Exhaustion on both sides")
	foreign_moves(sim)
	old_quarrels(sim)
	SimMinds.step(sim)
	SimWar.menace(sim)
	SimWar.condemn(sim)


## Old quarrels can turn into wars without the player. Rare, and never between two countries that both hold nuclear weapons.
static func old_quarrels(sim: Sim) -> void:
	for t: Dictionary in sim.content.get("tensions", []):
		if sim.rng.randf() >= 0.012:   # the dice first: in most months there is nothing more to look at
			continue
		if not sim.data.has(t["a"]) or not sim.data.has(t["b"]) or sim.s["player"] in [t["a"], t["b"]] or t["b"] in sim.at_war(t["a"]):
			continue
		if sim.s["wars"].size() >= 4 or not t["b"] in sim.data[t["a"]]["neighbors"] or (sim.data[t["a"]].get("nuclear", false) and sim.data[t["b"]].get("nuclear", false)):
			continue
		if float(sim.s["c"][t["a"]]["milex"]) < 0.1 or float(sim.s["c"][t["b"]]["milex"]) < 0.1 or deterred(sim, t["a"], t["b"]):
			continue
		if sim.rng.randf() < maxf(0.0, -40.0 - sim.rel(t["a"], t["b"])) * 0.015 * (1.0 + 0.3 * float(sim.s["world"]["tension"])):
			start_war(sim, t["a"], t["b"], "An old dispute turned violent")


## Other governments act for their own reasons. Only notable moves reach the briefing.
static func foreign_moves(sim: Sim) -> void:
	var ids: Array = sim.data.keys()
	var pid: String = sim.s["player"]
	for id: String in ids:
		if id == pid:
			continue
		var c: Dictionary = sim.s["c"][id]
		# Rare, as in life: a handful a year across the world, never twice in a few years, and only where there is an army to do it.
		if float(c["stability"]) < 20.0 and float(c["milex"]) > 0.05 and not "milex" in sim.data[id].get("assumed", []) and not sim.invaded(id) \
				and not sim.s["flags"].has("coup:" + id) and sim.rng.randf() < (20.0 - float(c["stability"])) * 0.0007:
			sim.s["flags"]["coup:" + id] = int(sim.s["month"]) + 60
			SimEffects.apply(sim, [{"m": "stability", "now": -6.0}, {"m": "growth", "shift": -4.0, "for": 9}, {"m": "freedom", "shift": -8.0, "for": 36}], id, {}, "Coup")
			c["approval"] = 45.0
			report_news(sim, SimText.vary(sim, id, ["The army seizes power in %s.", "Officers overthrow the government in %s.", "The military takes control in %s."]) % sim.country_name(id), SimText.vary(sim, id, ["Stability had been collapsing for months", "The government had lost control of the streets", "Soldiers had gone unpaid and unrest had spread"]), [id], 5)
		elif float(c["debt"]) > 95.0 and float(c["balance"]) < -5.0 and float(c["growth"]) < 0.5 and sim.rng.randf() < 0.01:
			SimEffects.apply(sim, [{"m": "growth", "shift": -5.0, "for": 12}, {"m": "inflation", "shift": 9.0, "for": 12}, {"m": "debt", "now": -18.0}], id, {}, "Default")
			report_news(sim, SimText.vary(sim, id, ["%s stops paying its debts.", "%s misses a payment on its bonds.", "%s asks its lenders for relief."]) % sim.country_name(id), "Deficits met shrinking growth and wary lenders", [id], 4)
			if float(c["gdp"]) > 800.0:
				sim.s["world"]["demand"] = float(sim.s["world"]["demand"]) - 0.6
		elif sim.rng.randf() < 0.004:
			disaster(sim, id)
	# Bilateral moves: a few salient pairs each month.
	for i in 14:
		var a: String = ids[sim.rng.randi() % ids.size()]
		if a == pid or sim.data[a]["neighbors"].is_empty():
			continue
		var b := SimMinds.concern(sim, a)
		var r := sim.rel(a, b)
		if r < -40.0 and sim.sanctions_by(a, b) == "" and sim.rng.randf() < 0.2:
			sim.s["links"]["sanction:" + Sim.key(a, b)] = {"by": a, "since": sim.s["month"]}
			SimEffects.shift_rel(sim, a, b, -8.0)
			report_news(sim, "%s imposes sanctions on %s." % [sim.country_name(a), sim.country_name(b)], "Relations have been hostile", [a, b], 4 if b == pid else 2)
			if b != pid: SimMinds.follow(sim, a, b)
		elif r < -55.0 and b != pid and not (b in sim.at_war(a)) and not deterred(sim, a, b) and sim.rng.randf() < 0.015 + 0.005 * float(sim.s["world"]["tension"]):
			start_war(sim, a, b, "A long hostility with no one willing to mediate")
		elif r < 0.0 and sim.rng.randf() < 0.3:
			SimEffects.shift_rel(sim, a, b, sim.rng.randf_range(-9.0, 5.0))
		elif r > 45.0 and not sim.has_link("trade", a, b) and sim.rng.randf() < 0.1:
			sim.s["links"]["trade:" + Sim.key(a, b)] = {"by": a, "since": sim.s["month"]}
			SimEffects.shift_rel(sim, a, b, 5.0)
			report_news(sim, "%s and %s sign a trade agreement." % [sim.country_name(a), sim.country_name(b)], "Close relations made it easy", [a, b], 2)


static func deterred(sim: Sim, a: String, b: String) -> bool:
	if sim.military(a) < sim.military(b) * 0.8 or sim.data[b].get("nuclear", false) or float(sim.s["c"][a]["pop"]) < float(sim.s["c"][b]["pop"]) * 0.1:
		return true
	var shield := sim.military(b)
	for id: String in sim.data:
		if id != b and sim.allied(b, id):
			shield += sim.military(id) * 0.5
	return shield > sim.military(a) * 0.9


static func disaster(sim: Sim, id: String) -> void:
	var kinds: Array = ["Flooding", "A severe drought"]
	if sim.data[id]["coastal"]:
		kinds.append("A major storm")
	var kind: String = kinds[sim.rng.randi() % kinds.size()]
	var poor := clampf(1.6 - log(1.0 + float(sim.s["c"][id]["gdp"]) * 1000.0 / maxf(0.001, float(sim.s["c"][id]["pop"])) / 1000.0) * 0.35, 0.3, 1.6)
	SimEffects.apply(sim, [{"m": "growth", "shift": -1.8 * poor, "for": 6}], id, {}, kind)
	sim.s["flags"]["disaster:" + id] = int(sim.s["month"]) + 3
	report_news(sim, "%s hits %s." % [kind, sim.country_name(id)], "Relief needs are growing", [id], 3 if id in sim.data[sim.s["player"]]["neighbors"] else 1)


static func start_war(sim: Sim, a: String, b: String, cause: String) -> void:
	if b in sim.at_war(a):
		return
	sim.s["wars"].append({"a": a, "b": b, "months": 0, "front": 0.0})
	SimEffects.shift_rel(sim, a, b, -70.0)
	sim.s["world"]["tension"] = float(sim.s["world"]["tension"]) + 1.0
	if float(sim.data[a]["energy_exports"]) > 5.0 or float(sim.data[b]["energy_exports"]) > 5.0:
		sim.s["world"]["oil"] = float(sim.s["world"]["oil"]) + 0.8
	report_news(sim, "%s and %s are at war." % [sim.country_name(a), sim.country_name(b)], cause, [a, b], 6)
	if a == sim.s["player"]: SimEffects.shift_rel(sim, a, b, -20.0)
	for id: String in sim.data:
		if id != a and id != b and sim.allied(id, b):
			SimEffects.shift_rel(sim, id, a, -25.0)


## Own forces, those a partner lends, and a share of what allies send to the side that did not start the war.
static func war_strength(sim: Sim, id: String, foe: String) -> float:
	var v := sim.military(id) * (SimWar.effort(sim, foe) if id == sim.s["player"] else 1.0)
	if id == sim.s["player"]:
		for k: String in sim.s["links"]:
			if k.begins_with("arms:"): v += sim.military(String(sim.s["links"][k]["by"])) * 0.15
	for w: Dictionary in sim.s["wars"]:
		if w["b"] == id and w["a"] == foe:
			for ally: String in sim.data:
				if ally != id and ally != foe and (sim.allied(id, ally) or sim.rel(id, ally) > 30.0):
					v += sim.military(ally) * 0.12
	return v


static func settle_war(sim: Sim, winner: String, loser: String) -> void:
	SimEffects.bump(sim, winner, "approval", 9.0, "Victory over " + sim.country_name(loser))
	SimEffects.bump(sim, loser, "approval", -18.0, "Defeat by " + sim.country_name(winner))
	SimEffects.bump(sim, loser, "stability", -14.0, "Defeat by " + sim.country_name(winner))
	sim.s["mods"].append({"c": loser, "m": "growth", "v": -3.0, "left": 18, "lag": 0, "cause": "War damage"})
	sim.s["mods"].append({"c": loser, "m": "balance", "v": -2.0, "left": 24, "lag": 0, "cause": "War reparations"})
	end_war(sim, winner, loser, "%s can no longer hold the line" % sim.country_name(loser))


static func end_war(sim: Sim, a: String, b: String, cause: String) -> void:
	for i in range(sim.s["wars"].size() - 1, -1, -1):
		var w: Dictionary = sim.s["wars"][i]
		if Sim.key(w["a"], w["b"]) == Sim.key(a, b):
			sim.s["wars"].remove_at(i)
			var pid: String = sim.s["player"]
			if pid in [a, b]:
				for k: String in sim.s["links"].keys():
					if k.begins_with("arms:") and sim.at_war(pid).is_empty(): sim.s["links"].erase(k)
				SimWar.aftermath(sim, b if pid == a else a, float(w["front"]) * (1.0 if w["a"] == pid else -1.0))
			SimEffects.shift_rel(sim, a, b, 18.0)
			report_news(sim, "%s and %s agree a ceasefire." % [sim.country_name(a), sim.country_name(b)], cause, [a, b], 5)


static func report_news(sim: Sim, text: String, cause: String, ids: Array, weight: int) -> void:
	var near: int = 2 if sim.s["player"] in ids else (1 if ids.any(func(i: String) -> bool: return i in sim.data[sim.s["player"]]["neighbors"]) else 0)
	sim.s["news"].append({"text": SimText.tidy(text), "cause": SimText.tidy(cause), "ids": ids, "weight": weight + near})
