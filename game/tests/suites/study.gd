extends TestCase
## The way from the language model's lines to a draft law or terms in talks, with a stand-in that gives prepared answers, good and bad ones.

static var _real: CountryData
var _asked := []


func _play(id := "DEU") -> Sim:
	if _real == null: _real = CountryData.load_file()
	var g := Sim.new(_real.countries, _real.content())
	g.new_game(id, 7)
	return g


const MEANS := "why: They can pay their rent. | reach: some | felt: strongly | better: incomes, education | worse: - | for: students, young people | against: the rich"


func _model(answers: Dictionary) -> Callable:
	return func(task: String, text: String) -> String:
		_asked.append([task, text])
		return answers.get(task, "")


func test_a_law_grows_over_two_messages() -> void:
	var g := _play()
	var l := Study.law(g, _model({Study.LAW: "pay | who: students | sum: 200 euros a month | fund: tax on private jets", Study.MEAN: MEANS, Study.PLACE: "luxury goods | tiny"}), "200 euros a month for students, private jets pay for it")
	ok(l["kind"] == "law" and l["acts"].size() == 1 and (l["asks"] as Array).is_empty(), "one measure, nothing open")
	ok(l["acts"][0]["who"] == "students" and l["acts"][0]["each"], "for each student")
	ok(l["acts"][0]["fund"]["what"] == "luxury" and l["acts"][0]["fund"].get("market", "") == "tiny", "what nobody prepared is placed by the model (%s)" % [l["acts"][0]["fund"]])
	var m := Study.law(g, _model({Study.LAW: "pay | who: students | sum: 250 euros a month | only: those who live away from home | fund: tax on private jets", Study.MEAN: MEANS, Study.PLACE: "luxury goods | tiny"}), "make it 250, only for those away from home", l["lines"])
	ok("Draft:\npay | who: students" in _asked.filter(func(a: Array) -> bool: return a[0] == Study.LAW)[-1][1], "the model sees the draft")
	ok(float(m["acts"][0]["sum"]) > float(l["acts"][0]["sum"]) and m["acts"][0]["part"], "the draft has changed")
	ok((m["acts"][0]["guessed"] as Array).is_empty(), "every number was written by the player")


func test_bad_answers_do_no_harm() -> void:
	var g := _play()
	for t: String in ["", "blah", "pay", "pay | who", "pay | | | ", "pay | who: ", "| | |", "explode | what: the moon", "we: money | sum: 5", "unsure", "pay | sum: 1e999 dollars | who: students", "pay | who: students | who: farmers", "tax | what: everything | sum: 900 percent", "repeal | what: nothing", "change | what: x | sum: 3"]:
		for s: String in ["", "nonsense", "why: | reach: some", "why: x | reach: everywhere | felt: a lot | better: money | worse: - | for: aliens | against: -", MEANS]:
			var l := Study.law(g, _model({Study.LAW: t, Study.MEAN: s, Study.PLACE: s}), "some text")
			if SimMade.check(g, l["acts"])["barred"] != "": continue
			for e: Dictionary in SimMade.effects(g, l["acts"]): if not is_finite(float(e["shift"])) or absf(float(e["shift"])) > 40.0: ok(false, "“%s” moves %s by %s" % [t, e["m"], e["shift"]])
		for bad: String in [t, "propose\n" + t, "accept\n=", "propose\nwe: " + t, "argue | why: magic\n="]:
			var d := Study.deal(g, _model({Study.DEAL: bad, Study.STAKE: "x"}), "KEN", [], "", "some text")
			if not (d["table"] as Dictionary).is_empty(): SimPact.reply(g, "KEN", {"kind": d["move"], "argument": d["argument"], "table": d["table"]})
			g.s["talks"] = {}
	ok(true, "nothing broke")


## Inference is welcome, contradictions are not.
func test_a_reading_has_to_make_sense() -> void:
	var g := _play()
	var l := Study.law(g, _model({Study.LAW: "pay | who: students | sum: 200 euros a month", Study.MEAN: "why: x. | reach: some | felt: strongly | better: health, incomes | worse: health | for: farmers | against: students, farmers"}), "200 euros a month for students")
	var s: Dictionary = l["acts"][0]["sense"]
	ok(not "health" in s["better"] and not "health" in s["worse"], "nothing gets better and worse by the same law")
	ok("students" in s["for"] and not "students" in s["against"], "who is paid is no loser")
	ok(not "farmers" in s["for"] and not "farmers" in s["against"], "nobody gains and loses")


func test_what_is_open_is_asked() -> void:
	var g := _play()
	ok(not (Study.law(g, _model({Study.LAW: "pay | sum: 200 euros", Study.MEAN: ""}), "200 euros")["asks"] as Array).is_empty(), "money for nobody is asked about")
	ok(Study.law(g, _model({Study.LAW: "unsure | ask: Who should get more money?"}), "give them more")["asks"][0] == "Who should get more money?", "the model may ask itself")
	var l := Study.law(g, _model({Study.LAW: "pay | who: students | sum: 300 euros a month", Study.MEAN: MEANS}), "200 euros a month for students")
	ok((l["acts"][0]["guessed"] as Array).size() == 1, "a number nobody wrote is marked")


func test_laws_in_force_can_be_changed_and_ended() -> void:
	var g := _play("SAU")
	var l := Study.law(g, _model({Study.LAW: "pay | who: students | sum: 200 dollars a month", Study.MEAN: MEANS}), "200 dollars a month for students")
	SimMade.enact(g, {"id": "made:a", "title": "200 dollars a month for students", "acts": l["acts"], "words": ""}, 1.0)
	var e := Study.law(g, _model({Study.LAW: "repeal | what: money for students"}), "stop the money for students")
	ok(e["ends"].size() == 1 and e["ends"][0]["id"] == "made:a" and (e["acts"] as Array).is_empty(), "it is the one that ends")
	ok("In force: 200 dollars a month for students." in _asked[-1][1], "the model is told what is in force")
	var c := Study.law(g, _model({Study.LAW: "change | what: 200 dollars a month for students | sum: 300 dollars a month", Study.MEAN: MEANS}), "300 for the students instead")
	ok(c["lines"] == ["pay | who: students | sum: 300 dollars a month"] and c["ends"][0].get("anew", false), "a change gives a new form (%s)" % [c["lines"]])


func test_talks_read_the_table() -> void:
	var g := _play()
	var d := Study.deal(g, _model({Study.DEAL: "propose\nwe: money | sum: 3 billion dollars\nthey: troops | what: a base | end: 15 years", Study.STAKE: "why: No country likes foreign soldiers. | give: great | get: serious"}), "POL", ["we: money | sum: 2 billion dollars", "they: troops | what: a base"], "It is not enough.", "3 billion, for 15 years")
	ok(d["move"] == "propose" and d["table"]["give"].size() == 1 and d["table"]["get"].size() == 1, "two sides")
	near(float(d["table"]["give"][0]["sum"]), 3e9, "with its sum", 1.0)
	ok(int(d["table"]["get"][0]["months"]) == 180 and d["table"]["get"][0]["stake"]["give"] == "great", "its time and its weight")
	var r := SimPact.reply(g, "POL", {"kind": "propose", "table": d["table"]})
	ok(r["say"] != "", "and there is an answer: " + r["say"])
	ok(Talks.lines(SimPact.talk(g, "POL")["table"]).size() == 2 and Talks.lines(SimPact.talk(g, "POL")["table"])[0].begins_with("we: money | sum: 3 billion"), "the same table goes back to the model")
