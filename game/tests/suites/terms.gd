extends TestCase
## The contract between the language model's side and the simulation (docs/ai-interface.md): laws and agreements in terms, with the real countries.
## If a change in the simulation breaks one of these, an act, a field or a function of the interface means something else now.

static var _real: CountryData


func _play(id := "DEU") -> Sim:
	if _real == null: _real = CountryData.load_file()
	var g := Sim.new(_real.countries, _real.content())
	g.new_game(id, 7)
	return g


func _act(g: Sim, line: String) -> Dictionary: return Terms.act(g, Terms.line(line))


func _law(g: Sim, lines: Array, title := "My law") -> Dictionary:
	return {"kind": "made", "id": "made:%s" % title, "title": title, "words": title, "label": title, "acts": lines.map(func(l: String) -> Dictionary: return _act(g, l))}


func _sum(list: Array, m: String) -> float:
	var v := 0.0
	for e: Dictionary in list: if e.get("m", "") == m and not e.has("to"): v += float(e.get("shift", 0.0)) + float(e.get("now", 0.0))
	return v


func test_amounts_are_read_as_people_write_them() -> void:
	for x: Array in [["200 dollars a month", 2400.0, true], ["$1,500", 1500.0, false], ["30k dollars a year", 30000.0, true], ["2 billion dollars", 2e9, false], ["3.5 million dollars", 3.5e6, false], ["half a million dollars", 5e5, false],
			["twelve dollars an hour", 20400.0, true], ["$2bn", 2e9, false], ["five hundred dollars", 500.0, false], ["a hundred dollars a week", 5200.0, true], ["3 dollars a night", 1095.0, true], ["1.000 euros", 1.13, false]]:
		var a := Terms.amount(x[0])
		near(float(a.get("v", -1.0)), x[1], x[0], 1.0)
		ok(a.get("yearly", false) == x[2], x[0] + ": a year or once")
	near(float(Terms.amount("100 euros")["v"]), 113.0, "other currencies are turned into dollars", 0.01)
	for x: Array in [["5 percent", 0.05], ["12.5%", 0.125], ["half", 0.5], ["a third", 0.333], ["a tenth", 0.1]]: near(float(Terms.amount(x[0]).get("rate", -1.0)), x[1], x[0])
	for t: String in ["", "a lot", "enough", "whatever it takes"]: ok(Terms.amount(t).is_empty(), "no amount in “%s”" % t)


func test_times_are_read_as_people_write_them() -> void:
	var g := _play()
	for x: Array in [["five years", 60], ["18 months", 18], ["a year", 12], ["2030", 48], ["March 2028", 26], ["two weeks", 1], ["the first two years", 24]]: ok(Terms.months(g, x[0]) == x[1], "%s is %d" % [x[0], Terms.months(g, x[0])])
	ok(Terms.months(g, "everyone has one") == -1, "an aim is no date")


## What the model worked out is allowed. What it made up is marked.
func test_numbers_nobody_wrote_are_found() -> void:
	var said := "Every student gets two hundred euros a month, from 2028"
	ok(Terms.unfounded(Terms.line("pay | who: students | sum: 250 euros a month"), said).size() == 1, "a made-up sum is noticed")
	ok(Terms.unfounded(Terms.line("pay | who: students | what: living costs | start: 2028"), said).is_empty(), "a word of its own is no mistake")


func test_words_lead_to_the_groups_and_subjects_of_the_game() -> void:
	var g := _play()
	for x: Array in [["groups", "nurses", "nurses"], ["groups", "every farmer", "farmers"], ["things", "rents", "rents"]]:
		ok(Terms.find(g, x[0], x[1])[0] == x[2] or SimMade.society(g)[x[0]].has(Terms.find(g, x[0], x[1])[0]), "%s is known" % x[1])
	ok(Terms.find(g, "things", "glockenspiels")[0] == "", "what nobody prepared is left open, for the model")


