extends TestCase
## Relations, trade, wars and attacks.


func test_the_world_stays_believable() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("SWE", 6)
	for turn in 120:
		g.end_month()
		g.s["over"] = {}
	# Far inside the limits the engine enforces: the world as a whole must stay believable after ten years.
	for spec: Array in [["growth", -1.0, 6.0], ["inflation", 0.0, 12.0], ["unemployment", 1.0, 20.0], ["debt", 5.0, 160.0], ["balance", -9.0, 5.0], ["approval", 25.0, 70.0]]:
		var all: Array = g.s["c"].values().map(func(c: Dictionary) -> float: return float(c[spec[0]]))
		all.sort()
		ok(all[all.size() / 2] > spec[1] and all[all.size() / 2] < spec[2], "the typical country has believable %s (%.1f)" % [spec[0], all[all.size() / 2]])


func test_diplomacy_reacts() -> void:
	var g := sim("T04", 9)
	var r0 := g.rel("T04", "T05")
	g.resolve_action("sanctions", "T05")
	ok(g.rel("T04", "T05") < r0 - 20.0, "sanctions sour relations")
	ok(g.sanctions_by("T04", "T05") == "T04" and SimEconomy.sanction_load(g, "T05") > 0.0 and SimEconomy.sanction_load(g, "T04") > 0.0, "sanctions cost both sides")
	g.resolve_action("lift_sanctions", "T05")
	ok(g.sanctions_by("T04", "T05") == "", "sanctions can be lifted")
	SimWorld.start_war(g, "T04", "T05", "test")
	ok("T05" in g.at_war("T04"), "war starts")
	SimWorld.end_war(g, "T04", "T05", "test")
	ok(g.at_war("T04").is_empty(), "war ends")


## Relations at the start follow the sources: alliances, rivalries and how countries vote.
func test_relations() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("FRA", 1)
	for spec: Array in [["FRA", "DEU", 45, 101], ["USA", "GBR", 35, 101], ["USA", "JPN", 30, 101], ["USA", "KOR", 30, 101], ["FRA", "RUS", -101, -10], ["USA", "IRN", -101, -30], ["IND", "PAK", -101, -20], ["ISR", "IRN", -101, -40],
			["CHN", "TWN", -101, -15], ["PRK", "KOR", -101, -20], ["RUS", "UKR", -101, -60], ["RUS", "BLR", 30, 101], ["COD", "RWA", -101, -20], ["THA", "KHM", -101, 0], ["SWE", "NOR", 35, 101]]:
		var r := g.rel(spec[0], spec[1])
		ok(r >= spec[2] and r <= spec[3], "%s and %s stand at %d, expected %d to %d" % [spec[0], spec[1], r, spec[2], spec[3]])
		ok(is_equal_approx(r, g.rel(spec[1], spec[0])), "relations are mutual")
	for id: String in d.countries:
		for other: String in ["USA", "CHN", "KEN"]:
			if id != other: ok(is_finite(g.rel(id, other)) and absf(g.rel(id, other)) <= 100.0, "%s and %s have a relation" % [id, other])


## A slump abroad reaches the countries that sell there, and sanctions hurt most between close partners.
func test_trade_ties() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("AUS", 1)
	var calm := SimEconomy.partners(g, "AUS")
	g.s["c"]["CHN"]["growth"] = -6.0
	ok(SimEconomy.partners(g, "AUS") < calm - 0.5, "Australia feels a Chinese slump")
	ok(absf(SimEconomy.partners(g, "MEX")) < 0.6, "Mexico, which sells elsewhere, hardly does")
	ok(g.trade_share("MEX", "USA") > 40.0 and g.trade_share("MEX", "KEN") <= 1.0, "trade shares follow the published figures")


## What the briefing says about quarrels, dams and detentions has to fit the two countries.
func test_disputes_and_rivers() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("FRA", 1)
	for p: Array in [["ISR", "PSE", -50], ["DZA", "MAR", -30], ["SRB", "XKX", -30], ["ARM", "AZE", -5], ["UKR", "BLR", -30], ["IND", "CHN", 0], ["VEN", "GUY", -30], ["ETH", "ERI", -30]]:
		ok(g.rel(p[0], p[1]) <= float(p[2]), "%s and %s are at odds: %d" % [p[0], p[1], roundi(g.rel(p[0], p[1]))])
	ok("SDN" in d.countries["EGY"]["upstream"] and "ETH" in d.countries["SDN"]["upstream"] and "TUR" in d.countries["SYR"]["upstream"], "great rivers flow the right way")
	ok(not "ISR" in d.countries["PSE"]["upstream"] and not "KHM" in d.countries["THA"]["upstream"], "no dams where no river arrives")
	ok(not d.countries["BGR"]["own_money"] and d.countries["SWE"]["own_money"], "Bulgaria uses the euro")


