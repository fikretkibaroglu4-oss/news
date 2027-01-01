extends TestCase
## Whether advice fits the country: the circumstances it starts with, how they change, and what nobody knows.

static var _data: CountryData
static var _content := {}


func _real(id: String, seed_value := 5) -> Sim:
	if _data == null:
		_data = CountryData.load_file()
		_content = _data.content()
	var g := Sim.new(_data.countries, _content)
	g.new_game(id, seed_value)
	return g


func _app(id: String) -> Main:
	var g := _real(id)
	var m := Main.new()
	m.sim = g
	for c: String in _data.countries: m.names[c] = _data.countries[c]["name"]
	return m


func _done(m: Main) -> void:
	m.sources.free()
	m.free()


## Every decision says what it is an answer to, in words the game knows.
func test_every_decision_has_a_purpose() -> void:
	_real("DEU")
	var n: Dictionary = _content["needs"]
	for pair: Array in [["lever", "levers"], ["own", "measures"], ["policy", "policies"], ["project", "projects"]]:
		for id: String in _content[pair[1]]:
			ok(n["fits"][pair[0]].has(id), "%s: %s says what it is for" % [pair[0], id])
			var x: Dictionary = n["fits"][pair[0]].get(id, {})
			for part: Dictionary in ([x] if pair[0] in ["policy", "project"] else x.values()):
				for p: String in (part.get("for", []) as Array) + (part.get("hurts", []) as Array): ok(n["problems"].has(p), "%s: %s is a known problem" % [id, p])
				if part.has("grave") or part.has("only"): ok(part.has("for"), id)
	for p: String in n["problems"]:
		ok(n["problems"][p].has("name") and n["problems"][p].has("aim"), p)
		for w: Array in n["problems"][p]["when"]: ok(n["life"].has(w[0]) or w[0] in SimNeeds.SIGNS or w[0] in ["threat", "income", "energy"], "%s: the sign %s is known" % [p, w[0]])
	for k: String in n["life"]: ok(_content["circumstances"]["list"].has(k), "%s has a name and a source" % k)


## In every country, nothing is brought up unasked that answers a problem the country does not have. Checked where advice comes from:
## the ministers, the plans and the short lists.
func test_advice_fits_every_country() -> void:
	var talks := 0
	var i := 0
	for id: String in _everyone():
		var g := _real(id)
		var now := SimNeeds.survey(g)
		i += 1
		var said := SimCouncil.proposals(g) + SimCouncil.toward(g, "stability") + SimCouncil.toward(g, "growth")
		if i % 2 == 0:   # the front page too, and in a country that has slipped into trouble
			g.me()["stability"] = 36.0
			now = SimNeeds.survey(g)
			g.s["agenda"] = SimDesk.make_agenda(g)
			said = SimCouncil.proposals(g)
		for pid: String in SimDesk.suggested(g): said.append({"p": {"kind": "policy", "id": pid}, "title": g.content["policies"][pid]["title"]})
		if i % 9 == 0:
			for aim: String in ["stability", "approval"]: said += SimReason.new(g).plan(g, {aim: 1.0})["steps"]
		for x: Dictionary in said:
			var spec := SimNeeds.spec(g, x["p"]["kind"], x["p"]["id"], SimNeeds.way_of(x["p"]))
			var worst := -1.0
			for p: String in spec.get("for", []): worst = maxf(worst, float(now[p][0]))
			if spec.get("only", false): ok(worst >= SimNeeds.ANSWERS or (spec["for"] as Array).any(func(p: String) -> bool: return SimNeeds.problem(g, p).has("m")), "%s: “%s” has a problem to answer" % [id, x["title"]])
			if spec.get("grave", false): ok(worst >= SimNeeds.GRAVE, "%s: “%s” only in a grave state" % [id, x["title"]])
			for p: String in SimNeeds.hurts(g, x["p"]["kind"], x["p"]["id"], SimNeeds.way_of(x["p"])):
				if not SimNeeds.problem(g, p).has("m") and not p in spec.get("for", []): ok(float(now[p][0]) < SimNeeds.SORE, "%s: “%s” does not add to %s" % [id, x["title"], p])
			if x["p"]["id"] in ["amnesty", "veterans"]:
				talks += 1
				var n: Variant = SimLife.value(g, "battle_deaths")
				ok(n != null and float(n) > 0.0, "%s: talks with armed groups only where they fight" % id)
	ok(talks > 0, "and where they do, somebody proposes it (%d times)" % talks)


func _everyone() -> Array:
	_real("DEU")
	return _data.countries.keys()


## The question that showed the fault, and its relatives, in countries that differ.
func test_answers_stay_with_the_question() -> void:
	for id: String in ["DEU", "JPN", "CAN", "NGA", "COL", "IND", "BRA", "SWE"]:
		var m := _app(id)
		var g := m.sim
		for q: String in ["Should we raise the minimum wage?", "Should we build more social housing?", "Should we hire more police?", "Should we raise the retirement age?", "Should we limit pollution?"]:
			var a: Dictionary = Reader.read(m, q)[0]["answer"]
			ok(not a.is_empty() and not (a["choices"] as Array).is_empty(), "%s: %s" % [id, q])
			if a.is_empty() or (a["choices"] as Array).size() < 2: continue
			var asked: Dictionary = a["choices"][0]["p"]
			var purpose: Array = SimNeeds.spec(g, asked["kind"], asked["id"], SimNeeds.way_of(asked)).get("for", [])
			for x: Dictionary in (a["choices"] as Array).slice(1): ok(SimNeeds.answers(g, x["p"], purpose), "%s, “%s”: “%s” is for the same purpose" % [id, q, x["title"]])
		_done(m)


