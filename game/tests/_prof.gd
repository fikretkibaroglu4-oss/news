extends SceneTree
func _init() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	var g := Sim.new(d.countries, content)
	g.new_game("FRA", 1)
	for i in 6: g.end_month()
	var jobs := {
		"countries": func() -> void:
			for id: String in g.data: SimEconomy.step(g, id),
		"world": func() -> void: SimWorld.step(g), "politics": func() -> void: SimPolitics.step(g), "desk": func() -> void: SimDesk.prepare(g),
		"fade": func() -> void: SimEffects.fade_relations(g), "base_rel x1000": func() -> void:
			for i in 1000: g.base_rel("FRA", "DEU"),
		"allied x1000": func() -> void:
			for i in 1000: g.allied("FRA", "JPN")}
	for k: String in jobs:
		var t := Time.get_ticks_usec()
		for i in 10: jobs[k].call()
		print("%-16s %.2f ms" % [k, (Time.get_ticks_usec() - t) / 10000.0])
	quit()