## Sums are worked out from the country, not from a list.
func test_a_law_costs_what_it_would_cost_here() -> void:
	var line := "pay | who: students | sum: 200 dollars a month"
	var rich := _play("DEU")
	var poor := _play("NGA")
	var a := SimMade.cost(rich, [_act(rich, line)])
	var b := SimMade.cost(poor, [_act(poor, line)])
	var people := float(rich.me()["pop"]) * 1e6 * float(SimMade.group(rich, "students")["share"]) / 100.0
	near(float(a["out"]), people * 2400.0 / (float(rich.me()["gdp"]) * 1e9) * 100.0, "heads times sum, as a share of GDP", 0.0001)
	ok(float(b["out"]) > float(a["out"]) * 10.0, "the same sum weighs far more in a poor country")
	var c := SimMade.cost(rich, [_act(rich, line.replace("200", "400"))])
	near(float(c["out"]), float(a["out"]) * 2.0, "twice the sum, twice the bill", 0.0001)
	ok(_sum(SimMade.effects(rich, [_act(rich, line)]), "balance") < 0.0, "and the budget feels it")


func test_a_source_of_money_gives_only_what_it_has() -> void:
	var g := _play()
	var small := SimMade.cost(g, [_act(g, "pay | who: students | sum: 20 dollars a month | fund: tax on luxury goods")])
	var large := SimMade.cost(g, [_act(g, "pay | who: pensioners | sum: 2000 dollars a month | fund: tax on luxury goods")])
	near(float(small["short"]), 0.0, "a small law is covered")
	ok(float(large["short"]) > 1.0, "a tax on yachts does not pay for every pension")
	ok(SimMade.yielded(1.0, 0.6) > SimMade.yielded(1.0, 0.2) and SimMade.yielded(1.0, 0.95) < SimMade.yielded(1.0, 0.6), "the highest rate does not bring in the most")


func test_a_law_can_be_made_kept_changed_and_ended() -> void:
	var g := _play("SAU")   # where nobody votes it down
	var p := _law(g, ["pay | who: students | sum: 200 dollars a month | fund: tax on luxury goods"], "Money for students")
	ok(g.choose(p) == "", "it can be put to the cabinet")
	g.rng.seed = 3
	g.end_month()
	ok(SimMade.all(g).size() == 1, "it is in force")
	ok(not (g.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m.get("law", "") == p["id"]).is_empty(), "and at work")
	ok(g.why_not(p) != "", "it cannot be passed twice")
	var was: float = float(SimMade.cost(g, SimMade.all(g)[0]["acts"])["out"])
	SimMade.amend(g, p["id"], "grow")
	near(float(SimMade.cost(g, SimMade.all(g)[0]["acts"])["out"]), was * 1.25, "a quarter more", 0.001)
	var back: Dictionary = JSON.parse_string(JSON.stringify(g.snapshot()))
	var h := Sim.new(g.data, g.content)
	h.restore(back)
	ok(SimMade.all(h).size() == 1, "a saved game keeps it")
	h.end_month()
	ok(h.choose({"kind": "made", "way": "end", "id": p["id"], "title": p["title"], "acts": p["acts"], "words": "", "label": "End"}) == "", "it can be ended")
	h.end_month()
	ok(SimMade.all(h).is_empty() and (h.s["mods"] as Array).all(func(m: Dictionary) -> bool: return m.get("law", "") != p["id"]), "and then it is gone")


func test_a_law_runs_out_and_comes_back_to_the_desk() -> void:
	var g := _play("SAU")
	SimMade.enact(g, _law(g, ["pay | who: farmers | sum: 50 dollars a month | fund: tax on cars | end: two years"], "Farm money"), 1.0)
	g.s["month"] = int(g.s["month"]) + 14
	var got := SimMade.echoes(g).map(func(x: Dictionary) -> String: return x["id"])
	ok("law_dry" in got, "a tax that pays for a law is avoided in time (%s)" % [got])
	g.s["month"] = int(g.s["month"]) + 12
	SimMade.step(g)
	ok(SimMade.all(g).is_empty(), "a law for two years ends after two years")


func test_every_event_about_a_law_can_be_answered() -> void:
	for id: String in ["law_protest", "law_more", "law_costly", "law_dry", "law_copied"]:
		for i in 3:
			var g := _play("SAU")
			var p := _law(g, ["pay | who: farmers | sum: 50 dollars a month | fund: tax on cars"], "Farm money")
			SimMade.enact(g, p, 1.0)
			g.s["queue"].append({"id": id, "at": int(g.s["month"]) + 1, "vars": {"law": p["id"], "law_title": "Farm money", "group": "drivers", "motive": "It costs them."}})
			g.end_month()
			var e: Array = (g.s["desk"] as Array).filter(func(x: Dictionary) -> bool: return x["id"] == id)
			ok(e.size() == 1, id + " is on the desk")
			if e.is_empty() or i >= (g.content["events"][id]["options"] as Array).size(): continue
			ok(g.choose({"kind": "event", "id": e[0]["uid"], "option": i}) == "", "%s, answer %d" % [id, i])
			ok(not "{" in SimText.fill(g, g.content["events"][id]["title"] + g.content["events"][id]["text"], e[0]["vars"]), id + " has all its words")
			g.end_month()


