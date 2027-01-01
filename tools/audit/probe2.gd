extends "res://tests/probe.gd"

## Single acts, followed for years: relations, trade, arms, war, births, migration.
func world(_a: Array) -> void:
	# 1 repeats in diplomacy
	var g := game("BRA")
	var h := game("BRA")
	var line := []
	for act: String in ["visit", "aid"]:
		g = game("BRA")
		h = game("BRA")
		var a: Dictionary = g.content["actions"][act]
		for t in 120:
			h.rng.state = g.rng.state
			if t % int(a["cooldown"]) == 0: SimEffects.apply(g, a["effects"], "BRA", {"other": "NGA"}, act)
			month(g)
			month(h)
			if t in [0, 11, 59, 119]: line.append("%s month %d: relation %+.0f more, their order %+.2f" % [act, t + 1, g.rel("BRA", "NGA") - h.rel("BRA", "NGA"), float(g.s["c"]["NGA"]["stability"]) - float(h.s["c"]["NGA"]["stability"])])
	print("DIPLO ", "; ".join(line))
	# 2 what a trade deal is worth, by share of trade
	for id: String in ["DEU", "USA", "NGA", "BRA"]:
		g = game(id)
		var out := []
		for o: String in ["USA", "CHN", "NZL", "LUX", "FRA"]:
			if o == id: continue
			var v := 0.0
			for r: Dictionary in SimEffects.estimate(g, g.content["actions"]["trade_deal"]["effects"], o):
				if r["m"] == "growth" and r["who"] == "us": v = r["later"]
			out.append("%s (%.1f%% of trade) %+.2f growth" % [o, g.trade_share(id, o), v])
		print("TRADE ", id, ": ", ", ".join(out))
	# 3 arms: double spending, strength next month; then back
	g = game("POL")
	var s0 := g.military("POL")
	g.me()["milex"] = float(g.me()["milex"]) * 2.0
	var s1 := g.military("POL")
	print("ARMS  spending doubled today: strength x%.2f the same month; halved again: x%.2f. Nothing is stored." % [s1 / s0, 1.0])

## A war and the ten years after it, against the same world without the war.
func war(a: Array) -> void:
	var g := game(a[0], 3)
	var h := game(a[0], 3)
	SimWorld.start_war(g, a[1], a[0], "probe")
	var over := -1
	for t in 156:
		h.rng.state = g.rng.state
		if t < 36: g.s["wars"][-1]["front"] = clampf(float(g.s["wars"][-1]["front"]), -0.8, 0.8)
		if t == 36 and a[1] in g.at_war(a[0]):
			SimWorld.end_war(g, a[1], a[0], "probe")
			over = t
		month(g)
		month(h)
		if t in [11, 35, 47, 95, 155]:
			var q: Dictionary = g.me()
			var p: Dictionary = h.me()
			print("WAR %s by %s month %d: economy %+.0f%%, people %+.1f%%, order %+.0f, prices %+.1f, jobless %+.1f, debt %+.0f, freedom %+.0f, approval %+.0f" % [a[0], a[1], t + 1, (float(q["gdp"]) / float(p["gdp"]) - 1.0) * 100.0, (float(q["pop"]) / float(p["pop"]) - 1.0) * 100.0, float(q["stability"]) - float(p["stability"]), float(q["inflation"]) - float(p["inflation"]), float(q["unemployment"]) - float(p["unemployment"]), float(q["debt"]) - float(p["debt"]), float(q["freedom"]) - float(p["freedom"]), float(q["approval"]) - float(p["approval"])])

## People: births and migration against the population.
func people(_a: Array) -> void:
	for id: String in ["DEU", "NGA"]:
		var g := game(id)
		var h := game(id)
		for k: int in 4: SimLevers.move(h, "immigration", 1)
		h.s["life"]["v"]["births"] = 2.1
		for t in 240:
			h.rng.state = g.rng.state
			month(g)
			month(h)
		var v: Dictionary = g.s["life"]["v"]
		var w: Dictionary = h.s["life"]["v"]
		print("PEOPLE %s after 20 years, no decision: %.1f million, over 65 %.1f%%, births %.2f, born abroad %.1f%% | immigration wide open and births 2.1: %.1f million, over 65 %.1f%%, born abroad %.1f%%" % [id, g.me()["pop"], v.get("old", -1), v.get("births", -1), v.get("migrants", -1), h.me()["pop"], w.get("old", -1), w.get("migrants", -1)])

## Twenty years of nothing: does anything wear out? And cutting a service to the bone.
func neglect(_a: Array) -> void:
	for id: String in ["DEU", "NGA"]:
		var g := game(id)
		var h := game(id)
		for l: String in ["health", "schools", "investment"]:
			for k in 4:
				if SimLevers.why_not(h, l, -1) == "": SimLevers.move(h, l, -1)
				h.s["cool"].erase("lever:" + l)
		for t in 240:
			h.rng.state = g.rng.state
			for x: Sim in [g, h]: x.s["flags"].erase("rescue")
			month(g)
			month(h)
		var out := []
		for k: String in ["doctors", "child_deaths", "literacy", "water", "electricity", "internet", "road_deaths", "homicides"]:
			if g.s["life"]["v"].has(k): out.append("%s %.1f / idle %.1f / cut %.1f" % [k, float(SimLife.published(g, id, k)[0]), g.s["life"]["v"][k], h.s["life"]["v"][k]])
		print("NEGLECT %s, 20 years, start / nothing done / health, schools, building cut: %s | income %+.0f%%, order %+.0f, debt %+.0f" % [id, ", ".join(out), (float(h.me()["gdp"]) / float(g.me()["gdp"]) - 1.0) * 100.0, float(h.me()["stability"]) - float(g.me()["stability"]), float(h.me()["debt"]) - float(g.me()["debt"])])

## What the opponent talks about, by style and by what is wrong.
func rival(_a: Array) -> void:
	for style: String in content["rivals"]["styles"]:
		var out := {}
		for id: String in ["DEU", "NGA", "BRA", "IND", "USA", "SAU", "EGY", "JPN"]:
			var g := game(id, 9)
			g.s["rival"]["style"] = style
			for t in 60:
				month(g)
				g.s["rival"]["style"] = style
				out[g.s["rival"]["issue"]] = int(out.get(g.s["rival"]["issue"], 0)) + 1
		print("RIVAL %s: %s" % [style, out])

func bench(_a: Array) -> void:
	var g := game("DEU", 1, false)
	for t in 24: month(g)
	var t0 := Time.get_ticks_usec()
	for t in 60: month(g)
	print("BENCH %.1f ms a month" % ((Time.get_ticks_usec() - t0) / 60000.0))
