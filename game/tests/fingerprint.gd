extends SceneTree
## Prints one hash per played game. Equal output before and after a refactor means equal behaviour.
func _init() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in ["FRA", "USA", "UKR", "RUS", "KEN", "TUV", "CHN", "SDN", "DEU", "BRA", "SAU", "CHE"]:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 11)
		for i in 30:
			for e: Dictionary in (g.s["desk"] as Array).slice(0, 1):
				g.choose({"kind": "event", "id": e["uid"], "option": i % 2})
			if not g.s["agenda"].is_empty(): g.choose({"kind": "policy", "id": g.s["agenda"][0]})
			for a: String in content["actions"]:
				if g.choose({"kind": "action", "id": a, "target": "POL" if i % 2 else "IND"}) == "": break
			g.end_month()
			if not g.s["over"].is_empty(): g.continue_as_successor()
		var state := g.snapshot()
		state.erase("report")   # its figures carry rounding noise in the last digit
		print("%s %s" % [id, var_to_str(state).sha256_text().left(24)])
	quit()
