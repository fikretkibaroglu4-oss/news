extends TestCase
## All 196 countries played for months, in four parts.


## Every country can be governed for two years with the real data, and every month offers something to decide.
func test_every_country_plays_1() -> void: _play_group(0)


func test_every_country_plays_2() -> void: _play_group(1)


func test_every_country_plays_3() -> void: _play_group(2)


func test_every_country_plays_4() -> void: _play_group(3)


func _play_group(group: int) -> void:
	var d := CountryData.load_file()
	var content := d.content()
	var n := -1
	var all_quiet := 0
	var played := 0
	for id: String in d.countries:
		n += 1
		if n % 4 != group:
			continue
		var g := Sim.new(d.countries, content)
		g.new_game(id, n)
		ok(not g.s["desk"].is_empty(), "%s has a first decision" % id)
		var quiet := 0
		for i in 24:
			ok(g.s["agenda"].size() >= 4, "%s has reforms to choose from in month %d (%d)" % [id, i, g.s["agenda"].size()])
			quiet += int(g.s["desk"].is_empty())
			for e: Dictionary in g.s["desk"]:
				_check_casting(g, e)
				ok(not "{" in e["title"] + e["text"] + e["why"], "%s %s: text is filled" % [id, e["id"]])
				if g.decisions_left() > 0:
					g.choose({"kind": "event", "id": e["uid"], "option": i % 2})
			g.end_month()
			for m: String in Sim.METRICS:
				ok(is_finite(float(g.me()[m])), "%s %s stays a number" % [id, m])
			if not g.s["over"].is_empty():
				g.continue_as_successor()
		all_quiet += quiet
		played += 1
		ok(quiet >= 1 and quiet <= 18, "%s: some months are quiet, some are not (%d quiet of 24)" % [id, quiet])
	var mean := float(all_quiet) / played
	ok(mean >= 5.0 and mean <= 12.0, "requests interrupt the plan without filling it: %.1f quiet months of 24 on average" % mean)


## An event never names a partner for whom it makes no sense.
func _check_casting(g: Sim, e: Dictionary) -> void:
	var other: String = e["vars"].get("other", "")
	if other == "":
		return
	var pid: String = g.s["player"]
	var cast: String = g.content["events"][e["id"]].get("cast", "")
	if cast != "enemy" and cast != "" and not g.content["events"][e["id"]].get("chained", false):
		ok(not other in g.at_war(pid), "%s: %s does not deal with its enemy %s" % [e["id"], pid, other])
	match String(e["id"]):
		"fishing": ok(g.data[other]["coastal"] and g.data[pid]["coastal"], "fishing needs two coasts: %s, %s" % [pid, other])
		"refugees": ok(g.invaded(other), "refugees leave a country under attack, not %s" % other)
		"transit_fees": ok(g.data[other]["coastal"], "%s has ports" % other)
