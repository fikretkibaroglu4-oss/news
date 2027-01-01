extends TestCase
## Money, standing policies and whether stated effects come true.


## Same seed with and without an act; the difference must point the way the text says.
func effect_of(policy: String, metric: String, months: int) -> float:
	var total := 0.0
	for k in 6:
		# No random events: they would strike the two runs differently and blur the comparison.
		var c := Fixture.content()
		c["events"] = {}
		var a := Sim.new(Fixture.countries(), c)
		var b := Sim.new(Fixture.countries(), c)
		a.new_game("T04", 40 + k)
		b.new_game("T04", 40 + k)
		SimEffects.index_mods(a)
		SimEffects.apply(a, a.content["policies"][policy]["effects"].filter(func(e: Dictionary) -> bool: return not e.has("event")), "T04", {}, policy)
		for i in months:
			for g: Sim in [a, b]:
				if not g.s["over"].is_empty(): g.continue_as_successor()   # the country goes on, so both are compared at the same date
				g.end_month()
		total += float(a.me()[metric]) - float(b.me()[metric])
	return total / 6.0


func test_policies_do_what_they_say() -> void:
	ok(effect_of("tighten_money", "inflation", 12) < -0.8, "hard money lowers inflation")
	ok(effect_of("tighten_money", "unemployment", 12) > 0.05, "hard money costs jobs")
	ok(effect_of("stimulus", "growth", 8) > 0.5, "stimulus raises growth")
	var debt_cost := effect_of("stimulus", "debt", 14)
	ok(debt_cost > 0.3, "stimulus raises debt (%.2f)" % debt_cost)
	ok(effect_of("spending_cuts", "debt", 20) < -0.5, "cuts lower debt")
	ok(effect_of("anti_corruption", "integrity", 20) > 2.5, "the anti-corruption office raises integrity")
	ok(effect_of("health", "approval", 10) > 1.0, "health care is popular")


## Standing policies: a step is one decision, works until it is taken back, and leaves nothing behind afterwards.
func test_levers() -> void:
	for id: String in Fixture.content()["levers"]:
		var a := sim("T04", 8)
		var b := sim("T04", 8)
		var l: Dictionary = a.content["levers"][id]
		for g: Sim in [a, b]:
			g.s["b"]["T04"]["approval"] = 90.0   # the legislature agrees
			g.s["c"]["T04"]["approval"] = 90.0
			g.content["events"] = {}
		ok(a.choose({"kind": "lever", "id": id, "by": 1}) == "", "%s can be raised" % id)
		ok(a.why_not({"kind": "lever", "id": id, "by": 1}) != "", "%s moves one step a month" % id)
		SimLevers.move(a, id, 1)
		ok(SimLevers.word(a, id, 1) != SimLevers.word(a, id, 0), "%s says where it stands" % id)
		a.unchoose(0)
		a.s["desk"] = []
		b.s["desk"] = []
		for i in 30:
			b.rng.state = a.rng.state   # the same luck every month, so that only the policy differs
			a.end_month()
			b.end_month()
			if not a.s["over"].is_empty() or not b.s["over"].is_empty(): break
		var e: Dictionary = l["effects"][0]
		ok(signf(float(a.me()[e["m"]]) - float(b.me()[e["m"]])) == signf(float(e["shift"])), "%s moves %s the way it says" % [id, e["m"]])
		SimLevers.move(a, id, -1)
		for i in 140: SimEffects.age_mods(a)   # what was built up needs years to wear off
		ok(a.s["mods"].all(func(m: Dictionary) -> bool: return m.get("lever", "") != id), "%s leaves nothing behind" % id)
		for i in SimLevers.REACH: SimLevers.move(a, id, 1)
		ok(SimLevers.why_not(a, id, 1) != "" and SimLevers.why_not(a, id, -1) == "", "%s has an end" % id)


## Goals are the player's: three at most, free to change in the month they are made, at a price later.
func test_levers_show_real_figures() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in d.countries:
		var g := Sim.new(d.countries, content)
		g.s = {"player": id, "levers": {}}
		for l: String in content["levers"]:
			var spec: Dictionary = content["levers"][l]
			var from := SimLevers.origin(g, l)
			if spec.has("level") and from.get("v") != null:
				ok(d.sources.has(from["source"]) and from["status"] in ["verified", "estimated"], "%s %s names its source" % [id, l])
				ok(absf(float(SimLevers.word(g, l, 0).replace("−", "-")) - float((d.countries[id]["facts"]["milex"] if spec["level"] == "milex" else d.countries[id]["facts"]["levels"][spec["level"]])["v"])) < 0.06, "%s %s shows the published figure" % [id, l])
			ok(SimLevers.word(g, l, 1) != "" and SimLevers.word(g, l, -4) != "", "%s %s has a name for every step" % [id, l])


