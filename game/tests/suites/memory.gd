extends TestCase
## What the people in the game remember, and how the advisor and the ministers think a decision through.


func _tax(by := 1) -> Dictionary: return {"kind": "lever", "id": "income_tax", "by": by, "label": "Income tax"}


## A decision is kept with what was expected of it, and the books say what came of it.
func test_decisions_are_remembered_with_their_results() -> void:
	var g := sim()
	g.me()["balance"] = -2.0
	ok(g.choose(_tax()) == "", "a tax can be raised")
	for i in 8: g.end_month()
	var d: Dictionary = SimMemory.before(g, "lever", "income_tax")[0]
	ok(d["ok"] and d["way"] == "up" and int(d["at"]) == 0, "the decision is there, with its month")
	ok(float(d["want"]["balance"]) > 0.0 and float(d["got"]["balance"]) > 0.2, "what was hoped for and what it brought (%s)" % [d["got"]])
	ok(float(d["got"]["approval"]) < 0.0, "and its price")
	var c := SimMemory.causes(g, "balance")
	ok(c.any(func(x: Array) -> bool: return x[0] == d["cause"] and float(x[1]) > 0.0), "it is among the causes of the year")
	var again := sim()
	again.me()["balance"] = -2.0
	again.choose(_tax())
	for i in 8: again.end_month()
	ok(canon(again) == canon(g), "the same decisions leave the same memory")


func test_memory_survives_saves_and_old_games() -> void:
	var g := sim()
	g.choose(_tax())
	for i in 3: g.end_month()
	var back: Dictionary = JSON.parse_string(JSON.stringify(g.snapshot()))
	var h := Sim.new(Fixture.countries(), Fixture.content())
	h.restore(back) if h.has_method("restore") else h.set("s", back)
	ok(SimMemory.before(h, "lever", "income_tax").size() == 1, "memory is part of a saved game")
	var old := sim()
	for k: String in ["mind", "standing", "talk", "advised"]: old.s.erase(k)
	old.end_month()
	ok(SimMemory.mind(old).has("deeds") and SimMemory.trust(old, "T05") == 0.0, "a game from before remembers from now on")


## Governments trust those who helped them and kept their word. It fades slowly and never leaves its bounds.
func test_trust_between_governments() -> void:
	var g := sim()
	var c := g.action_chance("trade_deal", "T05")
	SimMemory.tie(g, "T05", "aid", "Send aid", [{"rel": 12.0}], false)
	ok(SimMemory.trust(g, "T05") > 0.1 and g.action_chance("trade_deal", "T05") > c, "help is remembered, and opens doors")
	SimMemory.tie(g, "T05", "x", "Leave the treaty", [{"rel": -10.0}, {"unlink": "trade"}], false)
	ok(SimMemory.trust(g, "T05") < 0.0 and g.action_chance("trade_deal", "T05") < c, "a broken treaty weighs more, and closes them")
	var then := SimMemory.trust(g, "T05")
	g.s["month"] = 60
	ok(SimMemory.trust(g, "T05") > then and SimMemory.trust(g, "T05") < 0.0, "after five years it weighs less")
	for i in 40: SimMemory.tie(g, "T05", "x", "Insult", [{"rel": -30.0}], false)
	ok(SimMemory.trust(g, "T05") >= -1.0 and SimMemory.mind(g)["ties"]["T05"].size() <= SimMemory.TIES, "within bounds, and only the strongest are kept")


## The opponent quotes a broken promise, and an unpopular decision of the player where there is one.
func test_the_opponent_remembers() -> void:
	var g := sim()
	g.s["month"] = 10
	g.s["office"] = 10
	SimMemory.broke(g, "unemployment", "lower unemployment")
	ok(SimMemory.broken(g, "unemployment").size() == 3 and SimMemory.broken(g, "inflation").is_empty(), "a broken promise is kept under its figure")
	g.s["month"] = 10 + SimMemory.LOOKING_BACK + 1
	ok(SimMemory.broken(g, "unemployment").is_empty(), "two years later nobody brings it up")


## Trying decisions out changes nothing, gives the same answer each time, and knows what a tax does.
func test_reasoning_leaves_no_trace() -> void:
	var g := sim()
	var before := canon(g)
	var first := SimReason.new(g).plan(g, {"unemployment": 1.0}, ["approval"])
	var second := SimReason.new(g).plan(g, {"unemployment": 1.0}, ["approval"])
	ok(canon(g) == before, "the game is untouched")
	ok(JSON.stringify(first) == JSON.stringify(second), "and the plan is the same")
	var d := SimReason.new(g).difference([SimLevers.effects(g, "income_tax", 1)])
	ok(float(d["balance"][0]) > 0.1 and float(d["approval"][0]) < 0.0, "a higher tax brings money and costs approval")
	var none := SimReason.new(g).difference([])
	for m: String in none: near(float(none[m][0]), 0.0, "no decision, no difference in " + m, 0.000001)


