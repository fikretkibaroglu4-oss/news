class_name SimPolitics
extends RefCounted
## Elections, the fall of governments, and the goals a government is judged on.
## Static functions over a Sim: the state stays in one place, `sim.s`.


static func step(sim: Sim) -> void:
	var pid: String = sim.s["player"]
	var next := int(sim.s["month"]) + 1
	for id: String in sim.data:
		var e: Dictionary = sim.data[id].get("election", {})
		if e.is_empty() or not sim.is_democracy(id) or sim.invaded(id):
			continue
		var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
		var every := int(e["term"]) * 12
		if next < at or (next - at) % every != 0:
			continue
		var c: Dictionary = sim.s["c"][id]
		var win := sim.rng.randf() < 1.0 / (1.0 + exp(-(float(c["approval"]) - 46.0) / 4.0))
		if id == pid:
			sim.s["report"]["election"] = win
			if win:
				sim.s["terms"] = int(sim.s["terms"]) + 1
				sim._outcome("Election", "Voters returned your government to office.", "done")
				SimEffects.bump(sim, pid, "approval", 4.0, "Election victory")
			else:
				end_term(sim, "election", "You lost the election", "Voters chose a new government. Approval stood at %d percent on polling day." % roundi(float(c["approval"])))
		else:
			if not win:
				c["approval"] = 54.0
				SimEffects.shift_rel(sim, id, pid, sim.rng.randf_range(-8.0, 8.0))
			SimWorld.report_news(sim, "%s: the government %s." % [sim.country_name(id), "wins re-election" if win else "loses the election"],
				"Approval was %d percent" % roundi(float(c["approval"])) if win else "Voters wanted a change", [id], 2 + int(float(c["gdp"]) > 1500.0))
	var mine: Dictionary = sim.me()
	# Fragile states live with little order; what topples a government is a fall below what people are used to.
	var floor_ := minf(18.0, float(sim.s["b"][pid]["stability"]) * 0.55)
	if sim.s["over"].is_empty() and float(mine["stability"]) < floor_ and sim.rng.randf() < (floor_ - float(mine["stability"])) * 0.02:
		end_term(sim, "ousted", "Your government has fallen", "Public order had broken down and the government could no longer carry out its decisions.")


static func end_term(sim: Sim, kind: String, title: String, text: String) -> void:
	sim.s["over"] = {"kind": kind, "title": title, "text": text, "months": int(sim.s["month"]) + 1}


static func make_goals(sim: Sim) -> Array:
	var c := sim.me()
	var pool := []
	if float(c["inflation"]) > 5.0:
		pool.append([float(c["inflation"]) * 2.0, {"m": "inflation", "op": "<", "v": snappedf(maxf(3.0, float(c["inflation"]) * 0.65), 0.1), "title": "Bring prices under control"}])
	if float(c["unemployment"]) > 6.0:
		pool.append([float(c["unemployment"]) * 1.6, {"m": "unemployment", "op": "<", "v": snappedf(float(c["unemployment"]) - maxf(0.8, float(c["unemployment"]) * 0.1), 0.1), "title": "Put people back to work"}])
	if float(c["debt"]) > 60.0:
		pool.append([float(c["debt"]) * 0.18, {"m": "debt", "op": "<", "v": snappedf(float(c["debt"]) - 3.0, 0.1), "title": "Bend the debt curve"}])
	if float(c["stability"]) < 50.0:
		pool.append([60.0 - float(c["stability"]), {"m": "stability", "op": ">", "v": snappedf(float(c["stability"]) + 7.0, 1.0), "title": "Restore order"}])
	pool.append([12.0 - float(c["growth"]), {"m": "growth", "op": ">", "v": snappedf(maxf(1.5, float(sim.s["b"][sim.s["player"]]["growth"]) + 0.8), 0.1), "title": "Raise growth"}])
	pool.append([5.0, {"m": "approval", "op": ">", "v": 55.0, "title": "Win the country’s trust"}])
	pool.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return pool.slice(0, 3).map(func(x: Array) -> Dictionary:
		var g: Dictionary = x[1]
		g["by"] = int(sim.s["month"]) + 30
		g["state"] = "open"
		return g)


static func check_goals(sim: Sim) -> void:
	for g: Dictionary in sim.s["goals"]:
		if g["state"] != "open":
			continue
		var v := float(sim.me()[g["m"]])
		if (v < float(g["v"])) if g["op"] == "<" else (v > float(g["v"])):
			g["hold"] = int(g.get("hold", 0)) + 1
			if int(g["hold"]) >= 3:
				g["state"] = "met"
				sim._outcome(g["title"], "Goal reached and held for three months.", "done")
				SimEffects.bump(sim, sim.s["player"], "approval", 5.0, "Goal met: " + String(g["title"]))
		else:
			g["hold"] = 0
			if int(sim.s["month"]) >= int(g["by"]):
				g["state"] = "missed"
				sim._outcome(g["title"], "The deadline passed without the promised result.", "failed")
				SimEffects.bump(sim, sim.s["player"], "approval", -5.0, "Goal missed: " + String(g["title"]))
