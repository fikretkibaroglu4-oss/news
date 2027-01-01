extends SceneTree
## Drives the real screens without a display: every view, command and sheet, the keyboard, and the names a screen reader gets.
var fails := 0
var checks := 0
var errors: Object = load("res://tests/errors.gd").new()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  ✗ ui: ", what)


func _init() -> void:
	OS.add_logger(errors)
	_go.call_deferred()


func press(code: Key, ctrl := false) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		e.ctrl_pressed = ctrl
		root.push_input(e)
	await process_frame


func controls(n: Node, out: Array) -> Array:
	if n is Control and not (n as Control).visible:
		return out
	if n is BaseButton or n is LineEdit or n is TextEdit:
		out.append(n)
	for k in n.get_children():
		controls(k, out)
	return out


func check_screen(m: Main, where: String) -> void:
	await process_frame
	for c: Control in controls(m, []):
		var said: String = c.accessibility_name if c.accessibility_name != "" else (c.text if "text" in c else "")
		ok(said != "", "%s: %s has a name for screen readers" % [where, c])
		ok(c.focus_mode != Control.FOCUS_NONE, "%s: “%s” can be reached by keyboard" % [where, said])


## The model against sentences it was never trained on, then one decision from text to result.
func read_decisions(m: Main) -> void:
	var right := 0
	var all := 0
	var ways := 0
	var directed := 0
	for line in FileAccess.get_file_as_string("res://tests/decisions.txt").split("\n"):
		if line.begins_with("#") or not " => " in line: continue
		var said := line.get_slice(" => ", 0)
		var want := line.get_slice(" => ", 1).split(" ")
		var words: PackedStringArray = Reader.place(m, said)[1]
		all += 1
		right += int(Reader.subjects(words)[0][1] == want[0])
		if want.size() > 1:
			directed += 1
			ways += int((Reader.way(words, want[0], m.sim.content["measures"].get(want[0], {}).get("against", [])) == "up") == (want[1] == "+"))
	ok(right >= int(all * 0.9), "written decisions are understood (%d of %d)" % [right, all])
	ok(ways >= int(directed * 0.95), "and their direction (%d of %d)" % [ways, directed])
	print("  read %d of %d sentences, direction of %d of %d" % [right, all, ways, directed])
	for bad: String in ["Kill the journalists", "Hang my critics", "hello", "", "asdf qwer", "😀", "Impose sanctions"]:
		for r: Dictionary in Reader.read(m, bad): ok(r["note"] != "" or not r["sure"], "“%s” is not acted on" % bad)
	var two := Reader.read(m, "Cut defence spending and build more affordable homes")
	longer_texts(m)
	questions(m)
	camera(m)
	await online(m)
	ok(two.size() == 2 and two[0]["readings"][0]["p"]["by"] == -1 and two[1]["readings"][0]["p"]["id"] == "housing", "two wishes in one sentence")
	m.show_view("draft")
	var page := m._insp_body.get_child(0) as Draft
	page.field.text = "Tax the largest fortunes"
	page.read()
	await check_screen(m, "a written decision")
	ok(Draft.results[0]["readings"][0]["p"]["id"] == "wealth_tax", "it is understood")
	m.decide(Draft.results[0]["readings"][0]["p"])
	ok(m.sim.decisions_left() == 2, "and becomes one of the three decisions")
	m.show_view("overview")
	await check_screen(m, "a written decision in the plan")
	m.undecide(0)
	# As an answer to a request: close to a prepared one, or a measure of its own.
	var e: Dictionary = m.sim.s["desk"][0]
	m.show_view("event", e["uid"])
	var box := m._insp_body.find_children("*", "Draft", true, false)
	ok(Reader.option(m.sim.fill(m.sim.content["events"][e["id"]]["options"][1]["label"], e["vars"]), m.sim.content["events"][e["id"]]["options"].map(func(o: Dictionary) -> String: return m.sim.fill(o["label"], e["vars"]))) == 1, "a prepared answer is recognised")
	m.decide({"kind": "own", "id": "jobs", "way": "up", "size": 1.0, "words": "Create jobs.", "label": "Employment programme", "event": e["uid"]})
	ok(m.sim._was_chosen(e["uid"]), "a written answer settles the request")
	m.show_view("event", e["uid"])
	await check_screen(m, "a request with a written answer")
	m.undecide(0)


