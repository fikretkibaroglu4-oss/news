extends TestCase
## The advisor: what is asked, what it finds, what it remembers, and what it does with sources from outside.

const WORLD := "res://data/"
static var _data: CountryData
static var _content := {}


func _app(id := "DEU", seed_value := 5) -> Main:
	if _data == null:
		_data = CountryData.load_file()
		_content = _data.content()
	var m := Main.new()
	m.sim = Sim.new(_data.countries, _content)
	for c: String in _data.countries: m.names[c] = _data.countries[c]["name"]
	m.sim.new_game(id, seed_value)
	m.sim.s["over"] = {}
	return m


func _ask(m: Main, text: String) -> Dictionary:
	return Reader.read(m, text)[0]["answer"]


func _done(m: Main) -> void:
	m.sources.free()
	m.free()


## Kinds of question, sentence by sentence: a list the network was not trained on.
func test_questions_are_told_apart() -> void:
	var m := _app()
	var right := 0
	var all := 0
	for line in FileAccess.get_file_as_string("res://tests/questions.txt").split("\n"):
		if line.begins_with("#") or not " => " in line: continue
		all += 1
		var said := line.get_slice(" => ", 0)
		right += int(Advisor.kind(said, Reader.place(m, said)[1]) == line.get_slice(" => ", 1))
	ok(right >= int(all * 0.92), "%d of %d questions are understood for what they are" % [right, all])
	print("  kinds: %d of %d" % [right, all])
	_done(m)


## Questions with conditions and in several steps: the answer has to keep to them.
func test_questions_in_several_steps() -> void:
	var m := _app("TUR")
	var a := _ask(m, "How do I lower inflation without hurting approval?")
	ok(not (a["choices"] as Array).is_empty() and a["choices"][0].get("because", "") != "", "a plan with reasons")
	ok("approval" in a["text"], "that names its condition: %s" % a["text"])
	var b := _ask(m, "without higher taxes")
	ok(b.get("title", "") == a["title"] and "without higher taxes" in b["text"], "a condition can follow: %s" % b.get("text", "no answer"))
	for x: Dictionary in b["choices"]: ok(not (x["p"]["id"] in SimReason.TAXES and (int(x["p"].get("by", 0)) > 0 or x["p"].get("way", "") == "up")), "and is kept: %s" % x["title"])
	var c := _ask(m, "why?")
	ok((c["lines"] as Array).size() >= 1 and "copy of your country" in c["text"], "it can say why")
	var d := _ask(m, "How do we get the deficit below 2 percent without cutting health or schools?")
	ok((d["lines"] as Array).any(func(l: String) -> bool: return "target" in l), "a target is checked")
	for x: Dictionary in d["choices"]: ok(not x["p"]["id"] in ["health", "schools"], "what is to be spared is spared")
	var e := _ask(m, "Should I raise VAT or income tax?")
	ok(e["choices"].size() == 2 and e["choices"].all(func(x: Dictionary) -> bool: return int(x["p"]["by"]) == 1), "the verb holds for both sides of a comparison")
	_done(m)


## It remembers what was decided and what was talked about, in the running game.
func test_the_conversation_goes_on() -> void:
	var m := _app("DEU")
	var g := m.sim
	ok("not decided anything" in _ask(m, "What have I decided so far?")["text"], "nothing yet")
	g.choose({"kind": "lever", "id": "income_tax", "by": 1, "label": "Income tax: one step up"})
	for i in 7: g.end_month()
	g.s["over"] = {}
	var a := _ask(m, "Did raising income tax work?")
	ok("Income tax" in a["title"] and "January 2026" in " ".join(a["lines"]), "it knows the decision and its month: %s" % [a["lines"]])
	var plan := _ask(m, "What should I do?")
	ok(not (plan["choices"] as Array).is_empty(), "advice comes with decisions")
	ok((g.s["advised"] as Array).size() == 1 and "“" in " ".join(_ask(m, "What did you advise me?")["lines"]), "earlier advice can be looked up")
	plan = _ask(m, "What should I do?")
	var first: Dictionary = Reader.read(m, "do the first one")[0]
	ok(first["sure"] and first["readings"][0]["p"]["id"] == plan["choices"][0]["p"]["id"], "“the first one” is the first one")
	_done(m)


func test_conditions_become_instructions() -> void:
	var m := _app("DEU")
	var r: Dictionary = Reader.read(m, "If unemployment goes above 8 percent, start a jobs programme")[0]
	ok(r.has("when") and r["when"] == {"m": "unemployment", "op": ">", "v": 8.0} and r["readings"][0]["p"]["id"] == "jobs", "a figure and a decision: %s" % [r.get("when")])
	r = Reader.read(m, "When the deficit is over 4 percent, cut public spending")[0]
	ok(r.has("when") and r["when"] == {"m": "balance", "op": "<", "v": -4.0}, "a deficit is a negative balance: %s" % [r.get("when")])
	r = Reader.read(m, "In three months, cut military spending")[0]
	ok(r.has("when") and int(r["when"]["at"]) == int(m.sim.s["month"]) + 3 and int(r["readings"][0]["p"]["by"]) == -1, "and a date")
	ok(not Reader.read(m, "Cut military spending")[0].has("when"), "without one it is for now")
	_done(m)


