extends TestCase
## Elections, parliaments, promises and coups.


func test_elections_happen_in_their_month() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in ["HUN", "FRA", "USA", "BRA", "TUR", "NPL", "UGA"]:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 3)
		var e: Dictionary = d.countries[id]["election"]
		var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
		ok(g.votes(id) and g.months_to_election(id) == at, "%s votes on its published date" % id)
		while int(g.s["month"]) <= at:
			g.me()["approval"] = 90.0
			g.me()["stability"] = 60.0
			ok(g.months_to_election(id) == at - int(g.s["month"]), "%s counts down to the vote" % id)
			g.end_month()
			ok(g.s["report"].has("election") == (int(g.s["report"]["month"]) == at), "%s votes in month %d and no other" % [id, at])
			g.s["over"] = {}
		ok(g.months_to_election(id) == at + int(e["term"]) * 12 - at - 1, "%s looks to the next vote once this one is over" % id)


func test_who_votes() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("FRA", 1)
	for id: String in d.countries:
		var e: Dictionary = d.countries[id]["election"]
		if g.is_democracy(id) and id != "MCO":
			ok(not e.is_empty(), "%s is free, so it votes" % id)
		if not e.is_empty():
			ok(d.sources.has(e["source"]) and e["status"] in ["verified", "estimated"] and e["date"] != "", "%s election names its source" % id)
			ok((int(e["year"]) - 2026) * 12 + int(e["month"]) - 1 >= 0 and int(e["term"]) in range(2, 8), "%s election lies ahead" % id)
	for id: String in ["CHN", "SAU", "PRK", "ERI"]:
		ok(not g.votes(id), "%s has no vote that decides who governs" % id)
	g.s["c"]["TUR"]["approval"] = 44.0
	g.s["c"]["FRA"]["approval"] = 44.0
	ok(SimPolitics.win_chance(g, "TUR") > SimPolitics.win_chance(g, "FRA") + 0.2, "an unfree vote favours the government")
	g.s["c"]["TUR"]["approval"] = 20.0
	ok(SimPolitics.win_chance(g, "TUR") < 0.05, "but it can still be lost")


func test_goals() -> void:
	var g := sim("T04", 8)
	ok(SimPolitics.open_goals(g).size() == 3, "a government starts with three goals")
	var first: String = g.s["goals"][0]["m"]
	var approval := float(g.me()["approval"])
	SimPolitics.drop(g, first)
	ok(SimPolitics.open_goals(g).size() == 2 and float(g.me()["approval"]) == approval, "a new promise can be taken back freely")
	var other: String = SimPolitics.goals_to_add(g).filter(func(x: Dictionary) -> bool: return x["m"] != first)[0]["m"]
	SimPolitics.adopt(g, other)
	SimPolitics.adopt(g, first)
	ok(SimPolitics.open_goals(g).size() == 3 and g.s["goals"][-1]["m"] == other, "another takes its place, and a fourth is refused")
	g.end_month()
	approval = float(g.me()["approval"])
	SimPolitics.drop(g, other)
	ok(is_equal_approx(float(g.me()["approval"]), approval - SimPolitics.DROP_COST), "giving up an older promise costs approval")


## Seats decide how easily bills pass, always add up, and change hands when a government loses.
func test_parliament() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in ["DEU", "USA", "ARG", "IND", "JPN"]:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 3)
		var all := SimParliament.total(g, id)
		var before := g.passing(0.2)
		var gov: Array = g.s["house"][id]["gov"].duplicate()
		for i in gov.size(): g.s["house"][id]["gov"][i] = 1
		ok(g.passing(0.2) >= before, "%s: more seats make bills easier" % id)
		g.s["house"][id]["gov"] = gov
		var old := SimParliament.leader(g, id)
		for outcome: String in ["kept", "apart", "lost"]:
			SimParliament.vote(g, id, outcome)
			ok(SimParliament.total(g, id) == all, "%s: a vote fills every seat (%s)" % [id, outcome])
		ok(SimParliament.leader(g, id) != old, "%s: another party leads after a defeat" % id)
	var us := Sim.new(d.countries, content)
	us.new_game("USA", 5)
	ok(SimParliament.months_to_renewal(us, "USA") == 10, "the midterms are in November 2026")
	var other := -1
	for p: Dictionary in SimParliament.parties(us, "USA"):
		if p["role"] == "opposition": other = p["i"]
	us.me()["approval"] = 55.0
	var chance := us.passing(0.3)
	for i in 30:   # until they agree
		us.s["cool"] = {}
		if not SimParliament.backs(us, "USA", other): SimParliament.seek(us, other)
	ok(SimParliament.backs(us, "USA", other) and us.passing(0.3) > chance, "a party that was won over helps to pass bills")
	ok(us.why_not({"kind": "party", "id": str(other)}) != "", "and is not asked twice")
	us.s["month"] = int(us.s["month"]) + 14
	ok(not SimParliament.backs(us, "USA", other), "the agreement ends after a year")


func test_coups_are_rare() -> void:
	var d := CountryData.load_file()
	var n := 0
	for k in 4:
		var g := Sim.new(d.countries, d.content())
		g.new_game("CHE", 40 + k)
		var seen := {}
		for turn in 36:
			g.end_month()
			g.s["over"] = {}
			for f: String in g.s["flags"]:
				if f.begins_with("coup:"): seen[f] = true
		ok(not seen.has("coup:PSE"), "no army seizes power where there is none")
		n += seen.size()
	ok(n >= 2 and n <= 32, "a few coups a year in the whole world (%.1f in three years)" % (n / 4.0))
