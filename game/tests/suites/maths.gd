extends TestCase
## Rules that must hold whatever the numbers: units, limits, compounding, probabilities, and forecasts that are as sure as they claim.


func real(id := "FRA", seed_value := 5) -> Sim:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game(id, seed_value)
	return g


func test_a_year_is_a_year() -> void:
	for percent: float in [-20.0, -3.0, 0.0, 2.5, 6.0, 30.0]:
		ok(is_equal_approx(pow(1.0 + SimEconomy.monthly(percent), 12.0), 1.0 + percent / 100.0), "twelve months of %s percent make a year of it" % percent)
	ok(absf(SimEconomy.nominal(2.0, 3.0) - 5.06) < 0.001, "growth and inflation multiply")


## Debt follows from deficits and growth: what the engine books is what the textbook formula gives.
func test_debt_follows_its_formula() -> void:
	for id: String in ["ITA", "JPN", "KEN", "USA"]:
		var g := real(id)
		for turn in 18:
			var before: Dictionary = g.me().duplicate()
			g.end_month()
			g.s["over"] = {}
			var b: Dictionary = g.s["b"][id]
			var usual := 1.0 + SimEconomy.monthly(SimEconomy.nominal(b["growth"], b["inflation"]))
			var slack := clampf(float(b["debt"]) * (1.0 - 1.0 / usual) + float(b["balance"]) / 12.0 / usual, -0.15, 0.15)
			near(SimEconomy.beside(b), slack, "%s: what moves the debt beside the deficit" % id)
			var held := before.duplicate()
			held["balance"] = SimEconomy.steady_balance(before, b)
			near(SimEconomy.debt_in(held, b, 12), float(before["debt"]), "%s: the steady balance holds the debt" % id, 0.05)
			var causes: Dictionary = g.s["report"]["causes"].get("debt", {})
			var other := 0.0
			for k: String in causes:
				if not k in ["Budget deficit", "Budget surplus", "Growth and inflation"]: other += causes[k]
			var wider := 1.0 + SimEconomy.monthly(SimEconomy.nominal(before["growth"], before["inflation"]))
			var deficit := float(causes.get("Budget deficit", causes.get("Budget surplus", 0.0)))
			if is_zero_approx(other) and float(before["growth"]) == float(g.s["report"]["before"]["growth"]) and not causes.is_empty() and not _shocked(g):
				ok(absf((float(before["debt"]) + deficit) / wider + slack - float(g.me()["debt"])) < 0.02, "%s: debt of %.2f" % [id, g.me()["debt"]])


func _shocked(g: Sim) -> bool:   # something changed growth or prices within the month, before debt was worked out
	for m: String in ["growth", "inflation"]:
		for k: String in g.s["report"]["causes"].get(m, {}):
			if not k in SimEconomy.PARTS[m] and k != "Return to normal": return true
	return false


func test_probabilities_are_probabilities() -> void:
	var g := real("BRA")
	for a in range(0, 101, 5):
		g.me()["approval"] = float(a)
		for p: float in [SimPolitics.win_chance(g, "BRA"), g.passing(0.0), g.passing(0.6), g.passing(-0.5)]:
			ok(p > 0.0 and p < 1.0, "approval of %d gives a chance between 0 and 1" % a)
	var last := -1.0
	for a in range(0, 101, 5):
		g.me()["approval"] = float(a)
		var p := SimPolitics.win_chance(g, "BRA")
		ok(p > last, "more approval, better chances")
		last = p
	for id: String in g.data:
		if id == "BRA": continue
		for act: String in ["trade_deal", "defence_pact", "ceasefire"]:
			var p := g.action_chance(act, id)
			ok(p >= 0.03 and p <= 0.97, "%s with %s" % [act, id])
		ok(g.trade_share("BRA", id) >= 0.0 and g.trade_share("BRA", id) <= 100.0, "a share of trade is a percentage")


