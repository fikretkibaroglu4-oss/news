extends TestCase
## Those who decide besides the player: other governments, the opponent, ministers who may act alone. And what the player is told about it.


func real(id := "FRA", seed_value := 5) -> Sim:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game(id, seed_value)
	return g


func test_governments_have_motives() -> void:
	var deeds := {}
	for id: String in ["UKR", "IRN", "POL", "CUB", "IND", "ETH"]:
		var g := real(id, 8)
		for turn in 48:
			for e: Dictionary in g.s["desk"]:
				if e["id"] in ["demand", "trade_offer", "pact_offer", "foreign_money", "friend_helps"]:
					deeds[e["id"]] = true
					ok(e["why"] != "" and not "{" in String(e["why"]), "%s comes with a motive" % e["id"])
					ok(g.data.has(e["vars"]["other"]), "and from a country")
			g.end_month()
			g.s["over"] = {}
	ok(deeds.size() >= 3, "governments approach the player in several ways (%s)" % [deeds.keys()])
	var g := real()
	ok(SimMinds.options(g, "DEU", 1.0).all(func(o: Array) -> bool: return not o[1] in ["demand", "sanction", "foreign_money"]), "a friend does not threaten")
	SimEffects.shift_rel(g, "FRA", "TUR", -90.0)
	ok(SimMinds.options(g, "TUR", 1.0).any(func(o: Array) -> bool: return o[1] in ["sanction", "foreign_money"]), "an enemy may")


## Sanctions in force when the game begins are there, cost nothing extra, and help when they end.
func test_sanctions_of_2026() -> void:
	var g := real("RUS")
	ok(g.sanctions_by("USA", "RUS") == "USA" and g.sanctions_by("DEU", "RUS") == "DEU" and g.sanctions_by("USA", "CUB") == "USA", "the real sanctions are in force")
	ok(g.sanctions_by("USA", "SYR") == "" and g.sanctions_by("CHN", "RUS") == "", "and no others")
	var before := SimEconomy.sanction_load(g, "RUS") - float(g.s["b"]["RUS"]["sanctions"])
	ok(is_zero_approx(before), "the published figures already hold their cost")
	for id: String in g.data: g.s["links"].erase("sanction:" + Sim.key(id, "RUS"))
	ok(SimEconomy.sanction_load(g, "RUS") - float(g.s["b"]["RUS"]["sanctions"]) < -1.0, "their end is a relief")


func test_the_opponent_plans() -> void:
	var seen := {}
	for k in 4:
		var g := real("DEU", 20 + k)
		for turn in 40:
			var r := SimRival.me(g)
			if r.get("plan", "") != "":
				seen[r["plan"]] = true
				ok(Answers.plan_text(g).length() > 12 and not "{" in Answers.plan_text(g), "the plan can be foreseen")
			g.end_month()
			g.s["over"] = {}
	ok(seen.size() >= 2, "the opponent has more than one idea (%s)" % [seen.keys()])


func test_advice_is_honest() -> void:
	var g := real("ITA")
	var ideas := SimCouncil.proposals(g)
	ok(not ideas.is_empty(), "ministers propose something")
	for x: Dictionary in ideas:
		ok(g.why_not(x["p"]) == "" and x["post"] in SimCabinet.POSTS, "“%s” can be decided" % x["title"])
	for m: String in ["growth", "inflation", "unemployment", "stability", "balance", "approval", "debt"]:
		for x: Dictionary in SimCouncil.toward(g, m):
			ok(SimCouncil.worth(x["effects"], {m: 1.0}) > 0.0, "“%s” helps %s" % [x["title"], m])


func test_ministers_act_within_limits() -> void:
	var g := real("ITA", 3)
	for turn in 12: g.end_month()
	ok(SimCabinet.POSTS.all(func(p: String) -> bool: return not SimCabinet.at(g, p).has("acts")), "nobody acts without being allowed to")
	var acts := 0
	var longest := 0
	g = real("ITA", 3)
	for post: String in SimCabinet.POSTS: SimDelegation.allow(g, post, 1)
	for turn in 24:
		for post: String in SimCabinet.POSTS:
			var x := SimDelegation.intent(g, post)
			ok(x.is_empty() or SimDelegation.cost(x["effects"]) <= 0.0, "no new costs means none")
		var before := 0
		for post: String in SimCabinet.POSTS: before += (SimCabinet.at(g, post).get("acts", []) as Array).size()
		g.end_month()
		g.s["over"] = {}
		var after := 0
		for post: String in SimCabinet.POSTS: after += (SimCabinet.at(g, post).get("acts", []) as Array).size()
		longest = maxi(longest, after - before)
		acts = maxi(acts, after)
		ok(g.decisions_left() == 3, "it costs none of the three decisions")
	ok(acts > 0 and longest <= 1, "they do act, one a month at most (%d)" % acts)
	var good: Array = SimDelegation.toned([{"m": "growth", "shift": 1.0}, {"m": "balance", "shift": -0.5}, {"m": "inflation", "shift": 0.4}], 0.6)
	ok(is_equal_approx(good[0]["shift"], 0.6) and good[1]["shift"] == -0.5 and good[2]["shift"] == 0.4, "less benefit at the same price")


func test_promises_are_remembered() -> void:
	for kept: bool in [true, false]:
		var g := real("DEU", 9)
		var p := {"kind": "statement", "id": "unemployment", "tone": "plain", "target": "", "pledge": true, "words": "We will bring down unemployment.", "label": "Promise: jobs"}
		ok(g.choose(p) == "", "a promise can be made")
		ok(g.why_not(p.merged({"id": "growth"}, true)) != "", "one statement a month")
		g.end_month()
		ok((g.s["pledges"] as Array).size() == 1, "it is written down")
		for turn in 11: g.end_month()
		g.s["over"] = {}
		g.me()["unemployment"] = 1.0 if kept else 12.0
		g.s["month"] = int(g.s["pledges"][0]["due"])
		g.s["report"]["outcomes"] = []
		SimStatement.step(g)
		ok((g.s["pledges"] as Array).is_empty() and g.s["report"]["outcomes"][0]["title"] == ("A promise kept" if kept else "A promise not kept"), "and judged a year later")


## Looking ahead must not change the game, nor give away its dice.
func test_forecasts_leave_no_trace() -> void:
	var g := real("KEN", 4)
	for turn in 3: g.end_month()
	var before := canon(g)
	var f := SimForecast.run(g, 4, 2)
	ok(canon(g) == before, "the game is as it was")
	for m: String in SimForecast.FIGURES: ok(f[m][1] <= f[m][2] and f[m][2] <= f[m][3], "a range for %s" % m)


func test_a_request_can_wait_once() -> void:
	var g := real("FRA", 5)
	for turn in 30:
		var e := {}
		for x: Dictionary in g.s["desk"]:
			if SimDesk.can_wait(g, x): e = x
		if e.is_empty():
			g.end_month()
			g.s["over"] = {}
			continue
		e["wait"] = true
		g.end_month()
		ok(not (g.s["report"]["outcomes"] as Array).any(func(o: Dictionary) -> bool: return o["title"] == e["title"]), "nothing happens yet")
		var again: Array = (g.s["desk"] as Array).filter(func(x: Dictionary) -> bool: return x["id"] == e["id"])
		ok(again.size() == 1 and not SimDesk.can_wait(g, again[0]), "it is back a month later, for the last time")
		return
	ok(false, "no request came")
