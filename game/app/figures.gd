class_name Figures
## What lies behind a figure, one press deeper than the page: amounts in money, yardsticks, and how it compares. Everything here is either
## published or follows from the simulation by arithmetic. Nothing is estimated for show.


## The size of the whole economy of all countries, in billions of US dollars.
static func world(g: Sim) -> float:
	var sum := 0.0
	for id: String in g.s["c"]: sum += float(g.s["c"][id]["gdp"])
	return sum


## Place in a list of all countries by size, 1 is the largest.
static func rank(g: Sim, id: String, m := "gdp") -> int:
	var mine := float(g.s["c"][id][m])
	return 1 + g.s["c"].keys().filter(func(o: String) -> bool: return float(g.s["c"][o][m]) > mine).size()


static func income(g: Sim, id: String) -> String:
	return Fmt.per_person(g.value("income", id))


## "3.1% of the world, 5th of 196"
static func standing(g: Sim, id: String) -> String:
	var share := float(g.s["c"][id]["gdp"]) / world(g) * 100.0
	return "%s of the world, %s of %d" % ["Under 0.1%" if share < 0.1 else Fmt.num(share) + "%", nth(rank(g, id)), g.s["c"].size()]


static func nth(n: int) -> String:
	return "%d%s" % [n, "th" if n % 100 in [11, 12, 13] else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]


## How much prices have risen since the game began, in percent, from the inflation of every month.
static func price_rise(g: Sim) -> float:
	var level := 1.0
	for h: Dictionary in (g.s["history"] as Array).slice(1): level *= 1.0 + SimEconomy.monthly(float(h["inflation"]))
	return (level - 1.0) * 100.0


## The size of the economy at the end of each year from 2016, at today’s prices, worked back from the published growth rates. Null where one is missing.
static func past_size(g: Sim, id: String) -> Array:
	var rates: Array = g.data[id].get("past", {}).get("growth", [])
	var out := []
	out.resize(rates.size())
	var v := float(g.data[id]["start"]["gdp"])
	for i in range(rates.size() - 1, -1, -1):
		out[i] = v
		if rates[i] == null: break
		v /= 1.0 + float(rates[i]) / 100.0
	return out


## Lines of [name, value] for the open figure.
static func behind(g: Sim, m: String) -> Array:
	var id: String = g.s["player"]
	var c := g.me()
	var b: Dictionary = g.s["b"][id]
	var gdp := float(c["gdp"])
	var out := []
	match m:
		"gdp":
			out.append(["Income per person", income(g, id)])
			out.append(["Share of the world", standing(g, id)])
			if int(g.s["month"]) > 0:
				var start := float(g.s["history"][0]["gdp"])
				out.append(["Since January 2026", "%s, %s%%" % [("+" if gdp >= start else "") + Fmt.money(gdp - start), Fmt.signed((gdp / start - 1.0) * 100.0)]])
		"growth":
			out.append(["In money, a year", Fmt.money(gdp - gdp / (1.0 + float(c["growth"]) / 100.0))])
			out.append(["Per person", Fmt.signed(((1.0 + float(c["growth"]) / 100.0) / (1.0 + float(g.data[id]["pop_growth"]) / 100.0) - 1.0) * 100.0) + "%"])
			out.append(["Nominal (with prices)", Fmt.signed(((1.0 + float(c["growth"]) / 100.0) * (1.0 + float(c["inflation"]) / 100.0) - 1.0) * 100.0) + "%"])
			out.append(["Usual pace", Fmt.signed(float(b["growth"])) + "%"])
		"inflation":
			out.append(["Usual rate", Fmt.metric(m, b[m])])
			if int(g.s["month"]) > 0: out.append(["Prices since January 2026", Fmt.signed(price_rise(g)) + "%"])
			if float(c[m]) >= 2.0: out.append(["Prices double in", "%d years" % roundi(log(2.0) / log(1.0 + float(c[m]) / 100.0))])
		"unemployment":
			out.append(["Usual rate", Fmt.metric(m, b[m])])
		"balance":
			out.append(["In money, a year", Fmt.money(gdp * float(c[m]) / 100.0)])
			out.append(["Per person, a year", Fmt.per_person(g.value("income", id) * float(c[m]) / 100.0)])
			var paid: Variant = g.data[id].get("facts", {}).get("levels", {}).get("interest", {}).get("v")
			if paid != null: out.append(["Primary balance", Fmt.metric(m, float(c[m]) + maxf(0.0, float(paid) + SimEconomy.dearer(c, b)))])
			out.append(["Keeps the debt steady", Fmt.metric(m, SimEconomy.steady_balance(c, b))])
			out.append(["Lenders refuse below", Fmt.metric(m, SimEconomy.lending_limit(g, id))])
		"debt":
			out.append(["In money", Fmt.money(gdp * float(c[m]) / 100.0)])
			out.append(["Per person", Fmt.per_person(g.value("income", id) * float(c[m]) / 100.0)])
			var due: Variant = g.data[id].get("facts", {}).get("levels", {}).get("interest", {}).get("v")
			if due != null: out.append(["Interest, a year", Fmt.money(gdp * maxf(0.0, float(due) + SimEconomy.dearer(c, b)) / 100.0)])
			out.append(["At this deficit, in a year", Fmt.metric(m, SimEconomy.debt_in(c, b, 12))])
		"milex":
			out.append(["In money, a year", Fmt.money(gdp * float(c[m]) / 100.0)])
			var spent := func(o: String) -> float: return float(g.s["c"][o]["gdp"]) * float(g.s["c"][o]["milex"])
			out.append(["Rank by money spent", "%s of %d" % [nth(1 + g.s["c"].keys().filter(func(o: String) -> bool: return spent.call(o) > spent.call(id)).size()), g.s["c"].size()]])
		"approval":
			out.append(["Usual level", Fmt.metric(m, b[m])])
			if g.votes(id): out.append(["Chance to win a vote today", Panels.odds(SimPolitics.win_chance(g, id))])
		"stability":
			out.append(["Usual level", Fmt.metric(m, b[m])])
			out.append(["Governments fall below", Fmt.metric(m, SimPolitics.breaking_point(g))])
		_: out.append(["Usual level", Fmt.metric(m, b[m])])
	return out


## The economies next to this one in size. A press opens one.
static func peers(app: Main, id: String) -> Control:
	var g := app.sim
	var ids: Array = g.s["c"].keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return float(g.s["c"][a]["gdp"]) > float(g.s["c"][b]["gdp"]))
	var at := ids.find(id)
	var from := clampi(at - 2, 0, ids.size() - 5)
	var near := ids.slice(from, from + 5)
	var most := float(g.s["c"][near[0]]["gdp"])
	return Rows.group(near.map(func(o: String) -> Control:
		var c: Dictionary = g.s["c"][o]
		var line := UI.hbox(UI.S2, [UI.text(app.names[o], "Headline" if o == id else "Body"), UI.text("%s, %s%%" % [Fmt.short_money(float(c["gdp"])), Fmt.signed(float(c["growth"]))], "Callout", "label" if o == id else "secondary", false)])
		var cell := Rows.Cell.new(UI.hbox(UI.S3, [Flag.new(o, 18.0), UI.vbox(4, [line, Rows.Meter.new(float(c["gdp"]) / most, o == id)])]), "Row", 12, 7)
		cell.accessibility_name = "%s, %s, economy of %s, growth %s percent" % [app.names[o], nth(ids.find(o) + 1), Fmt.money(float(c["gdp"])), Fmt.signed(float(c["growth"]))]
		Panels._points_to(app, cell, o)
		cell.pressed.connect(func() -> void: app.open_country(o))
		return cell))