func test_the_player_can_be_attacked() -> void:
	var g := sim("T04", 2)
	var foe: String = g.data["T04"]["neighbors"][0]
	SimEffects.shift_rel(g, "T04", foe, -90.0)
	g.s["c"][foe]["gdp"] = 50000.0
	g.s["c"][foe]["milex"] = 5.0
	g.s["wars"] = []
	var warned := -1
	var hit := -1
	for i in 120:
		SimEffects.shift_rel(g, "T04", foe, -5.0)
		g.end_month()
		if not g.s["over"].is_empty(): g.continue_as_successor()
		if warned < 0 and (g.s["desk"] as Array).any(func(e: Dictionary) -> bool: return e["id"] == "troops_massing"): warned = i
		if foe in g.at_war("T04"):
			hit = i
			break
	ok(hit > 0 and warned >= 0 and warned < hit, "a hostile neighbour attacks, after a warning")
	ok(SimWar.of(g, foe).get("b", "") == "T04" and g.invaded("T04"), "and counts as the attacker")
	# Allies count for the side that was attacked.
	var alone := SimWorld.war_strength(g, "T04", foe)
	var friend: String = g.data.keys().filter(func(id: String) -> bool: return not id in ["T04", foe] and g.at_war(id).is_empty())[0]
	g.s["c"][friend]["gdp"] = 20000.0
	g.s["c"][friend]["milex"] = 4.0
	g.s["links"]["defence:" + Sim.key("T04", friend)] = {"by": friend, "since": 0}
	ok(SimWorld.war_strength(g, "T04", foe) > alone * 1.05, "a pact brings help when you are attacked")


func test_wars_can_be_won() -> void:
	var g := sim("T04", 4)
	var foe: String = g.data["T04"]["neighbors"][0]
	g.s["wars"] = []
	g.me()["gdp"] = 9000.0
	g.me()["milex"] = 5.0
	g.s["c"][foe]["gdp"] = 300.0
	SimWorld.start_war(g, "T04", foe, "test")
	SimWar.give(g, foe, "stance", 2)
	SimWar.give(g, foe, "level", 1)
	ok((g.s["mods"] as Array).any(func(m: Dictionary) -> bool: return m.get("lever", "") == "war"), "the war effort is paid for")
	var n := 0
	while foe in g.at_war("T04") and n < 60:
		SimWorld.step(g)
		n += 1
	ok(n < 36, "a far stronger army wins within three years (%d months)" % n)
	ok(not (g.s["mods"] as Array).any(func(m: Dictionary) -> bool: return m.get("lever", "") == "war"), "the war effort ends with the war")
	ok((g.s["queue"] as Array).any(func(q: Dictionary) -> bool: return q["id"] == "peace_terms"), "the winner sets the terms")
	var people := float(g.s["c"][foe]["pop"]) + float(g.me()["pop"])
	SimWar.take_land(g, "T04", foe)
	ok(absf(float(g.s["c"][foe]["pop"]) + float(g.me()["pop"]) - people) < 0.01 and g.s["held"].size() == 1, "land changes hands with its people")


func test_gestures_wear_off() -> void:
	var g := sim("T04", 4)
	var visit: Array = g.content["actions"]["visit"]["effects"]
	var first: float = g.applause(visit).filter(func(e: Dictionary) -> bool: return e.get("m", "") == "approval")[0]["now"]
	g.s["stage"] = 3.0
	ok(float(g.applause(visit).filter(func(e: Dictionary) -> bool: return e.get("m", "") == "approval")[0]["now"]) < first * 0.3, "the fourth visit impresses nobody")
	for i in 60:
		var c: Dictionary = g.s["c"]["T04"]
		for goal: Dictionary in SimPolitics.goals_to_add(g):
			ok(not (float(c[goal["m"]]) < float(goal["v"]) if goal["op"] == "<" else float(c[goal["m"]]) > float(goal["v"])), "no promise is offered that is kept already: " + goal["title"])
		g.end_month()
		if not g.s["over"].is_empty(): g.continue_as_successor()
