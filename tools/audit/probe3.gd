extends "res://tests/probe2.gd"

## What keeps a country down after a war: causes of growth, averaged over years, against the same world without the war.
func after(a: Array) -> void:
	if true:
		var g := game(a[0], 3)
		var h := game(a[0], 3)
		SimWorld.start_war(g, a[1], a[0], "probe")
		var sums := [{}, {}]
		var n := 0
		for t in 108:
			h.rng.state = g.rng.state
			if t == 24 and a[1] in g.at_war(a[0]): SimWorld.end_war(g, a[1], a[0], "probe")
			month(g)
			month(h)
			if t >= 36:
				n += 1
				for k in 2:
					var x: Sim = [g, h][k]
					var e: Dictionary = x.s["report"]["causes"].get("growth", {})
					for w: String in e: sums[k][w] = float(sums[k].get(w, 0.0)) + float(e[w])
			if t % 24 == 23: print("AFTER %s year %d: growth %.1f against %.1f, debt %.0f against %.0f, interest premium %.1f against %.1f, balance %.1f against %.1f, usual growth %.1f against %.1f, prices %.0f against %.0f" % [a[0], (t + 1) / 12, g.me()["growth"], h.me()["growth"], g.me()["debt"], h.me()["debt"], SimBudget.risk(g, a[0]), SimBudget.risk(h, a[0]), g.me()["balance"], h.me()["balance"], g.s["b"][a[0]]["growth"], h.s["b"][a[0]]["growth"], g.me()["inflation"], h.me()["inflation"]])
		var keys: Array = sums[0].keys()
		for k: String in sums[1]:
			if not k in keys: keys.append(k)
		keys.sort_custom(func(x: String, y: String) -> bool: return float(sums[0].get(x, 0.0)) - float(sums[1].get(x, 0.0)) < float(sums[0].get(y, 0.0)) - float(sums[1].get(y, 0.0)))
		for k: String in keys: print("CAUSE %s %-45s %+.3f a month more than without the war" % [a[0], k, (float(sums[0].get(k, 0.0)) - float(sums[1].get(k, 0.0))) / n])

## What changes in the other 195 countries in ten years.
func others(_a: Array) -> void:
	var g := game("NZL", 4, false)
	var b := {}
	for id: String in g.s["c"]: b[id] = (g.s["c"][id] as Dictionary).duplicate()
	var acts := {}
	for t in 120:
		for id: String in g.s["c"]:
			for m: Dictionary in g.mods_by.get(id, {}).get("growth", []): acts[m.get("why", "?")] = 1
		month(g)
	for m: String in ["pop", "stability", "integrity", "freedom", "milex", "debt", "unemployment"]:
		var v := []
		for id: String in b:
			if id != "NZL": v.append(absf(float(g.s["c"][id][m]) - float(b[id][m])))
		v.sort()
		print("OTHERS %s: typical change in ten years %.2f, nine in ten below %.2f, unmoved (<0.5) %d of %d" % [m, v[v.size() / 2], v[v.size() * 9 / 10], v.filter(func(x: float) -> bool: return x < 0.5).size(), v.size()])
	print("OTHERS bloc changes: ", g.s.get("blocs", {}) if g.s.has("blocs") else "membership is fixed data")