## What the plan promises has to hold in the real game, with its dice switched off by averaging over many runs.
func test_plans_keep_their_word() -> void:
	var held := 0
	var tried := 0
	for id: String in ["T02", "T04", "T06", "T09", "T12", "T15"]:
		for aim: String in ["unemployment", "approval", "balance"]:
			var g := sim(id, 3)
			var p := SimReason.new(g).plan(g, {aim: 1.0})
			if (p["steps"] as Array).is_empty(): continue
			tried += 1
			var gap := 0.0
			for seed_value in 5:
				var with := sim(id, 3)
				with.rng.seed = seed_value
				var without := sim(id, 3)
				without.rng.seed = seed_value
				for x: Dictionary in p["steps"]: with.choose(x["p"])
				for i in 12:
					with.s["over"] = {}
					without.s["over"] = {}
					with.end_month()
					without.end_month()
				gap += float(with.s["c"][id][aim]) - float(without.s["c"][id][aim])
			held += int(signf(gap) == float(Sim.BETTER[aim]))
	ok(tried >= 10, "there are plans to try (%d)" % tried)
	ok(held >= ceili(tried * 0.8), "plans move the figure the right way in the real game (%d of %d)" % [held, tried])


func test_plans_respect_conditions() -> void:
	var g := sim()
	var r := SimReason.new(g)
	for x: Dictionary in r.plan(g, {"balance": 1.0}, [], {}, ["taxes"])["steps"]:
		ok(not x["p"]["id"] in SimReason.TAXES, "without higher taxes means no tax: %s" % x["title"])
	for x: Dictionary in r.plan(g, {"balance": 1.0}, [], {}, ["health", "schools"])["steps"]:
		ok(not x["p"]["id"] in ["health", "schools"], "what is to be spared is spared: %s" % x["title"])
	var free: Dictionary = r.plan(g, {"balance": 1.0})
	var kept: Dictionary = r.plan(g, {"balance": 1.0}, ["approval"])
	ok((kept["steps"] as Array).is_empty() or float(kept["total"]["approval"][0]) >= float(free["total"]["approval"][0]) - 0.01, "and what must not suffer suffers less")
	ok((free["steps"] as Array).size() <= g.decisions_left(), "never more than a month allows")


## Something that takes years to build gives nothing in its first year, and its worth shows once it stands.
func test_projects_are_judged_when_they_stand() -> void:
	var g := sim()
	var p := {"kind": "project", "id": "power", "label": "Power station"}
	var x := {"p": p, "effects": SimMemory.effects_of(g, p)}
	var soon: Dictionary = SimReason.new(g, 12).judge(g, [x])
	var late: Dictionary = SimReason.new(g, 54).judge(g, [x])
	ok(float(soon["total"]["growth"][0]) < 0.25 and float(soon["total"]["balance"][0]) < 0.0, "at first it only costs")
	ok(float(late["total"]["growth"][0]) > 0.1, "later it pays (%.2f)" % float(late["total"]["growth"][0]))


## An instruction waits for its moment, lands in that month's plan, and can be taken back there.
func test_standing_instructions() -> void:
	var g := sim()
	var v := float(g.me()["unemployment"])
	ok(SimOrders.add(g, {"when": {"at": 2}, "p": _tax(), "title": "Income tax", "words": ""}) == "", "one for a date")
	ok(SimOrders.add(g, {"when": {"m": "unemployment", "op": ">", "v": v + 50.0}, "p": {"kind": "own", "id": "jobs", "way": "up", "size": 1.0, "words": "", "label": "Jobs"}, "title": "Jobs", "words": ""}) == "", "one for a figure")
	ok(SimOrders.add(g, {"when": {"at": 2}, "p": _tax(), "title": "Income tax", "words": ""}) != "", "not twice")
	g.end_month()
	ok((g.s["chosen"] as Array).is_empty(), "too early")
	g.end_month()
	ok(g.s["chosen"].size() == 1 and g.s["chosen"][0]["id"] == "income_tax" and g.decisions_left() == 2, "on its day it is in the plan and takes a decision")
	ok(SimOrders.all(g).size() == 1, "and is used up")
	g.end_month()
	ok(SimMemory.before(g, "lever", "income_tax").size() == 1, "then it is carried out like any other")
	g.me()["unemployment"] = v + 50.0
	SimOrders.all(g)[0]["when"]["v"] = v
	SimDesk.prepare(g)
	ok((g.s["chosen"] as Array).any(func(p: Dictionary) -> bool: return p["id"] == "jobs"), "the other one follows its figure")
	for i in 9: SimOrders.add(g, {"when": {"at": 50 + i}, "p": _tax(), "title": "x", "words": ""})
	ok(SimOrders.all(g).size() <= SimOrders.MOST, "an office can only watch so many")


## What does not exist cannot be ended or proposed.
func test_only_what_exists_can_end() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	for id: String in ["DEU", "TUR", "FRA", "KEN"]:
		g.new_game(id, 1)
		for x: Dictionary in SimCouncil.choices(g):
			if x["p"]["kind"] == "own" and x["p"]["way"] == "down": ok(SimOwn.exists(g, x["p"]["id"]), "%s: %s" % [id, x["title"]])
	g.new_game("TUR", 1)
	ok(SimOwn.exists(g, "conscription") and not SimOwn.exists(g, "basic_income"), "Turkey has compulsory service and no basic income")
