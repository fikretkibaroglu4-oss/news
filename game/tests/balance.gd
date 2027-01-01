extends SceneTree
## Plays real countries three ways and prints one line each. A tuning aid, not a test.
func _init() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in (Array(OS.get_cmdline_user_args()) if not OS.get_cmdline_user_args().is_empty() else ["USA", "DEU", "BRA", "IND", "NGA", "UKR", "RUS", "SAU", "JPN", "VEN", "TUV", "CHE", "SDN", "POL"]):
		for style: String in ["idle", "first", "random"]:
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
							g.choose({"kind": "event", "id": e["uid"], "option": 0 if style == "first" else rng.randi() % n})
					if style == "random" and g.decisions_left() > 0 and not g.s["agenda"].is_empty():
						g.choose({"kind": "policy", "id": g.s["agenda"][0]})
					g.end_month()
				months += int(g.s["month"])
				var why: String = g.s["over"].get("kind", "-")
				end[why] = end.get(why, 0) + 1
				for m: String in ["growth", "inflation", "unemployment", "debt", "balance", "approval", "stability"]:
					tot[m] = tot.get(m, 0.0) + float(g.me()[m]) / 4.0
			print("%s %-6s %2d mo %-34s g%5.1f i%6.1f u%5.1f d%6.1f b%6.1f a%5.1f s%5.1f" % [id, style, months / 4, str(end), tot["growth"], tot["inflation"], tot["unemployment"], tot["debt"], tot["balance"], tot["approval"], tot["stability"]])
	quit()
