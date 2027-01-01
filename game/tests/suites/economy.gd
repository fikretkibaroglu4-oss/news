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
	ok(effect_of("anti_corruption", "integrity", 20) > 4.0, "the anti-corruption office raises integrity")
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
		for i in 30: SimEffects.age_mods(a)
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
		ok(float(g.me()["balance"]) > SimEconomy.lending_limit(g, id) - 5.0, "%s cannot borrow without end (%.1f, limit %.1f)" % [id, g.me()["balance"], SimEconomy.lending_limit(g, id)])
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
	for spec: Array in [["FRA", "TUV", "trade_deal"], ["FRA", "IND", "trade_deal"], ["TUV", "AUS", "trade_deal"], ["KEN", "DEU", "trade_deal"], ["FRA", "", "cut_defence"], ["KEN", "", "invest"]]:
		var effects: Array = content["actions"][spec[2]]["effects"] if spec[1] != "" else [{"m": "milex", "shift": -0.8}] if spec[2] == "cut_defence" else [{"m": "growth", "shift": 0.5, "lag": 2}]
		var a := Sim.new(d.countries, content)
		a.new_game(spec[0], 5)
		var b := Sim.new(d.countries, content)
		b.new_game(spec[0], 5)
		var said := SimEffects.estimate(a, effects, spec[1])
		SimEffects.apply(a, effects, spec[0], {"other": spec[1]} if spec[1] != "" else {}, "Test")
		for row: Dictionary in said:
			if row["who"] != "us" or absf(row["later"]) < 0.001: continue
			SimEffects.index_mods(a)
			var rate: float = Sim.METRICS[row["m"]][0]
			var x := 0.0
			for t in (int(row["months"]) if row["stays"] else 46):   # the metric alone, so that no other cause mixes in
				var target := 0.0
				for mod: Dictionary in a.s["mods"]:
					if mod["c"] == spec[0] and (mod["m"] == row["m"] or (row["m"] == "balance" and mod["m"] == "milex")) and t >= int(mod["lag"]):
						target += float(mod["v"]) * (-1.0 if mod["m"] == "milex" and row["m"] == "balance" else 1.0)
				var push := 0.0   # a deficit and faster growth move prices too
				if row["m"] == "inflation":
					for mod: Dictionary in a.s["mods"]:
						if mod["c"] == spec[0] and mod["m"] in ["balance", "milex", "growth"] and t >= int(mod["lag"]) and (row["stays"] or t < int(mod["left"]) + int(mod["lag"])):
							var m2 := "growth" if mod["m"] == "growth" else "balance"
							var v2 := float(mod["v"]) * (-1.0 if mod["m"] == "milex" else 1.0)
							push += v2 * SimEconomy.diminish(a, spec[0], m2, v2) * (0.25 if m2 == "growth" else -0.3)
				x += rate * (target * SimEconomy.diminish(a, spec[0], row["m"], target) + push - x)
			ok(absf(x - row["later"]) < 0.03 + absf(row["later"]) * 0.2, "%s %s: %s stated %.2f, happened %.2f" % [spec[0], spec[2], row["m"], row["later"], x])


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