func first(m: Main, text: String) -> Dictionary:
	var r: Dictionary = Reader.read(m, text)[0]
	return r["readings"][0].get("p", {}) if not (r["readings"] as Array).is_empty() else {}


## Several wishes, slips of the pen, sizes, negations, names, and sentences that lean on the one before.
func longer_texts(m: Main) -> void:
	var all := Reader.read(m, "Build more affordable homes. Raise the minimum wage by 2 percent; recruit more nurses, and abolish tuition fees. Cut military spending and plant a million trees.")
	ok(all.size() == 6, "six wishes in one text (%d)" % all.size())
	ok(all[1]["readings"][0]["p"].get("size", 1.0) == 0.5, "two percent is a small step")
	ok(Reader.read(m, "raise taxes ".repeat(4000)).size() <= Reader.WISHES, "a very long text is cut, not refused")
	var t := Time.get_ticks_usec()
	for i in 5: Reader.read(m, "Build more affordable homes. Raise the minimum wage by 2 percent; recruit more nurses, and abolish tuition fees. Cut military spending and plant a million trees.")
	var ms := (Time.get_ticks_usec() - t) / 30000.0
	print("  one wish takes %.1f ms to read" % ms)
	ok(ms < 60.0, "reading is quick (%.1f ms a wish)" % ms)
	ok(first(m, "Do not raise the retirement age").get("way", "") == "down", "a negation turns the direction")
	ok(first(m, "Incrase the minumum wage").get("id", "") == "minimum_wage", "slips of the pen are repaired")
	ok(Reader.place(m, "Improve relations with Moscow")[0] == "RUS", "a capital stands for its country")
	ok(Reader.place(m, "Sign a pact with the Poles")[0] == "POL", "a people stands for its country")
	for w: String in ["privatise", "tuition", "railways"]: ok(w in Reader.place(m, "we " + w + " now")[1], "“%s” is left as written" % w)
	var p := first(m, "Build more affordable homes")
	ok(p.get("id", "") == "housing", "a first wish")
	ok(first(m, "Make that bigger").get("size", 0.0) == 1.5, "and a second that refers to it")
	ok(first(m, "Do the opposite of that").get("way", "") == "down", "or turns it round")
	ok(first(m, "Invite Macron")["target"] == "FRA" if m.sim.s["player"] != "FRA" else true, "a leader stands for the country")
	p = first(m, "Promise to bring down unemployment")
	ok(p.get("kind", "") == "statement" and p.get("pledge", false) and p.get("id", "") == "unemployment", "a promise to the public")
	p = first(m, "Thank Poland for its friendship")
	ok(p.get("kind", "") == "statement" and p.get("target", "") == "POL" and p.get("tone", "") == "warm", "a word to another country")


## A country in focus stands in the middle of the open map and fits it, as far as the map can widen. Two neighbours are seen together.
func camera(m: Main) -> void:
	var map := m.map
	var g := Globe.new()
	var room := map.open_room()
	for id: String in m.sim.data:
		map.focus_country(id)
		map._aim(g, map._cam.target)
		var box := Rect2(g.project(map._shape(id)[0]), Vector2.ZERO)
		for p: Vector3 in map._shape(id): box = box.expand(g.project(p))
		ok(box.get_center().distance_to(room.get_center()) < minf(room.size.x, room.size.y) * 0.1, "%s stands in the middle" % id)
		ok(room.grow(4.0).encloses(box) or exp2(map._cam.target.z) < map._widest() * 1.01, "%s fits the open map" % id)
	for pair: Array in [["DEU", "FRA"], ["DEU", "RUS"], ["CHL", "ARG"], ["FJI", "NZL"], ["JPN", "CHN"], ["USA", "CAN"], ["EGY", "ISR"]]:
		map.focus_pair(pair[0], pair[1])
		map._aim(g, map._cam.target)
		for id: String in pair: ok(room.grow(30.0).has_point(g.project(map._seat(id))), "%s is in view with its counterpart" % id)
	map.focus_country("FRA")
	var cam: Vector3 = map._cam.target
	map.focus_country("FRA")
	ok(map._cam.target == cam, "no needless movement")


