extends SceneTree
func _init() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	var R: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/ranges.json"))["ranges"]
	var g := Sim.new(d.countries, content)
	g.new_game("ISL", int(OS.get_cmdline_user_args()[0]))
	var rows := {}
	for id: String in g.data: rows[id] = {}
	for y in 10:
		var acc := {}
		for t in 12:
			g.end_month()
			g.s["over"] = {}
			for id: String in g.data:
				for m: String in R: acc[id + m] = float(acc.get(id + m, 0.0)) + float(g.s["c"][id][m]) / 12.0
		for id: String in g.data:
			for m: String in R: (rows[id].get_or_add(m, []) as Array).append(acc[id + m] if m != "debt" else g.s["c"][id][m])
	for m: String in R:
		var years := []; var means := []; var spread := []; var out := []
		for id: String in rows:
			var v: Array = rows[id][m]
			years.append_array(v)
			var mean: float = v.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / 10.0
			means.append(mean)
			spread.append(sqrt(v.reduce(func(a: float, b: float) -> float: return a + (b - mean) * (b - mean), 0.0) / 10.0))
			if mean < R[m]["decade"][0] or mean > R[m]["decade"][4]: out.append("%s %.1f(start %.1f)" % [id, mean, g.data[id]["start"][m]])
		for a: Array in [years, means, spread]: a.sort()
		var q := func(a: Array, p: float) -> float: return snappedf(a[mini(a.size() - 1, int(p * a.size()))], 0.1)
		print(m, " years ", [0.005, 0.05, 0.5, 0.95, 0.995].map(func(p: float) -> float: return q.call(years, p)), " real ", R[m]["year"], "\n   means ", [0.005, 0.05, 0.5, 0.95, 0.995].map(func(p: float) -> float: return q.call(means, p)), " real ", R[m]["decade"], "\n   spread ", [0.05, 0.5, 0.95].map(func(p: float) -> float: return q.call(spread, p)), " real ", R[m]["spread"], " out: ", out)
	quit()