func test_deficits_have_a_limit() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in ["CHE", "FRA", "USA", "KEN", "BGD", "TUV"]:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 2)
		for turn in 30:
			# Spend as much as allowed, on everything that costs money.
			for l: String in content["levers"]:
				for by: int in [-1, 1]:
					var cost := 0.0
					for e: Dictionary in SimLevers.effects(g, l, by):
						if e["m"] == "balance": cost += float(e["shift"])
					if cost < 0.0 and g.decisions_left() > 0: g.choose({"kind": "lever", "id": l, "by": by})
			for p: String in g.s["agenda"]:
				if g.decisions_left() > 0: g.choose({"kind": "policy", "id": p})
			g.end_month()
			if not g.s["over"].is_empty():   # play on, to see where borrowing ends
				g.s["over"] = {}
				SimDesk.prepare(g)
		ok(SimBudget.risk(g, id) > 3.0 or g.s["flags"].has("default"), "%s pays for borrowing without end (%.1f points, balance %.1f)" % [id, SimBudget.risk(g, id), g.me()["balance"]])
	var broke := Sim.new(d.countries, content)
	broke.new_game("FRA", 2)
	var rescued := false
	for turn in 8:
		broke.me()["balance"] = -25.0
		ok(rescued or not SimPolitics.warnings(broke).filter(func(w: Array) -> bool: return "enders" in String(w[0])).is_empty(), "the briefing warns about lenders first")
		broke.end_month()
		broke.s["over"] = {}
		rescued = rescued or not (broke.s["report"]["outcomes"] as Array).filter(func(o: Dictionary) -> bool: return o["title"] == "Lenders stop lending").is_empty()
	ok(rescued, "then they stop")


## What the screen promises is what the engine does: the same country twice, once with the measure and once without.
func test_stated_effects_come_true() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for spec: Array in [["FRA", "TUV", "trade_deal"], ["FRA", "IND", "trade_deal"], ["TUV", "AUS", "trade_deal"], ["KEN", "DEU", "trade_deal"], ["FRA", "", "cut_defence"], ["KEN", "", "invest"], ["IND", "", "schools"], ["USA", "", "income_tax"]]:
		var a := Sim.new(d.countries, content)
		a.new_game(spec[0], 5)
		var b := Sim.new(d.countries, content)
		b.new_game(spec[0], 5)
		var effects: Array = content["actions"][spec[2]]["effects"] if spec[1] != "" else [{"m": "milex", "shift": -0.8}] if spec[2] == "cut_defence" else [{"m": "growth", "shift": 0.5, "lag": 2}] if spec[2] == "invest" else SimLevers.effects(a, spec[2], 1)
		effects = effects.map(func(e: Dictionary) -> Dictionary: return e if e.has("for") or not e.has("shift") else e.merged({"for": 1200}))
		var said := SimEffects.estimate(a, effects, spec[1])
		SimEffects.apply(a, effects, spec[0], {"other": spec[1]} if spec[1] != "" else {}, "Test")
		var far := {}   # figure: the largest difference it ever made
		for g: Sim in [a, b]: g.calm = true
		for t in 130:
			for g: Sim in [a, b]:
				SimEffects.index_mods(g)
				SimEconomy.step(g, spec[0])
				SimEffects.age_mods(g)
			for m: String in Sim.METRICS:
				var v := float(a.me()[m]) - float(b.me()[m])
				if not far.has(m): far[m] = Vector2.ZERO
				far[m] = Vector2(minf(far[m].x, v), maxf(far[m].y, v))
		var sum := {}
		for row: Dictionary in said:
			if row["who"] == "us": sum[row["m"]] = float(sum.get(row["m"], 0.0)) + float(row["later"])
		for row: Dictionary in said:
			if row["who"] != "us" or absf(row["later"]) < 0.15 or row["m"] == "approval" or signf(sum[row["m"]]) != signf(row["later"]): continue
			var got: float = far[row["m"]].y if row["later"] > 0.0 else far[row["m"]].x
			ok(absf(got) > absf(row["later"]) * 0.45 - 0.03 and absf(got) < absf(row["later"]) * 1.9 + 0.1, "%s %s: %s stated %.2f, happened %.2f" % [spec[0], spec[2], row["m"], row["later"], got])


