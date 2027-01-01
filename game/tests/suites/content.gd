extends TestCase
## Every event, reform and measure runs and fits its country.


func test_all_content_runs() -> void:
	var base := Fixture.countries()
	var c := Fixture.content()
	for eid: String in c["events"]:
		var n: int = c["events"][eid]["options"].size()
		for o in n + 1:
			for tries in 3:
				var g := Sim.new(base, c)
				g.new_game("T07", o * 10 + tries)
				g.s["desk"] = []
				SimDesk.put(g, eid, {"other": "T08", "foe": "T10"})
				var e: Dictionary = g.s["desk"][0]
				ok(not ("{" in String(e["title"]) + String(e["text"]) + String(e["why"])), "%s text is filled" % eid)
				if o < n:
					ok(g.choose({"kind": "event", "id": e["uid"], "option": o}) == "", "%s option %d is choosable" % [eid, o])
				g.end_month()
				for line: Dictionary in g.s["report"]["outcomes"]:
					ok(not ("{" in String(line["title"]) + String(line["text"])), "%s outcome is filled" % eid)
	for pid: String in c["policies"]:
		var g := Sim.new(base, c)
		g.new_game("T04", 3)
		g.s["agenda"] = [pid]
		ok(g.choose({"kind": "policy", "id": pid}) == "", "%s is choosable" % pid)
		g.end_month()
	for aid: String in c["actions"]:
		for tries in 4:
			var g := Sim.new(base, c)
			g.new_game("T04", tries)
			g.resolve_action(aid, "T05")
			ok(not g.s["report"].get("outcomes", []).is_empty(), "%s resolves" % aid)


func test_events_fit_the_country() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	var fits := func(id: String, ev: String) -> bool:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 1)
		g.me()["inflation"] = 6.0
		return SimDesk.all_true(g, content["events"][ev]["when"], id)
	for id: String in ["DEU", "EST", "TUV", "MCO", "SEN"]: ok(not fits.call(id, "central_bank"), "%s has no central bank that sets its rate" % id)
	for id: String in ["USA", "GBR", "KEN", "JPN"]: ok(fits.call(id, "central_bank"), "%s has" % id)
	for id: String in ["LIE", "CHE", "TUV"]: ok(not fits.call(id, "base_offer"), "nobody asks %s for a base" % id)
	var g := Sim.new(d.countries, content)
	g.new_game("PRK", 1)
	ok(not SimDesk.pair_test(g, ["would_ask"], "CAN"), "Canada does not turn to North Korea for help")
	g.new_game("TUV", 1)
	ok(not SimDesk.pair_test(g, ["can_reach"], "USA"), "Tuvalu cannot threaten the United States")
	ok(not "Palestine" in SimText.fill(_as(g, "PSE"), "Air quality in {capital}", {}), "a missing capital is not replaced by the country")


func test_scenarios_fit_the_country() -> void:
	var base := Fixture.countries()
	var c := Fixture.content()
	c["wars"] = []
	base["T04"]["blocs"] = []
	base["T04"]["coastal"] = true
	for seed_value in 12:
		var g := Sim.new(base, c)
		g.new_game("T04", seed_value)
		for i in 24:
			for e: Dictionary in g.s["desk"]:
				ok(not e["id"] in ["deficit_procedure", "nato_target", "opec_quota", "transit_fees"], "%s does not belong here" % e["id"])
				ok(not e["id"] in ["mobilisation", "grid_strikes", "war_front"] or not g.at_war("T04").is_empty(), "%s needs a war" % e["id"])
				ok(not c["events"][e["id"]].has("at"), "%s belongs to named countries" % e["id"])
			g.end_month()
			if not g.s["over"].is_empty():
				break
	for eid: String in c["events"]:
		var ev: Dictionary = c["events"][eid]
		if ev.has("at"):
			ok(String(ev["source"]["date"]) < "2026-01-01" and String(ev["source"]["url"]).begins_with("https://"), "%s was scheduled before the start" % eid)


func test_every_measure_works() -> void:
	var content := Fixture.content()
	for id: String in content["measures"]:
		for way: String in ["up", "down"]:
			if not content["measures"][id].has(way): continue
			for size: float in [0.5, 1.0, 1.5]:
				var g := sim("T04", 6)
				g.me()["debt"] = 20.0
				g.me()["balance"] = 3.0
				var p := {"kind": "own", "id": id, "way": way, "size": size, "words": "Test.", "label": "x"}
				if id == "nuclear_weapons" and way == "down":
					ok(SimOwn.why_not(g, p) != "", "no weapons, nothing to give up")
					continue
				if way == "down" and not SimOwn.exists(g, id) or id == "amnesty":
					ok(SimOwn.why_not(g, p) != "", "%s has nothing to work on here, so it cannot be decided" % id)
					if id == "amnesty": SimLife.of(g)["v"]["battle_deaths"] = 500.0
					else: SimLife.decided(g, {"kind": "own", "id": id, "way": "up"})   # once introduced, it can be ended
				var why := g.choose(p)
				ok(why == "", "%s %s %.1f can be decided: %s" % [id, way, size, why])
				g.end_month()
				ok((g.s["report"]["outcomes"] as Array).any(func(o: Dictionary) -> bool: return o["title"] == content["measures"][id][way]["title"]), "%s %s is reported" % [id, way])
				if g.s["over"].is_empty(): ok(SimOwn.why_not(g, p) != "", "%s rests afterwards" % id)
