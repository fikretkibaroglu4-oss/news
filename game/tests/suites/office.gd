extends TestCase
## Ministers, the opponent and building projects.


func test_cabinet() -> void:
	var g := sim("T04", 3)
	ok(g.s["cabinet"].size() == 5 and g.s["bench"].size() == 5, "five posts, each with candidates")
	for post: String in SimCabinet.POSTS:
		var spec: Dictionary = g.content["cabinet"]["posts"][post]
		for brief: String in spec["briefs"]:
			g.s["cabinet"][post]["locked"] = 0
			SimCabinet.set_brief(g, post, brief)
			var mine: Array = (g.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m.get("lever", "") == "cabinet:" + post)
			ok(g.s["cabinet"][post]["brief"] == brief and mine.size() <= 4, "%s can work to “%s” without piling up" % [post, brief])
	SimCabinet.set_brief(g, "economy", "save")
	ok(SimCabinet.brief_why_not(g, "economy") != "" or g.s["cabinet"]["economy"]["brief"] == "grow", "a brief stays for a while")
	var old: String = SimCabinet.at(g, "economy")["name"]
	var next: String = g.s["bench"]["economy"][0]["name"]
	ok(g.choose({"kind": "appoint", "id": "0", "target": "economy", "label": "x"}) == "" and g.choose({"kind": "appoint", "id": "1", "target": "economy", "label": "x"}) != "", "one appointment for a post each month")
	g.end_month()
	ok(SimCabinet.at(g, "economy")["name"] == next and next != old, "the new minister takes over")
	g.s["cabinet"]["economy"]["skill"] = 90.0
	var sure := SimCabinet.spread(g, "economy")
	g.s["cabinet"]["economy"]["skill"] = 20.0
	var vague := SimCabinet.spread(g, "economy")
	ok(sure[0] > vague[0] and sure[1] - sure[0] < vague[1] - vague[0], "an able minister delivers more, and more surely")
	g.s["cabinet"]["world"]["loyalty"] = 0.0
	var gone := ""
	for i in 24:
		g.end_month()
		if not g.s["over"].is_empty(): g.continue_as_successor()
		for e: Dictionary in g.s["desk"]:
			if e["id"] == "minister_quits": gone = e["uid"]
		g.s["cabinet"]["world"]["loyalty"] = 0.0
	ok(gone != "", "a disloyal minister offers to resign")


func test_names_are_invented() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in d.countries:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 5)
		var real := ""
		for k: String in ["head_of_state", "head_of_government"]: real += " " + str(d.countries[id].get("facts", {}).get(k, {}).get("v", ""))
		var all: Array = (g.s["cabinet"] as Dictionary).values().map(func(m: Dictionary) -> String: return m["name"]) + [g.s["rival"]["name"]]
		ok(all.all(func(n: String) -> bool: return Array(n.split(" ")).filter(func(p: String) -> bool: return p.length() > 3 and p in real).size() < 2), id + ": nobody carries a real leader’s name")
		ok(all.all(func(n: String) -> bool: return all.count(n) == 1), id + ": no two people share a name")


func test_rival() -> void:
	for id: String in ["T04", "T07"]:
		for move: String in Fixture.content()["rivals"]["moves"]:
			var g := sim(id, 5)
			if SimRival.why_not(g, move) != "": continue
			var was := float(g.s["rival"]["standing"])
			ok(g.choose({"kind": "rival", "id": move, "label": "x"}) == "", "%s can answer with %s" % [id, move])
			SimRival.resolve(g, move)
			ok(absf(float(g.s["rival"]["standing"]) - was) >= 3.0 and SimRival.why_not(g, move) != "", "%s moves the rival and then rests" % move)
	var g := sim("T04", 5)
	g.s["rival"]["standing"] = 30.0
	var calm := SimPolitics.win_chance(g, "T04")
	g.s["rival"]["standing"] = 80.0
	ok(SimPolitics.win_chance(g, "T04") < calm and SimRival.drag(g) < -1.0, "a strong rival makes elections harder")


func test_projects() -> void:
	var g := sim("T04", 8)
	var id: String = SimProjects.offers(g)[0]
	g.me()["debt"] = 20.0
	g.me()["balance"] = 1.0
	ok(g.choose({"kind": "project", "id": id, "label": "x"}) == "", "a project can begin")
	g.end_month()
	var p: Dictionary = g.s["projects"][0]
	var normal := SimProjects.cost(g, p)
	var slow := SimProjects.months_left(g, p)
	SimProjects.set_pace(g, p["uid"], 2)
	ok(SimProjects.cost(g, p) > normal and SimProjects.months_left(g, p) < slow and SimProjects.risk(g, p) > 0.0, "haste costs more and ends sooner")
	for i in 80:
		if g.s["projects"].is_empty(): break
		g.end_month()
		if not g.s["over"].is_empty(): g.continue_as_successor()
	ok(g.s["built"].size() == 1 and not (g.s["mods"] as Array).any(func(m: Dictionary) -> bool: return String(m.get("lever", "")).begins_with("project:")), "it opens, and its bill ends")


func test_ports_stand_at_the_sea() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in d.countries:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 5)
		if "port" in SimProjects.offers(g):
			ok(d.countries[id]["coastal"] and SimProjects.site(g, "port") in content["ports"][id], "%s builds its port in a port city" % id)
	ok(content["ports"]["DEU"].all(func(c: Array) -> bool: return c[0] != "Munich"), "Munich is no port")