## The same decision has another size in another country, and the reasons can be told.
func test_countries_answer_differently() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	var got := {}
	for id: String in ["DEU", "USA", "IND", "NGA", "SAU", "UKR"]:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 3)
		got[id] = {}
		for l: String in ["income_tax", "sales_tax", "pensions", "support", "schools"]:
			for e: Dictionary in SimLevers.effects(g, l, 1): got[id][l + " " + e["m"]] = float(e["shift"])
			for r: Dictionary in SimImpact.reasons(g, "levers", l, SimLevers.effects(g, l, 1)):
				ok(r["title"] != "" and r["text"] != "" and float(r["by"]) > 0.0, "%s %s: the reason can be told" % [id, l])
	ok(got["NGA"]["income_tax approval"] > got["DEU"]["income_tax approval"] * 0.6, "few Nigerians pay income tax, so fewer mind it")
	ok(got["IND"]["sales_tax approval"] < got["DEU"]["sales_tax approval"] * 1.5, "a tax at the till weighs more where people are poor")
	ok(got["DEU"]["pensions approval"] > got["NGA"]["pensions approval"] * 2.0 and got["DEU"]["pensions balance"] < got["NGA"]["pensions balance"] * 2.0, "pensions matter, and cost, where people are old")
	ok(got["NGA"]["income_tax balance"] < got["DEU"]["income_tax balance"] * 0.8, "a weak state collects less of a tax")
	for k: String in ["income_tax approval", "pensions approval", "schools growth"]:
		var seen := {}
		for id: String in got: seen[snappedf(got[id][k], 0.001)] = true
		ok(seen.size() >= 5, "%s: six countries, %d sizes" % [k, seen.size()])


## A shock does not vanish within a year, and what is built up stays for years after the money stops.
func test_countries_remember() -> void:
	for m: String in ["stability", "integrity", "unemployment"]:
		var a := sim("T04", 3)
		var b := sim("T04", 3)
		for g: Sim in [a, b]:
			g.calm = true
			SimEffects.index_mods(g)
		SimEffects.bump(a, "T04", m, -10.0 if Sim.BETTER[m] > 0 else 5.0, "x")
		var at := absf(float(a.me()[m]) - float(b.me()[m]))
		for t in 24:
			for g: Sim in [a, b]: SimEconomy.step(g, "T04")
		ok(absf(float(a.me()[m]) - float(b.me()[m])) > at * 0.15, "%s: two years later a shock is still felt (%.2f of %.2f)" % [m, float(a.me()[m]) - float(b.me()[m]), at])
	var g := sim("T04", 3)
	SimLevers.move(g, "schools", 1)
	for i in 130: SimEffects.age_mods(g)
	SimLevers.move(g, "schools", -1)
	for i in 40: SimEffects.age_mods(g)
	var left: float = (g.s["mods"] as Array).filter(func(x: Dictionary) -> bool: return x.get("lever", "") == "schools" and x["m"] == "growth").reduce(func(sum: float, x: Dictionary) -> float: return sum + float(x["v"]) * (SimEffects.at_work(x) if int(x["lag"]) <= 0 else 0.0), 0.0)
	ok(left > 0.1, "good schools still pay three years after the money was cut (%.2f)" % left)


## Ten years in which nobody decides anything stay within what real countries have gone through.
func test_untouched_decade_is_plausible() -> void:
	var d := CountryData.load_file()
	var real: Dictionary = Content.read_json("res://tests/ranges.json")["ranges"]
	var g := Sim.new(d.countries, d.content())
	g.new_game("ISL", 7)
	var mean := {}
	for t in 120:
		g.end_month()
		g.s["over"] = {}
		for id: String in g.data:
			for m: String in real: mean[id + m] = float(mean.get(id + m, 0.0)) + float(g.s["c"][id][m]) / 120.0
	for m: String in real:
		var out := []
		var at := 0.0
		for id: String in g.data:
			var v := float(mean[id + m])
			at += v / g.data.size()
			var from := float(g.data[id]["start"][m])
			var low := float(real[m]["decade"][0])
			var high := float(real[m]["decade"][4])
			if (v < low and v < from - 0.5) or (v > high and v > from + 0.5): out.append("%s %.1f from %.1f" % [id, v, from])
		ok(out.size() <= 6, "%s: %d of 196 leave the range of 2000 to 2024, and not toward it: %s" % [m, out.size(), out])
		ok(at > float(real[m]["decade"][1]) and at < float(real[m]["decade"][3]), "%s: the world as a whole stays ordinary (%.1f)" % [m, at])


## Lenders rescue a country once. The second time they stop, the government is gone.
func test_second_default_ends_the_government() -> void:
	var g := Sim.new(Fixture.countries(), Fixture.content())
	g.new_game("T02", 4)
	for i in 60:
		if not g.s["over"].is_empty(): break
		g.me()["balance"] = -40.0
		g.me()["stability"] = 80.0
		SimPolitics.lenders(g)
		g.s["month"] = int(g.s["month"]) + 1
		SimEffects.age_mods(g)
	ok(g.s["over"].get("kind", "") == "ousted", "two defaults in five years end the government")