## More of a good thing never does less, and the whole never exceeds its limit.
func test_measures_add_up_sensibly() -> void:
	var g := real("DEU")
	for m: String in ["growth", "unemployment", "approval", "stability", "balance"]:
		var sign := float(Sim.BETTER[m])
		var last := 0.0
		for i in range(1, 60):
			var sum := sign * i * 0.5
			var got := absf(sum * SimEconomy.diminish(g, "DEU", m, sum))
			ok(got > last - 1e-9 and got <= absf(sum) + 1e-9, "%s: %s of %s" % [m, got, sum])
			last = got
		ok(absf(SimEffects.marginal(g, "DEU", m, sign * 0.01) - sign * 0.01) < 0.002, "a small step counts nearly in full")


## Relations are mutual and the published parts add up to them.
func test_parts_of_relations_add_up() -> void:
	var g := real("POL")
	for id: String in g.data:
		if id == "POL": continue
		var sum := 0.0
		for p: Array in g.rel_parts("POL", id): sum += float(p[1])
		var r := g.rel("POL", id)
		ok(is_equal_approx(r, g.rel(id, "POL")) and absf(r) <= 100.0, "mutual and within limits")
		if absf(r) < 69.0 and not id in g.at_war("POL"): ok(absf(r - sum) < 3.0, "%s: %.1f is explained by %.1f" % [id, r, sum])


## The forecast says eight in ten. Play on with the game's own dice and count.
func test_forecasts_are_as_sure_as_they_say() -> void:
	var inside := 0
	var all := 0
	for spec: Array in [["FRA", 1], ["KEN", 2], ["BRA", 3], ["JPN", 4], ["IND", 5], ["POL", 6], ["EGY", 7], ["CAN", 8]]:
		var g := real(spec[0], spec[1])
		for turn in 2: g.end_month()
		var f := SimForecast.run(g)
		for turn in SimForecast.MONTHS:
			if g.s["over"].is_empty(): g.end_month()
		for m: String in SimForecast.FIGURES:
			all += 1
			inside += int(float(g.me()[m]) >= float(f[m][1]) and float(g.me()[m]) <= float(f[m][3]))
	var share := float(inside) / all
	print("  %d of %d outcomes inside the forecast range" % [inside, all])
	ok(share > 0.6 and share < 0.97, "eight in ten outcomes fall inside (%.2f)" % share)


func test_figures_agree_with_each_other() -> void:
	var g := real("DEU")
	for i in 6: g.end_month()
	g.s["over"] = {}
	var past := Figures.past_size(g, "DEU")
	var rates: Array = g.data["DEU"]["past"]["growth"]
	for i in range(1, past.size()): near((float(past[i]) / float(past[i - 1]) - 1.0) * 100.0, float(rates[i]), "the size of the past follows published growth", 0.001)
	ok(Figures.rank(g, "USA") == 1 and Figures.rank(g, "DEU") in [3, 4], "ranks by size")
	ok(Figures.nth(1) == "1st" and Figures.nth(12) == "12th" and Figures.nth(22) == "22nd" and Figures.nth(111) == "111th", "ordinals")
	var c := g.me()
	near(float(c["gdp"]) * 1000.0 / float(c["pop"]), g.value("income", "DEU"), "income per person", 0.01)
	for m: String in Sim.METRICS: ok(not Figures.behind(g, m).is_empty(), "%s has something behind it" % m)
	# One rate per currency, and the same amount in each.
	for code: String in Fmt.currencies["currencies"]:
		Fmt.currency = code
		ok(Fmt.money(1000.0).begins_with(Fmt.currencies["currencies"][code]["sign"]), "%s has its sign" % code)
	Fmt.currency = "EUR"
	ok(Fmt.money(1000.0) == "€885 billion" and Fmt.money(5000.0) == "€4.42 trillion" and Fmt.money(-20.0) == "−€17.7 billion" and Fmt.per_person(50000.0) == "€44,200", "euros: %s %s %s %s" % [Fmt.money(1000.0), Fmt.money(5000.0), Fmt.money(-20.0), Fmt.per_person(50000.0)])
	Fmt.currency = "JPY"
	ok(Fmt.money(5118.5) == "¥766 trillion" and Fmt.short_money(0.05) == "¥7.5B", "yen: %s %s" % [Fmt.money(5118.5), Fmt.short_money(0.05)])
	Fmt.currency = "USD"
	ok(Fmt.money(999.9) == "$1.00 trillion" and Fmt.money(0.9999) == "$1.0 billion", "rounding at a border: %s %s" % [Fmt.money(999.9), Fmt.money(0.9999)])
