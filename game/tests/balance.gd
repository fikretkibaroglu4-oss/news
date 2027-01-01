extends SceneTree
## Plays real countries three ways (nothing, at random, toward the goals) and prints one line each. A tuning aid, not a test.
func _init() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in (Array(OS.get_cmdline_user_args()) if not OS.get_cmdline_user_args().is_empty() else ["USA", "DEU", "BRA", "IND", "NGA", "UKR", "RUS", "SAU", "JPN", "VEN", "TUV", "CHE", "SDN", "POL"]):
		for style: String in ["idle", "random", "steer"]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var end := {}
			var months := 0
			var tot := {}
			for run in 4:
				var g := Sim.new(d.countries, content)
				g.new_game(id, run)
				while g.s["over"].is_empty() and int(g.s["month"]) < 48:
					for e: Dictionary in g.s["desk"]:
						var n: int = content["events"][e["id"]]["options"].size()
						if style != "idle" and g.decisions_left() > 0:
							g.choose({"kind": "event", "id": e["uid"], "option": rng.randi() % n if style == "random" else best(g, content["events"][e["id"]]["options"])})
					if style == "random" and g.decisions_left() > 0 and not g.s["agenda"].is_empty():
						g.choose({"kind": "policy", "id": g.s["agenda"][0]})
					if style == "steer":
						steer(g)
					g.end_month()
				months += int(g.s["month"])
				var why: String = g.s["over"].get("kind", "-")
				end[why] = end.get(why, 0) + 1
				for m: String in ["growth", "inflation", "unemployment", "debt", "balance", "approval", "stability"]:
					tot[m] = tot.get(m, 0.0) + float(g.me()[m]) / 4.0
			print("%s %-6s %2d mo %-34s g%5.1f i%6.1f u%5.1f d%6.1f b%6.1f a%5.1f s%5.1f" % [id, style, months / 4, str(end), tot["growth"], tot["inflation"], tot["unemployment"], tot["debt"], tot["balance"], tot["approval"], tot["stability"]])
	quit()


## What a sensible player would think of a choice: does it help the goals and approval?
func worth(g: Sim, effects: Array) -> float:
	var v := 0.0
	for f: Array in SimEffects.forecast(effects):
		for goal: Dictionary in SimPolitics.open_goals(g):
			if goal["m"] == f[0]:
				v += float(f[1]) * (1.0 if goal["op"] == ">" else -1.0)
		if f[0] in ["approval", "stability"]:
			v += float(f[1]) * (2.0 if f[0] == "approval" and g.months_to_election(g.s["player"]) <= 12 else 0.5)   # a vote is near
		if f[0] == "balance" and float(g.me()["balance"]) < -6.0:
			v += float(f[1]) * 0.5
	return v


func best(g: Sim, options: Array) -> int:
	var at := 0
	for i in options.size():
		if worth(g, options[i]["effects"]) * float(options[i].get("chance", 1.0)) > worth(g, options[at]["effects"]) * float(options[at].get("chance", 1.0)): at = i
	return at


func steer(g: Sim) -> void:
	var all := []
	for pid: String in g.s["agenda"]:
		all.append([worth(g, g.content["policies"][pid]["effects"]), {"kind": "policy", "id": pid}])
	for id: String in g.content["levers"]:
		for by: int in [-1, 1]:
			all.append([worth(g, SimLevers.effects(g, id, by)), {"kind": "lever", "id": id, "by": by}])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for x: Array in all.slice(0, 2):
		if g.decisions_left() > 0 and float(x[0]) > 1.0: g.choose(x[1])