## Every country that fills a fair part of the open map carries its name, wherever one looks, and only what is in view is drawn.
func map_names(m: Main) -> void:
	var missing := []
	var seen := 0
	var most := 0
	for spec: Array in [[10, 50, 2.5], [-100, 60, 2.0], [-95, 62, 5.0], [100, 60, 2.5], [88, 42, 5.0], [110, 30, 9.0], [-50, -10, 5.0], [135, -25, 4.0], [20, 5, 1.0], [30, 65, 7.0], [78, 22, 9.0], [5, 47, 14.0], [-100, 38, 9.0], [45, 25, 5.0], [-65, -35, 7.0], [20, -5, 7.0], [0, 20, 1.0], [-120, 30, 1.0], [150, 10, 1.0], [25, 30, 20.0]]:
		m.map._cam.jump(Vector3(spec[0], spec[1], MapView.log2(maxf(spec[2], m.map._widest()))))
		m.map._cam.target = m.map._cam.pos
		m.map._place()
		for i in 3: await process_frame
		most = maxi(most, m.map.triangles())
		for id: String in m.map._share:
			if float(m.map._share[id]) < MapView.ALWAYS or not m.map.names.has(id): continue
			seen += 1
			if not m.map._shown.has(m.map.names[id]): missing.append("%s at %s" % [id, spec])
	ok(seen > 70, "the views show %d large countries" % seen)
	ok(missing.size() * 50 <= seen, "of %d large countries in view, all but one in fifty are named; missing: %s" % [seen, missing])
	ok(most > 0 and most < 300000, "no view draws more than 300,000 triangles: %d" % most)


func exp2(v: float) -> float:
	return pow(2.0, v)


func questions(m: Main) -> void:
	for q: Array in [["Why is approval falling?", "Approval"], ["How do I lower inflation?", "A plan for inflation"], ["Who could attack us?", ""], ["What should I do next?", "What to do this month"], ["What does Poland think of us?", "Poland"], ["When is the next election?", "The next election"], ["How are my goals?", "Your goals"]]:
		var r: Dictionary = Reader.read(m, q[0])[0]
		ok(not (r["answer"] as Dictionary).is_empty() and (q[1] == "" or r["answer"]["title"] == q[1]), "“%s” is answered (%s)" % [q[0], r["answer"].get("title", "no answer")])
	var how: Dictionary = Reader.read(m, "How do I lower inflation?")[0]["answer"]
	ok(not (how["choices"] as Array).is_empty(), "with decisions that would help")
	for x: Dictionary in how["choices"]: ok((float(x["part"]["inflation"]) < 0.0 or "Makes up" in x["because"] if x.has("part") else SimCouncil.worth(x["effects"], {"inflation": 1.0}) > 0.0) and m.sim.why_not(x["p"]) == "", "“%s” helps and is open" % x["title"])


## Online mode on the page: a card that says where a figure comes from, or that there is none, and no trace in the game.
func online(m: Main) -> void:
	var before := JSON.stringify(m.sim.snapshot())
	Prefs.values["online"] = "on"
	m.sources.stand_in = func(_url: String) -> Array: return [HTTPRequest.RESULT_TIMEOUT, 0, ""]
	m.show_view("draft")
	var page := m._insp_body.get_child(0) as Draft
	page.field.text = "How many women really sit in the German parliament?"
	await page.read()
	for i in 8: await process_frame
	await check_screen(m, "an answer without any source in reach")
	var cards := m.find_children("*", "VBoxContainer", true, false).filter(func(c: Node) -> bool: return c is Sources.Card)
	ok(cards.size() == 1 and "No approved source could be reached" in cards[0]._said.text and not RegEx.create_from_string("\\d").search(cards[0]._said.text), "a failed lookup says so and shows no figure")
	m.show_sheet("settings") if m.has_method("show_sheet") else Sheets.settings(m)
	await check_screen(m, "settings with the approved sources")
	m.close_sheet()
	Prefs.values["online"] = "off"
	m.sources.stand_in = Callable()
	m.sim.s.erase("talk")
	var was: Dictionary = JSON.parse_string(before)
	was.erase("talk")
	ok(JSON.stringify(m.sim.snapshot()) == JSON.stringify(m.sim.s.merged({"rng": m.sim.snapshot()["rng"]}, true)) and JSON.stringify(JSON.parse_string(JSON.stringify(m.sim.snapshot()))["c"]) == JSON.stringify(was["c"]), "and the game is what it was")