## Every kind of measure, on every subject, for every group, in very different countries: sizes stay sane and nothing breaks.
func test_any_combination_has_sane_effects() -> void:
	for id: String in ["DEU", "NGA", "TUV", "USA", "PRK"]:
		var g := _play(id)
		var worst := {}
		var ban := {}   # to forbid all banks or all elections is a disaster, and meant to be one
		for d: String in SimMade.DO:
			for t: String in SimMade.society(g)["things"]:
				var a := {"do": d, "what": t, "who": "farmers", "about": "", "size": 1.0, "months": 0, "fund": {"by": "tax", "what": "land"}, "said": "", "sense": {}}
				for e: Dictionary in SimMade.effects(g, [a]):
					if not is_finite(float(e["shift"])): ok(false, "%s %s %s has no size" % [id, d, t])
					var to: Dictionary = ban if d in ["ban", "allow"] else worst
					to[e["m"]] = maxf(float(to.get(e["m"], 0.0)), absf(float(e["shift"])))
				var c := SimMade.chance(g, [a])
				if c < 0.0 or c > 1.0: ok(false, "%s %s has a chance of %s" % [d, t, c])
		for m: String in worst: ok(float(worst[m]) < {"balance": 12.0, "approval": 16.0, "growth": 3.0, "inflation": 7.0, "unemployment": 4.0}.get(m, 14.0), "%s: one law moves %s by %.1f at most" % [id, m, worst[m]])
		for m: String in ban: ok(float(ban[m]) < {"growth": 10.0, "unemployment": 8.0, "inflation": 20.0, "freedom": 45.0}.get(m, 32.0), "%s: a ban moves %s by %.1f at most" % [id, m, ban[m]])


# --- Agreements ---------------------------------------------------------------------------

func _table(g: Sim, id: String, give: Array, get_: Array) -> Dictionary:
	return {"with": id, "give": give.map(func(l: String) -> Dictionary: return _act(g, l)), "get": get_.map(func(l: String) -> Dictionary: return _act(g, l)), "months": 0}


func test_more_is_worth_more_to_them() -> void:
	var g := _play()
	var last := -INF
	for v: String in ["10 million", "100 million", "1 billion", "5 billion"]:
		var w: float = SimPact.weigh(g, _table(g, "KEN", ["money | sum: %s dollars" % v], ["reform | what: free the press"]))["total"]
		ok(w > last, "%s is worth more than less" % v)
		last = w
	ok(float(SimPact.worth(g, "USA", _act(g, "money | sum: 1 billion dollars"), true)["v"]) < float(SimPact.worth(g, "KEN", _act(g, "money | sum: 1 billion dollars"), true)["v"]), "a billion is more to Kenya than to the United States")


func test_what_cannot_be_promised_is_said() -> void:
	var g := _play()
	ok("European Union" in SimPact.check(g, _table(g, "TUR", ["trade"], []))["barred"], "Germany does not set its own tariffs")
	ok(SimPact.check(g, _table(g, "KEN", ["supply | what: oil"], []))["barred"] != "", "nobody sells oil they do not have")
	ok(SimPact.check(g, _table(g, "KEN", ["money"], []))["gaps"].size() == 1, "an open sum is asked for")


## What they ask for, they sign. Otherwise a counter-offer would be a lie.
func test_a_counter_offer_is_meant() -> void:
	var asked := 0
	for id: String in ["DEU", "BRA", "IND"]:
		var g := _play(id)
		for other: String in ["KEN", "POL", "VNM", "EGY", "CHL", "TUR", "JPN", "RUS"]:
			if other == id: continue
			for want: String in ["visas", "backing | what: our seat in the council", "research | what: batteries", "supply | what: copper", "prisoners | what: our journalists", "reform | what: fewer border checks"]:
				g.s["talks"] = {}
				var t := _table(g, other, ["money | sum: 1 million dollars"], [want])
				if SimPact.check(g, t)["barred"] != "": continue
				var r := SimPact.reply(g, other, {"kind": "propose", "table": t})
				if (r["asked"] as Dictionary).is_empty(): continue
				asked += 1
				var back := SimPact.reply(g, other, {"kind": "accept"})
				ok(back["agreed"], "%s with %s: what was asked for is accepted (%s)" % [other, want, back["say"]])
				ok(SimPact.check(g, SimPact.talk(g, other)["table"])["barred"] == "", "and it is possible")
	ok(asked > 20, "there is haggling (%d times)" % asked)