## Known, known to be none, and unknown are three different things.
func test_unknown_is_not_none() -> void:
	var g := _real("DEU")
	ok(SimLife.value(g, "battle_deaths") == null and float(SimNeeds.survey(g)["fighting"][0]) < 0.0, "no source counts fighting in Germany: unknown, not zero")
	ok(SimLife.has(g, "conscription") == "no" and SimLife.has(g, "nuclear_power") == "no" and SimLife.has(g, "space") == "unknown", "no service, no reactors, and nobody says anything about a space programme")
	ok(SimLife.has(_real("TUR"), "conscription") == "yes" and SimLife.has(_real("ISL"), "conscription") == "unknown", "Turkey has service, and the source is silent on Iceland")
	ok("no source" in SimOwn.why_not(g, {"kind": "own", "id": "space", "way": "down", "size": 1.0}), "what is unknown is called unknown")
	ok(SimLife.value(_real("UKR"), "battle_deaths") == null, "a count of soldiers killed in a war between states is no count of rebels")
	var m := _app("DEU")
	var a: Dictionary = Reader.read(m, "How do I end the insurgency?")[0]["answer"]
	ok("No official source" in a.get("text", "") and "does not mean" in a.get("text", ""), "the advisor says so: %s" % a.get("text", "no answer"))
	_done(m)
	# An invented country without any published fact still plays, and gets advice.
	var t := sim()
	t.content = t.content.duplicate()
	t.content["circumstances"] = {"list": _content["circumstances"]["list"], "countries": {}}
	t.s.erase("life")
	ok((SimLife.of(t)["v"] as Dictionary).is_empty() and not SimCouncil.fitting(t).is_empty(), "without any figures there is still something to advise")
	for i in 6:
		t.s["over"] = {}
		t.end_month()
	ok((SimLife.of(t)["v"] as Dictionary).keys().all(func(k: String) -> bool: return k == "battle_deaths"), "and nothing is made up along the way")


## The starting facts are a beginning, not a verdict.
func test_circumstances_change() -> void:
	var with := _real("NGA")
	var without := _real("NGA")
	for g: Sim in [with, without]: g.s["over"] = {}
	with.choose({"kind": "policy", "id": "cash_transfers", "label": "Cash"})
	with.rng.seed = 3
	SimLife.decided(with, {"kind": "own", "id": "amnesty", "way": "up"})
	for i in 30:
		for g: Sim in [with, without]:
			SimLife.step(g)
			g.s["month"] = int(g.s["month"]) + 1
	ok(float(SimLife.value(with, "battle_deaths")) < float(SimLife.value(without, "battle_deaths")) * 0.75, "an agreement with armed groups lowers the fighting")
	# It can end, and break out.
	var g := _real("COL")
	SimLife.of(g)["v"]["battle_deaths"] = 11.0
	g.me()["stability"] = 60.0
	for i in 12: SimLife.step(g)
	ok(float(SimLife.value(g, "battle_deaths")) == 0.0 and float(SimNeeds.survey(g)["fighting"][0]) == 0.0, "fighting can end, and then it is known to be over")
	ok(SimOwn.why_not(g, {"kind": "own", "id": "amnesty", "way": "up", "size": 1.0}) != "", "after which there is nobody left to talk to")
	var d := _real("DEU")
	d.me()["stability"] = 12.0
	for i in 4: SimLife.step(d)
	ok(float(SimLife.value(d, "battle_deaths")) > 0.0 and not SimNeeds.fit(d, {"kind": "own", "id": "amnesty", "way": "up"}, SimNeeds.survey(d))["state"] == "unknown", "and it can break out in a country that began in peace")
	# What is brought in exists from then on.
	SimLife.decided(d, {"kind": "own", "id": "conscription", "way": "up"})
	ok(SimOwn.exists(d, "conscription"), "service that was introduced can be ended")
	SimLife.decided(d, {"kind": "own", "id": "conscription", "way": "down"})
	ok(SimLife.has(d, "conscription") == "no", "and once ended it is known to be gone")
	# The state survives a save, and a save from before it gets the published start.
	var copy := Sim.new(_data.countries, _content)
	copy.restore(JSON.parse_string(JSON.stringify(d.snapshot())))
	ok(JSON.stringify(SimLife.of(copy)) == JSON.stringify(JSON.parse_string(JSON.stringify(SimLife.of(d)))), "a save keeps it")
	copy.s.erase("life")
	ok(not (SimLife.of(copy)["v"] as Dictionary).is_empty(), "an old save starts from the published facts")


## Twenty years in very different countries: every value stays one that could be published.
func test_circumstances_stay_sane() -> void:
	for id: String in ["DEU", "NGA", "HTI"]:
		var g := _real(id, 8)
		for i in 120:
			g.s["over"] = {}
			g.end_month()
		for k: String in SimLife.of(g)["v"]:
			var v := float(SimLife.value(g, k))
			var start: Variant = SimLife.published(g, id, k)
			ok(is_finite(v) and v >= 0.0 and (not "%" in String(_content["circumstances"]["list"][k][1]) or k in ["household_credit"] or v <= 100.0), "%s %s: %f" % [id, k, v])
			if start != null and float(start[0]) > 1.0 and k != "battle_deaths": ok(v > float(start[0]) * 0.4 and v < float(start[0]) * 2.5, "%s %s moved from %s to %.1f in ten years" % [id, k, start[0], v])