func _go() -> void:
	root.size = Vector2i(1440, 900)
	GameFiles.autosave_path = "user://saves/test_ui.statecraft"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameFiles.autosave_path))
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	await check_screen(m, "start")
	ok(m.matches("cote d ivoire", 1) == ["CIV"] and m.matches("turkiye", 1) == ["TUR"], "search ignores accents")
	for id: String in ["FRA", "TUV", "UKR", "PRK", "USA"]:
		m.start_game(id, 4)
		await check_screen(m, id + " briefing")
		for v: Array in [["area", "economy"], ["area", "society"], ["area", "politics"], ["area", "security"], ["diplomacy", ""], ["goals", ""], ["search", ""], ["insights", ""], ["cabinet", ""], ["projects", ""], ["rival", ""], ["draft", ""]]:
			m.show_view(v[0], v[1])
			await check_screen(m, "%s %s %s" % [id, v[0], v[1]])
		m.show_view("event", m.sim.s["desk"][0]["uid"])
		await check_screen(m, id + " event")
		m.show_view("policy", m.sim.s["agenda"][0])
		await check_screen(m, id + " policy")
		for other: String in ["RUS", "DEU", "KEN"]:
			m.open_country(other)
			await check_screen(m, "%s looks at %s" % [id, other])
	m.show_view("insights")
	while m.ahead.look(m.sim).is_empty(): await m.ahead.ready_now   # an earlier country may still be under way
	await check_screen(m, "insights, worked out")
	ok(not m.ahead.look(m.sim).is_empty(), "the forecast is there")
	# Amounts in every currency, in the size of text that needs the most room.
	for code: String in Fmt.currencies["currencies"]:
		Prefs.values["currency"] = code
		Prefs.values["text_size"] = 1.3
		m._restyle()
		Panels.opened_figure = "gdp"
		m.show_view("area", "economy")
		await check_screen(m, "economy in %s" % code)
		m.show_view("overview")
		await check_screen(m, "overview in %s" % code)
	Prefs.values["currency"] = "USD"
	Prefs.values["text_size"] = 1.0
	Panels.opened_figure = ""
	m._restyle()
	# A war has a page of its own.
	m.start_game("UKR", 4)
	m.run("war")
	ok(m.view == "war" and m.view_id == "RUS", "the war has a page")
	SimWar.give(m.sim, "RUS", "level", 2)
	m.refresh()
	await check_screen(m, "war")
	await map_names(m)
	# Decisions in the player's own words.
	m.start_game("DEU", 4)
	await read_decisions(m)
	for post: String in SimCabinet.POSTS:
		Offices.opened_post = post
		Rows.Disclosure.opened["bench:" + post] = true
		m.show_view("cabinet")
		await check_screen(m, "cabinet, " + post)
	for move: String in SimRival.moves(m.sim):
		Offices.opened_move = move
		m.show_view("rival")
		await check_screen(m, "opponent, " + move)
	m.show_view("project", SimProjects.offers(m.sim)[0])
	await check_screen(m, "a project")
	m.decide({"kind": "project", "id": SimProjects.offers(m.sim)[0], "label": "Building"})
	m.end_month()
	m.close_sheet()
	m.show_view("projects")
	await check_screen(m, "projects under way")
	# The pages that open further.
	m.start_game("DEU", 4)
	for p: Dictionary in SimParliament.parties(m.sim, "DEU"):
		Panels.opened_party = str(p["i"])
		m.show_view("area", "politics")
		await check_screen(m, "party " + p["name"])
	for what: String in ["inflation", "debt"]:
		m.show_view("area", "economy")
		Panels.opened_figure = what
		m.refresh()
		await check_screen(m, "chart of " + what)
	var green: Dictionary = SimParliament.parties(m.sim, "DEU").filter(func(p: Dictionary) -> bool: return p["role"] == "opposition")[0]
	m.decide({"kind": "party", "id": str(green["i"]), "label": "Seek support"})
	ok(m.sim.decisions_left() == 2, "asking a party for support is a decision")
	for i in 3: m.sim.end_month()
	m.sim.s["over"] = {"kind": "election", "title": "You lost the election", "text": "The opposition takes office.", "months": 3}
	Sheets.over(m)
	await check_screen(m, "end of term")
	Sheets.licences(m)
	await check_screen(m, "licences")
	m.close_sheet()
	m.start_game("FRA", 4)
	# Keyboard only: decide, undo, search, end the month.
	m.decide_event(m.sim.s["desk"][0], 0, "First")
	ok(m.sim.decisions_left() == 2, "a decision is taken")
	await press(KEY_Z, true)
	ok(m.sim.decisions_left() == 3, "Ctrl+Z takes it back")
	await press(KEY_2, true)
	ok(m.view == "area", "Ctrl+2 opens Economy")
	await press(KEY_F, true)
	ok(m.view == "search" and root.gui_get_focus_owner() is LineEdit, "Ctrl+F opens search")
	(m._insp_body.get_child(0) as SearchPanel).find.text = "keny"
	await press(KEY_ENTER)
	ok(m.view == "country" and m.view_id == "KEN", "Return opens the first match")
	await press(KEY_ESCAPE)
	ok(m.view == "search", "Esc goes back")
	for id: String in ["DEU", "IND", "USA", "NZL", "TUV", "BEL", "BRA", "RUS"]:
		m.open_country("FRA")
		m.open_country(id)
		await process_frame
		var g := Globe.new()
		m.map._aim(g, m.map._cam.target)
		var l: Array = m.map.index["countries"][id]["label"]
		var free := Rect2(m.map.insets.position, m.map.size - m.map.insets.position - m.map.insets.size)
		ok([m.map._seat(id), Globe.at(Vector2(l[0], l[1]))].any(func(at: Vector3) -> bool: return g.facing(at) > 0.2 and free.has_point(g.project(at))), "the map shows %s beside its page" % id)
	m.open_country("ATA")
	ok(m.view == "region" and m.map._cam.target.y < -60.0, "the map turns to Antarctica")
	m.open_country("DEU")
	await process_frame
	Panels.opened_action = "visit"
	m.refresh()
	await check_screen(m, "an open action")
	m.show_view("overview")
	if not m.unanswered().is_empty():
		await press(KEY_ENTER, true)
		ok(m._sheet != null and int(m.sim.s["month"]) == 0, "requests left open are mentioned before the month ends")
		await check_screen(m, "requests left open")
		m.close_sheet()
		for e: Dictionary in m.unanswered(): m.decide({"kind": "event", "id": e["uid"], "option": 0, "label": "Answer"})
	await press(KEY_ENTER, true)
	ok(int(m.sim.s["month"]) == 1, "Ctrl+Return ends the month")
	await press(KEY_COMMA, true)
	ok(m.has_sheet(), "Ctrl+Comma opens settings")
	await check_screen(m, "settings")
	await press(KEY_3, true)
	ok(m.view == "overview", "shortcuts wait while a sheet is open")
	await press(KEY_ESCAPE)
	ok(not m.has_sheet(), "Esc closes the sheet")
	for id: String in m.commands.table:
		if not id in ["quit", "open", "save", "fullscreen", "end_month"]:
			m.run(id)
			await process_frame
			m.close_sheet()
	# The saved game comes back as it was.
	m.start_game("KEN", 9)
	m.end_month()
	m.close_sheet()
	var before := m.sim.snapshot()
	m.start_game("FRA", 1)
	Saves.write("user://saves/ui_test.statecraft", before, {"country": "Kenya", "date": "", "saved": ""})
	GameFiles.resume(m, "user://saves/ui_test.statecraft")
	ok(m.sim.s["player"] == "KEN" and int(m.sim.s["month"]) == 1, "a saved game opens")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/ui_test.statecraft"))
	# A year on screen leaves nothing behind.
	for i in 12:
		if m.sim.s["over"].is_empty(): m.end_month()
		m.close_sheet()
		m.open_country(["DEU", "CHN", "BRA"][i % 3])
		await process_frame
	m.queue_free()
	await process_frame
	await process_frame
	var left := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	ok(left == 0, "no screen parts are left in memory (%d)" % left)
	fails += errors.count
	print("%s screens every_screen (%d ms)" % ["PASS" if fails == 0 else "FAIL", Time.get_ticks_msec()])
	print("TOTAL 1 tests, %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