func test_arguments_have_to_be_true() -> void:
	var g := _play()
	var t := _table(g, "KEN", ["money | sum: 1 million dollars"], ["visas"])
	SimPact.reply(g, "KEN", {"kind": "propose", "table": t})
	var before := float(SimPact.talk(g, "KEN")["won"])
	SimPact.reply(g, "KEN", {"kind": "argue", "argument": "past"})
	near(float(SimPact.talk(g, "KEN")["won"]), before, "help that never was counts for nothing")
	SimMemory.tie(g, "KEN", "event", "Help after the flood", [{"rel": 8.0}], true)
	SimPact.talk(g, "KEN")["used"].clear()
	SimPact.reply(g, "KEN", {"kind": "argue", "argument": "past"})
	ok(float(SimPact.talk(g, "KEN")["won"]) > before, "help that was given counts")
	var once := float(SimPact.talk(g, "KEN")["won"])
	SimPact.reply(g, "KEN", {"kind": "argue", "argument": "past"})
	near(float(SimPact.talk(g, "KEN")["won"]), once, "but only once")


func test_patience_ends_and_returns() -> void:
	var g := _play()
	var t := _table(g, "CHN", [], ["reform | what: free elections"])
	var r := {}
	for i in 9:
		r = SimPact.reply(g, "CHN", {"kind": "propose", "table": t})
		if r["over"]: break
	ok(r["over"] and SimPact.closed(g, "CHN") != "", "nobody listens to the same thing for ever")
	g.s["month"] = int(g.s["month"]) + SimPact.REST
	ok(SimPact.closed(g, "CHN") == "", "later they do")


func test_an_agreement_is_signed_kept_and_broken() -> void:
	var g := _play()
	var t := _table(g, "KEN", ["money | sum: 500 million dollars"], ["visas"])
	var p := {"kind": "pact", "id": "pact:KEN", "title": "Agreement with Kenya", "label": "Agreement with Kenya", "table": t, "words": ""}
	ok(float(SimPact.weigh(g, t)["total"]) >= 0.0, "they want it")
	var was := g.rel("DEU", "KEN")
	ok(g.choose(p) == "", "it can be signed: " + g.why_not(p))
	g.end_month()
	ok((g.s.get("pacts", []) as Array).size() == 1, "it is in force")
	ok(g.rel("DEU", "KEN") > was, "and has brought the countries closer")
	var signed := g.rel("DEU", "KEN")
	SimPact.break_off(g, g.s["pacts"][0]["id"], true)
	ok((g.s["pacts"] as Array).is_empty() and g.rel("DEU", "KEN") < signed, "breaking it has a price")
	ok(SimMemory.trust(g, "KEN") <= 0.5, "they remember")


func test_governments_come_with_proposals_of_their_own() -> void:
	var found := 0
	for id: String in ["DEU", "KEN", "VNM", "ARG"]:
		var g := _play(id)
		for i in 10:
			var t := SimPact.proposal(g)
			if t.is_empty(): continue
			found += 1
			ok(SimPact.check(g, t)["barred"] == "" and not (t["give"] as Array).is_empty() and not (t["get"] as Array).is_empty(), "a proposal is possible and goes both ways")
	ok(found > 10, "and there are some (%d of 40)" % found)


## Long games with made laws and agreements give the same result every time, and survive.
func test_long_games_with_own_laws_are_repeatable() -> void:
	var out := []
	for i in 2:
		var g := _play("KEN")
		for n in 30:
			if not g.s["over"].is_empty(): g.continue_as_successor()
			if n % 6 == 0: g.choose(_law(g, ["spend | what: schools | sum: %d million dollars" % (20 + n)], "Schools %d" % n))
			if n % 9 == 1 and SimPact.closed(g, "TZA") == "": g.choose({"kind": "pact", "id": "pact:TZA", "title": "T", "label": "T", "words": "", "table": _table(g, "TZA", ["money | sum: %d million dollars" % (40 + n)], ["visas"])})
			g.end_month()
		out.append(canon(g))
	ok(out[0] == out[1], "the same laws, the same history")