## Same game, same question, same answer. And nothing a question does changes the country.
func test_advice_is_deterministic() -> void:
	var a := _app("KEN")
	var b := _app("KEN")
	var world := JSON.stringify(a.sim.s["c"]) + JSON.stringify(a.sim.s["mods"]) + str(a.sim.rng.state)
	for q: String in ["What should I do?", "How do I create jobs?", "Why is approval falling?", "What will happen if I do nothing?"]:
		ok(JSON.stringify(_ask(a, q)) == JSON.stringify(_ask(b, q)), "“%s” has one answer" % q)
	ok(JSON.stringify(a.sim.s["c"]) + JSON.stringify(a.sim.s["mods"]) + str(a.sim.rng.state) == world, "and the country, its measures and the dice are untouched")
	_done(a)
	_done(b)


# --- Online mode ------------------------------------------------------------------------

## The list of sources is complete, secure and says honestly what was tested.
func test_the_list_of_sources() -> void:
	ok(Prefs.values["online"] == "off", "online mode is off by default")
	var m := _app()
	for id: String in Sources.sources():
		var s: Dictionary = Sources.sources()[id]
		ok((s["host"] as String).begins_with("https://") and (s["url"] as String).begins_with(s["host"]) and s["terms"] != "", "%s is asked over a secure connection, at one address" % id)
		ok(s["reads"] in ["table", "rows", "years", "record", "count"], "%s has a reader" % id)
		ok(s["tested"] == "" or RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\d$").search(s["tested"]) != null, "%s says when it was tested, or nothing" % id)
	var makers := {}
	for t: String in Sources.topics():
		var x: Dictionary = Sources.topics()[t]
		ok(not (x["words"] as Array).is_empty() and x["about"] != "" and x["range"].size() == 2, "%s can be found and checked" % t)
		for f: Array in x["from"]:
			ok(Sources.sources().has(f[0]), "%s names a source on the list" % t)
			makers[f[0]] = true
			for land: String in ["DEU", "KEN", "USA"]:
				var url := Sources.address(t, f, land)
				ok(url == "" or url.begins_with(Sources.sources()[f[0]]["host"]) and not "{" in url, "%s: %s" % [t, url])
		for p: String in x.get("decisions", []): ok(m.sim.content["measures"].has(p) or m.sim.content["policies"].has(p) or m.sim.content["levers"].has(p), "%s belongs to a decision of the game: %s" % [t, p])
	ok(makers.size() == Sources.sources().size(), "every source is used")
	ok(Sources.address("homicides", ["un", "http://evil"], "DEU") == "" and Sources.address("homicides", Sources.topics()["homicides"]["from"][0], "../x") == "" and Sources.address("x", [], "DEU") == "", "nothing else becomes an address")
	_done(m)


## The question decides which source is asked, and it is not always the same one.
func test_the_question_picks_the_source() -> void:
	var m := _app()
	for q: Array in [["How many women really sit in the Swedish parliament?", "women_parliament", "un"], ["Is voting compulsory in Belgium in real life?", "voting_duty", "parline"], ["What is the real murder rate in Brazil?", "homicides", "un"], ["How many refugees has Germany really taken in?", "refugees", "bank"], ["How free are trade unions in Turkey in reality?", "labour_rights", "un"], ["How corrupt is Kenya in reality?", "", ""], ["How many doctors does Japan really have?", "doctors", "un"], ["When was the last real election in France?", "last_election", "parline"], ["How long do people really live in Japan?", "life", "bank"], ["How many people really wait for a trial in prison in India?", "unsentenced", "un"]]:
		var t := Sources.topic_in(q[0], Reader.place(m, q[0])[1])
		if q[1] == "": ok(t in ["corruption", "bribery", "bribery_firms"], "“%s” is about %s" % [q[0], t])
		else:
			ok(t == q[1], "“%s” is about %s" % [q[0], t])
			ok(t != "" and Sources.who(t, "DEU")[0][0] == q[2], "and %s is asked first" % q[2])
	ok(Sources.topic_in("What is the best colour?", PackedStringArray(["what", "is", "the", "best", "colour"])) == "", "what no source covers is not forced on one")
	_done(m)


## Each format is read, and anything that is not a sane figure for the right country and topic is turned away.
func test_answers_are_checked() -> void:
	var t := "DATAFLOW,FREQ,SERIES,REF_AREA,SEX,AGE,TIME_PERIOD,OBS_VALUE,NOTE\nX,A,VC_IHR_PSRC,276,_T,_T,2024,0.92,\"a, b\"\nX,A,VC_IHR_PSRC,276,M,_T,2024,1.3,\nX,A,VC_IHR_PSRC,1,_T,_T,2024,5.14,\n"
	var f: Array = Sources.topics()["homicides"]["from"][0]
	var got := Sources.read(t, "homicides", f, "DEU")
	ok(got["here"] == {"v": 0.92, "date": "2024", "at": "2024"} and got["world"]["v"] == 5.14, "a table, its total and the world: %s" % [got])
	for bad: String in ["", "<html>", "{}", t.replace("276", "250"), t.replace("0.92", "NaN"), t.replace("0.92", "-4"), t.replace("0.92", "1e9"), t.replace("2024", "3024"), t.replace("2024", "2024; drop"), t.replace("OBS_VALUE", "VALUE"), t.replace("_T,_T", "F,_T")]:
		ok(Sources.read(bad, "homicides", f, "DEU").is_empty(), "turned away: %s" % bad.left(60))
	var b: Array = Sources.topics()["life"]["from"][1]
	var j := '[{"page":1},[{"countryiso3code":"DEU","date":"2024","value":81.2},{"countryiso3code":"WLD","date":"2024","value":73.4}]]'
	ok(Sources.read(j, "life", b, "DEU")["here"]["v"] == 81.2, "a list of records")
	for bad: String in ["[]", "null", j.replace("DEU", "FRA"), j.replace("81.2", "null"), j.replace("81.2", "\"many\""), j.replace("81.2", "{}"), j.replace("\"2024\"", "null"), '[{"message":[{"id":"120"}]}]']:
		ok(Sources.read(bad, "life", b, "DEU").is_empty(), "turned away: %s" % bad.left(60))
	var i: Array = Sources.topics()["growth"]["from"][0]
	var y := int(Time.get_date_dict_from_system()["year"])
	var w := '{"values":{"NGDP_RPCH":{"DEU":{"%d":0.2,"%d":9.9},"WEOWORLD":{"%d":3.1}}}}' % [y - 1, y + 2, y - 1]
	ok(Sources.read(w, "growth", i, "DEU")["here"]["v"] == 0.2, "years ahead are left out")
	var v: Array = Sources.topics()["voting_duty"]["from"][0]
	var r := '{"data":{"id":"DE","attributes":{"compulsory_voting":[{"value":{"term":"no"},"date_from":"2000-01-01"}]}}}'
	ok(Sources.read(r, "voting_duty", v, "DEU")["here"]["fact"] == "no", "a fact")
	for bad: String in [r.replace("\"DE\"", "\"FR\""), r.replace("\"no\"", "\"Visit my site\""), r.replace("compulsory_voting", "x")]:
		ok(Sources.read(bad, "voting_duty", v, "DEU").is_empty(), "words that are not on the list are never shown")


## Off, down, slow, empty and switched off on the way: the advisor says what is the matter and never shows a figure that is not there.
func test_lookups_that_fail() -> void:
	var s := Sources.new()
	var now := [0]
	s.clock = func() -> int: return now[0]
	var calls := []
	s.stand_in = func(url: String) -> Array:
		calls.append(url)
		return [HTTPRequest.RESULT_TIMEOUT, 0, ""]
	Prefs.values["online"] = "off"
	s.ask("homicides", "DEU")
	ok(s.asked.is_empty() and s.known("homicides", "DEU").is_empty(), "off means that nothing is asked")
	Prefs.values["online"] = "on"
	ok(s.standing("who") == "untested" and Sources.who("doctors", "DEU").all(func(f: Array) -> bool: return Sources.sources()[f[0]]["tested"] != "") and s.standing("un") == "tested", "tested and untested are told apart")
	_run(s, "homicides", "DEU")
	Prefs.values["online"] = "off"
	s.free()


func _run(s: Sources, topic: String, id: String) -> void:
	# The suites run before the first frame, so the waiting itself is tested in tests/ui.gd. Here: who would be asked, and in which order.
	var list := Sources.who(topic, id)
	ok(list.size() == 2 and list[0][0] == "un" and list[1][0] == "bank", "a second source stands behind the first")
	s._health["un"] = {"fails": 2, "rest": 100.0, "worked": false}
	ok(s.resting("un") and s.standing("un") == "down", "one that failed twice is left alone for a while")
	s._health["bank"] = {"fails": 2, "rest": 100.0, "worked": false}
	s.ask(topic, id)
	ok(s.known(topic, id) == {"state": "failed"} and s.asked.is_empty(), "with all of them resting the answer is that there is none")
