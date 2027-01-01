extends SceneTree
## godot --headless --path game -s res://tests/run.gd [-- suite ...]

var fails := 0
var checks := 0
var label := ""
var errors: Object = load("res://tests/errors.gd").new()   ## engine and script errors fail the running test


func _init() -> void:
	OS.add_logger(errors)
	var only := OS.get_cmdline_user_args()
	for m: Dictionary in get_script().get_script_method_list():
		var n: String = m["name"]
		if n.begins_with("test_") and (only.is_empty() or only.has(n.trim_prefix("test_"))):
			label = n
			var t := Time.get_ticks_msec()
			var before := fails
			var errors_before: int = errors.count
			call(n)
			fails += errors.count - errors_before
			print("%s %s (%d ms)" % ["PASS" if fails == before else "FAIL", n, Time.get_ticks_msec() - t])
	print("%d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails < 25:
			print("  ✗ %s: %s" % [label, what])


func sim(player := "T04", seed_value := 11) -> Sim:
	var g := Sim.new(Fixture.countries(), Fixture.content())
	g.new_game(player, seed_value)
	return g


## A simple seeded player: uses decisions at random, like a curious person clicking.
func play(g: Sim, months: int, r: RandomNumberGenerator) -> void:
	for i in months:
		if not g.s["over"].is_empty():
			g.continue_as_successor()
		for e: Dictionary in g.s["desk"]:
			if r.randf() < 0.8:
				g.choose({"kind": "event", "id": e["uid"], "option": r.randi() % g.content["events"][e["id"]]["options"].size()})
		if r.randf() < 0.7 and not g.s["agenda"].is_empty():
			g.choose({"kind": "policy", "id": g.s["agenda"][r.randi() % g.s["agenda"].size()]})
		if r.randf() < 0.4:
			var ids: Array = g.data.keys()
			var acts: Array = g.content["actions"].keys()
			var t: String = ids[r.randi() % ids.size()]
			if t != g.s["player"]:
				g.choose({"kind": "action", "id": acts[r.randi() % acts.size()], "target": t})
		g.end_month()


## Canonical text of a game state: numbers pass through JSON so 3 and 3.0 compare equal.
func canon(g: Sim) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(g.snapshot(), "", true, true)), "", true, true)


func rng(v: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = v
	return r


func test_determinism_and_saves() -> void:
	var path := "user://test_save.json"
	for k in 4:
		var a := sim("T%02d" % (k * 5), 100 + k)
		var b := sim("T%02d" % (k * 5), 100 + k)
		play(a, 18, rng(k))
		play(b, 18, rng(k))
		ok(canon(a) == canon(b), "same seed, same world")
		ok(Saves.write(path, a.snapshot(), {"name": "t"}) == OK, "save writes")
		var loaded := Saves.read(path)
		var c := Sim.new(Fixture.countries(), Fixture.content())
		c.restore(loaded["state"])
		play(a, 24, rng(50 + k))
		play(c, 24, rng(50 + k))
		ok(canon(a) == canon(c), "a loaded game continues exactly like the original")
	var other := sim("T00", 101)
	play(other, 18, rng(0))
	var first := sim("T00", 100)
	play(first, 18, rng(0))
	ok(JSON.stringify(other.snapshot()) != JSON.stringify(first.snapshot()), "different seeds differ")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	ok(Saves.read(path).has("error"), "corrupt save is refused")
	var old := first.snapshot()   # as the first version wrote it: no standing policies, goals without a starting point
	old.erase("levers")
	for g: Dictionary in old["goals"]:
		g.erase("since")
		g.erase("from")
	var moved := Sim.new(Fixture.countries(), Fixture.content())
	moved.restore(Saves._migrate(old, 1))
	ok(moved.s["levers"] == {} and SimPolitics.open_goals(moved).all(func(g: Dictionary) -> bool: return g.has("since") and g.has("from")), "an older save is brought up to date")
	play(moved, 3, rng(1))
	Saves.write(path, first.snapshot(), {})
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() - 9] ^= 255
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	ok("damaged" in String(Saves.read(path).get("error", "")), "a flipped byte is detected")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"magic": Saves.MAGIC, "version": 999, "state": {}, "meta": {}}))
	f.close()
	ok("newer" in String(Saves.read(path).get("error", "")), "future save is refused with a reason")
	DirAccess.remove_absolute(path)


func test_every_change_has_causes() -> void:
	for k in 6:
		var g := sim("T%02d" % (k * 4), k)
		var r := rng(k)
		for i in 40:
			play(g, 1, r)
			if g.s["report"].has("election") or not g.s["over"].is_empty():
				continue
			for m: String in ["growth", "inflation", "unemployment", "balance", "approval", "stability", "integrity", "freedom", "milex", "debt", "gdp"]:
				var total := 0.0
				for v: float in g.s["report"]["causes"].get(m, {}).values():
					total += v
				var moved: float = g.s["report"]["after"][m] - g.s["report"]["before"][m]
				ok(absf(total - moved) < 0.001 + absf(moved) * 0.02, "%s moved %.4f but causes explain %.4f" % [m, moved, total])


func test_long_runs_stay_sane() -> void:
	for k in 5:
		var g := sim("T%02d" % (k * 3 + 1), 900 + k)
		play(g, 180, rng(k))
		for id: String in g.s["c"]:
			for m: String in g.s["c"][id]:
				var v := float(g.s["c"][id][m])
				ok(is_finite(v), "%s %s finite" % [id, m])
		ok(g.s["mods"].size() < 1500, "modifiers expire (%d)" % g.s["mods"].size())


func test_the_world_stays_believable() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("SWE", 6)
	for turn in 120:
		g.end_month()
		g.s["over"] = {}
	# Far inside the limits the engine enforces: the world as a whole must stay believable after ten years.
	for spec: Array in [["growth", -1.0, 6.0], ["inflation", 0.0, 12.0], ["unemployment", 1.0, 20.0], ["debt", 5.0, 160.0], ["balance", -9.0, 5.0], ["approval", 25.0, 70.0]]:
		var all: Array = g.s["c"].values().map(func(c: Dictionary) -> float: return float(c[spec[0]]))
		all.sort()
		ok(all[all.size() / 2] > spec[1] and all[all.size() / 2] < spec[2], "the typical country has believable %s (%.1f)" % [spec[0], all[all.size() / 2]])


func test_three_decisions() -> void:
	var g := sim()
	for p: String in g.s["agenda"]:
		g.choose({"kind": "policy", "id": p})
	ok(g.s["agenda"].size() >= 4, "agenda offers a choice")
	ok(g.s["chosen"].size() == 3, "never more than three decisions")
	ok(g.why_not({"kind": "event", "id": g.s["desk"][0]["uid"], "option": 0}) != "", "a fourth is refused with a reason")
	g.unchoose(0)
	ok(g.choose({"kind": "event", "id": g.s["desk"][0]["uid"], "option": 0}) == "", "undoing frees a decision")
	g.end_month()
	ok(g.s["chosen"].is_empty() and int(g.s["month"]) == 1, "next month starts fresh")


func test_first_month_has_decisions() -> void:
	for id: String in Fixture.countries():
		ok(sim(id, 5).s["desk"].size() >= 1, "%s has something on the desk in January 2026" % id)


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


## Same seed with and without an act; the difference must point the way the text says.
func effect_of(policy: String, metric: String, months: int) -> float:
	var total := 0.0
	for k in 6:
		# No random events: they would strike the two runs differently and blur the comparison.
		var c := Fixture.content()
		c["events"] = {}
		var a := Sim.new(Fixture.countries(), c)
		var b := Sim.new(Fixture.countries(), c)
		a.new_game("T04", 40 + k)
		b.new_game("T04", 40 + k)
		SimEffects.index_mods(a)
		SimEffects.apply(a, a.content["policies"][policy]["effects"].filter(func(e: Dictionary) -> bool: return not e.has("event")), "T04", {}, policy)
		for i in months:
			for g: Sim in [a, b]:
				if g.s["over"].is_empty():
					g.end_month()
		total += float(a.me()[metric]) - float(b.me()[metric])
	return total / 6.0


func test_policies_do_what_they_say() -> void:
	ok(effect_of("tighten_money", "inflation", 12) < -0.8, "hard money lowers inflation")
	ok(effect_of("tighten_money", "unemployment", 12) > 0.05, "hard money costs jobs")
	ok(effect_of("stimulus", "growth", 8) > 0.5, "stimulus raises growth")
	var debt_cost := effect_of("stimulus", "debt", 14)
	ok(debt_cost > 0.3, "stimulus raises debt (%.2f)" % debt_cost)
	ok(effect_of("spending_cuts", "debt", 20) < -0.5, "cuts lower debt")
	ok(effect_of("anti_corruption", "integrity", 20) > 4.0, "the anti-corruption office raises integrity")
	ok(effect_of("health", "approval", 10) > 1.0, "health care is popular")


func test_diplomacy_reacts() -> void:
	var g := sim("T04", 9)
	var r0 := g.rel("T04", "T05")
	g.resolve_action("sanctions", "T05")
	ok(g.rel("T04", "T05") < r0 - 20.0, "sanctions sour relations")
	ok(g.sanctions_by("T04", "T05") == "T04" and SimEconomy.sanction_load(g, "T05") > 0.0 and SimEconomy.sanction_load(g, "T04") > 0.0, "sanctions cost both sides")
	g.resolve_action("lift_sanctions", "T05")
	ok(g.sanctions_by("T04", "T05") == "", "sanctions can be lifted")
	SimWorld.start_war(g, "T04", "T05", "test")
	ok("T05" in g.at_war("T04"), "war starts")
	SimWorld.end_war(g, "T04", "T05", "test")
	ok(g.at_war("T04").is_empty(), "war ends")


## The camera: what is drawn at a pixel is what a click on it finds, near and far, straight and leaning.
func test_globe() -> void:
	var g := Globe.new()
	for cam: Array in [[18.0, 20.0, 0.8], [-170.0, -60.0, 0.9], [2.0, 47.0, 6.0], [179.0, -17.0, 30.0]]:
		g.aim(Vector2(cam[0], cam[1]), cam[2] * 4.0, Vector2(900, 450), 900, 3.2)
		ok(g.project(Globe.at(Vector2(cam[0], cam[1]))).distance_to(Vector2(900, 450)) < 0.01, "the target sits in the centre")
		for px: Vector2 in [Vector2(900, 450), Vector2(820, 300), Vector2(1100, 600)]:
			var there := g.place_at(px)
			ok(there != Vector2.INF and g.project(Globe.at(there)).distance_to(px) < 0.5, "pixel %s leads to a place and back" % px)
		var north := g.project(Globe.at(Vector2(cam[0], cam[1] + 1.0)))
		var right := g.project(Globe.at(Vector2(cam[0] + 1.0, cam[1])))
		ok(north.y < 450 and right.x > 900, "north is up and east is right")
		ok(g.facing(Globe.at(Vector2(cam[0] + 180.0, -cam[1]))) < 0.0, "the far side is hidden")
	# The Earth fills the window: in every window shape, with the card open, at every distance, each corner shows ground.
	for window: Vector2 in [Vector2(1000, 640), Vector2(1440, 900), Vector2(2560, 1080), Vector2(3840, 2160), Vector2(1100, 1400)]:
		for edge: float in [76.0, 632.0]:
			var mid := Vector2((edge + window.x) * 0.5, window.y * 0.5)
			var far := Globe.widest(window, mid)
			for step in 24:
				for lat: float in [-80.0, 0.0, 47.0, 80.0]:
					g.aim(Vector2(10, lat), far * pow(1.17, step), mid, window.y, far)
					ok([Vector2.ZERO, Vector2(window.x, 0), Vector2(0, window.y), window].all(func(c: Vector2) -> bool: return g.place_at(c) != Vector2.INF), "no empty space: %s, card to %d, step %d, latitude %d" % [window, edge, step, lat])


## Standing policies: a step is one decision, works until it is taken back, and leaves nothing behind afterwards.
func test_levers() -> void:
	for id: String in Fixture.content()["levers"]:
		var a := sim("T04", 8)
		var b := sim("T04", 8)
		var l: Dictionary = a.content["levers"][id]
		for g: Sim in [a, b]:
			g.s["b"]["T04"]["approval"] = 90.0   # the legislature agrees
			g.s["c"]["T04"]["approval"] = 90.0
			g.content["events"] = {}
		ok(a.choose({"kind": "lever", "id": id, "by": 1}) == "", "%s can be raised" % id)
		ok(a.why_not({"kind": "lever", "id": id, "by": 1}) != "", "%s moves one step a month" % id)
		SimLevers.move(a, id, 1)
		ok(SimLevers.word(a, id, 1) != SimLevers.word(a, id, 0), "%s says where it stands" % id)
		a.unchoose(0)
		a.s["desk"] = []
		b.s["desk"] = []
		for i in 30:
			b.rng.state = a.rng.state   # the same luck every month, so that only the policy differs
			a.end_month()
			b.end_month()
			if not a.s["over"].is_empty() or not b.s["over"].is_empty(): break
		var e: Dictionary = l["effects"][0]
		ok(signf(float(a.me()[e["m"]]) - float(b.me()[e["m"]])) == signf(float(e["shift"])), "%s moves %s the way it says" % [id, e["m"]])
		SimLevers.move(a, id, -1)
		for i in 30: SimEffects.age_mods(a)
		ok(a.s["mods"].all(func(m: Dictionary) -> bool: return m.get("lever", "") != id), "%s leaves nothing behind" % id)
		for i in SimLevers.REACH: SimLevers.move(a, id, 1)
		ok(SimLevers.why_not(a, id, 1) != "" and SimLevers.why_not(a, id, -1) == "", "%s has an end" % id)


## Goals are the player's: three at most, free to change in the month they are made, at a price later.
func test_levers_show_real_figures() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in d.countries:
		var g := Sim.new(d.countries, content)
		g.s = {"player": id, "levers": {}}
		for l: String in content["levers"]:
			var spec: Dictionary = content["levers"][l]
			var from := SimLevers.origin(g, l)
			if spec.has("level") and from.get("v") != null:
				ok(d.sources.has(from["source"]) and from["status"] in ["verified", "estimated"], "%s %s names its source" % [id, l])
				ok(absf(float(SimLevers.word(g, l, 0).replace("−", "-")) - float((d.countries[id]["facts"]["milex"] if spec["level"] == "milex" else d.countries[id]["facts"]["levels"][spec["level"]])["v"])) < 0.06, "%s %s shows the published figure" % [id, l])
			ok(SimLevers.word(g, l, 1) != "" and SimLevers.word(g, l, -4) != "", "%s %s has a name for every step" % [id, l])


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


func test_deficits_have_a_limit() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for id: String in ["CHE", "FRA", "USA", "KEN", "BGD", "TUV"]:
		var g := Sim.new(d.countries, content)
		g.new_game(id, 2)
		for turn in 30:
			# Spend as much as allowed, on everything that costs money.
			for l: String in content["levers"]:
				for by: int in [-1, 1]:
					var cost := 0.0
					for e: Dictionary in SimLevers.effects(g, l, by):
						if e["m"] == "balance": cost += float(e["shift"])
					if cost < 0.0 and g.decisions_left() > 0: g.choose({"kind": "lever", "id": l, "by": by})
			for p: String in g.s["agenda"]:
				if g.decisions_left() > 0: g.choose({"kind": "policy", "id": p})
			g.end_month()
			if not g.s["over"].is_empty():   # play on, to see where borrowing ends
				g.s["over"] = {}
				SimDesk.prepare(g)
		ok(float(g.me()["balance"]) > SimEconomy.lending_limit(g, id) - 5.0, "%s cannot borrow without end (%.1f, limit %.1f)" % [id, g.me()["balance"], SimEconomy.lending_limit(g, id)])
	var broke := Sim.new(d.countries, content)
	broke.new_game("FRA", 2)
	var rescued := false
	for turn in 8:
		broke.me()["balance"] = -25.0
		ok(rescued or not SimPolitics.warnings(broke).filter(func(w: Array) -> bool: return "enders" in String(w[0])).is_empty(), "the briefing warns about lenders first")
		broke.end_month()
		broke.s["over"] = {}
		rescued = rescued or not (broke.s["report"]["outcomes"] as Array).filter(func(o: Dictionary) -> bool: return o["title"] == "Lenders stop lending").is_empty()
	ok(rescued, "then they stop")


## What the screen promises is what the engine does: the same country twice, once with the measure and once without.
func test_stated_effects_come_true() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for spec: Array in [["FRA", "TUV", "trade_deal"], ["FRA", "IND", "trade_deal"], ["TUV", "AUS", "trade_deal"], ["KEN", "DEU", "trade_deal"], ["FRA", "", "cut_defence"], ["KEN", "", "invest"]]:
		var effects: Array = content["actions"][spec[2]]["effects"] if spec[1] != "" else [{"m": "milex", "shift": -0.8}] if spec[2] == "cut_defence" else [{"m": "growth", "shift": 0.5, "lag": 2}]
		var a := Sim.new(d.countries, content)
		a.new_game(spec[0], 5)
		var b := Sim.new(d.countries, content)
		b.new_game(spec[0], 5)
		var said := SimEffects.estimate(a, effects, spec[1])
		SimEffects.apply(a, effects, spec[0], {"other": spec[1]} if spec[1] != "" else {}, "Test")
		for row: Dictionary in said:
			if row["who"] != "us" or absf(row["later"]) < 0.001: continue
			SimEffects.index_mods(a)
			var rate: float = Sim.METRICS[row["m"]][0]
			var x := 0.0
			for t in (int(row["months"]) if row["stays"] else 46):   # the metric alone, so that no other cause mixes in
				var target := 0.0
				for mod: Dictionary in a.s["mods"]:
					if mod["c"] == spec[0] and (mod["m"] == row["m"] or (row["m"] == "balance" and mod["m"] == "milex")) and t >= int(mod["lag"]):
						target += float(mod["v"]) * (-1.0 if mod["m"] == "milex" and row["m"] == "balance" else 1.0)
				var push := 0.0   # a deficit and faster growth move prices too
				if row["m"] == "inflation":
					for mod: Dictionary in a.s["mods"]:
						if mod["c"] == spec[0] and mod["m"] in ["balance", "milex", "growth"] and t >= int(mod["lag"]) and (row["stays"] or t < int(mod["left"]) + int(mod["lag"])):
							var m2 := "growth" if mod["m"] == "growth" else "balance"
							var v2 := float(mod["v"]) * (-1.0 if mod["m"] == "milex" else 1.0)
							push += v2 * SimEconomy.diminish(a, spec[0], m2, v2) * (0.25 if m2 == "growth" else -0.3)
				x += rate * (target * SimEconomy.diminish(a, spec[0], row["m"], target) + push - x)
			ok(absf(x - row["later"]) < 0.03 + absf(row["later"]) * 0.2, "%s %s: %s stated %.2f, happened %.2f" % [spec[0], spec[2], row["m"], row["later"], x])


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


func _as(g: Sim, id: String) -> Sim:
	g.new_game(id, 1)
	return g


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


## Relations at the start follow the sources: alliances, rivalries and how countries vote.
func test_relations() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("FRA", 1)
	for spec: Array in [["FRA", "DEU", 45, 101], ["USA", "GBR", 35, 101], ["USA", "JPN", 30, 101], ["USA", "KOR", 30, 101], ["FRA", "RUS", -101, -10], ["USA", "IRN", -101, -30], ["IND", "PAK", -101, -20], ["ISR", "IRN", -101, -40],
			["CHN", "TWN", -101, -15], ["PRK", "KOR", -101, -20], ["RUS", "UKR", -101, -60], ["RUS", "BLR", 30, 101], ["COD", "RWA", -101, -20], ["THA", "KHM", -101, 0], ["SWE", "NOR", 35, 101]]:
		var r := g.rel(spec[0], spec[1])
		ok(r >= spec[2] and r <= spec[3], "%s and %s stand at %d, expected %d to %d" % [spec[0], spec[1], r, spec[2], spec[3]])
		ok(is_equal_approx(r, g.rel(spec[1], spec[0])), "relations are mutual")
	for id: String in d.countries:
		for other: String in ["USA", "CHN", "KEN"]:
			if id != other: ok(is_finite(g.rel(id, other)) and absf(g.rel(id, other)) <= 100.0, "%s and %s have a relation" % [id, other])


func test_map_territories() -> void:
	var m := MapView.new()
	for spec: Array in [["Simferopol", 34.10, 44.95, "UKR"], ["Kerch", 36.40, 45.33, "UKR"], ["Hargeisa", 44.06, 9.56, "SOM"], ["Burao", 45.53, 9.52, "SOM"],
			["Kyrenia district", 33.30, 35.29, "CYP"], ["Famagusta district", 33.80, 35.20, "CYP"], ["South Pole", 0.0, -89.0, "ATA"], ["Pristina", 21.16, 42.66, "XKX"], ["Paris", 2.35, 48.85, "FRA"],
			["Essequibo", -59.5, 5.1, "GUY"], ["Srinagar", 74.80, 34.10, "IND"], ["Gilgit", 74.31, 35.92, "PAK"], ["Kota Kinabalu area", 116.3, 5.9, "MYS"], ["Arunachal Pradesh", 94.3, 28.1, "IND"], ["Laayoune area", -13.0, 27.0, "ESH"],
			["Golan Heights", 35.80, 33.0, "SYR"], ["Nuuk area", -50.5, 64.5, "DNK"], ["Kaliningrad", 20.9, 54.7, "RUS"]]:
		var w := Vector2(spec[1], spec[2])
		var hit := m.country_over(w)
		ok(hit == spec[3], "%s belongs to %s, map says %s" % [spec[0], spec[3], hit])
	ok(Array(m.ids).filter(func(i: String) -> bool: return not i in ["ATA", "ESH", "VAT", "ZZZ"]).size() == 196, "exactly 196 playable countries")
	m.free()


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


## The shipped data itself: complete, sourced, in range, and nothing from after the start.
func test_country_data() -> void:
	var d := CountryData.load_file()
	var map_ids := Array((JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))["countries"] as Dictionary).keys()).filter(func(i: String) -> bool: return not i in ["ATA", "ESH", "VAT", "ZZZ"])
	ok(d.countries.size() == 196, "196 countries, found %d" % d.countries.size())
	for id: String in map_ids:
		ok(d.countries.has(id), "%s has data" % id)
	var ranges := {"gdp": [0.01, 40000.0], "pop": [0.005, 1600.0], "growth": [-40.0, 60.0], "trend": [-1.0, 7.0], "inflation": [-10.0, 500.0], "unemployment": [0.0, 70.0], "debt": [0.0, 400.0], "balance": [-60.0, 60.0], "approval": [30.0, 64.0], "stability": [0.0, 100.0], "integrity": [0.0, 100.0], "freedom": [0.0, 100.0], "milex": [0.0, 45.0]}
	var year := RegEx.create_from_string("\\d{4}")
	for id: String in d.countries:
		var c: Dictionary = d.countries[id]
		ok(String(c["name"]) != "" and String(c["region"]) != "" and String(c["capital"]) != "", "%s has a name, region and capital" % id)
		for k: String in ranges:
			ok(c["start"].has(k) and float(c["start"][k]) >= ranges[k][0] and float(c["start"][k]) <= ranges[k][1], "%s %s is in range: %s" % [id, k, c["start"].get(k)])
		for n: String in c["neighbors"]:
			ok(id in d.countries[n]["neighbors"], "%s and %s border each other both ways" % [id, n])
		for k: String in ["head_of_state", "head_of_government", "capital", "population", "gdp", "growth", "inflation", "unemployment", "debt", "balance", "milex"]:
			var f: Dictionary = c["facts"][k]
			ok(f["status"] in ["verified", "estimated"] and f["v"] != null, "%s %s has a value and a status" % [id, k])
			ok(f["source"] != "peers" or f["status"] == "estimated" and k in c["assumed"] + ["population"], "%s %s: the game's own estimate is labelled as one" % [id, k])
			if f["v"] != null:
				ok(d.sources.has(f["source"]) and String(f["date"]) != "", "%s %s has a source and a date" % [id, k])
				if not k in ["capital"] and f["v"] is float and f["source"] != "peers":
					ok(int(year.search(String(f["date"])).get_string()) <= 2025, "%s %s is from before the start: %s" % [id, k, f["date"]])
				if String(f["date"]).begins_with("since "):
					ok(String(f["date"]).trim_prefix("since ") <= "2026-01-01", "%s %s took office before the start" % [id, k])
		for spec: Array in CountryData.LEVELS:
			var f: Dictionary = c["facts"]["levels"][spec[1]]
			ok(f["v"] != null and d.sources.has(f["source"]) and f["status"] in ["verified", "estimated"], "%s %s has a value, a source and a status" % [id, spec[1]])
			ok(float(f["v"]) >= 0.0 and float(f["v"]) <= (200.0 if spec[2] == "% of GDP" else 100.0) or spec[1] == "investment", "%s %s is possible: %s" % [id, spec[1], f["v"]])
		for side: String in ["buyers", "sellers"]:
			var all := 0.0
			for p: Array in c[side]:
				ok(d.countries.has(p[0]) and p[0] != id and float(p[1]) > 0.0, "%s trades with a real partner: %s" % [id, p])
				all += float(p[1])
			ok(all <= 101.0, "%s %s add up to no more than everything" % [id, side])
		for k: String in c["past"]:
			ok((c["past"][k] as Array).size() in [0, 10], "%s %s: ten years or none" % [id, k])
		var house: Dictionary = c["parliament"]
		if not house.is_empty():
			var seats := 0
			for p: Array in house["parties"]: seats += int(p[2])
			ok(seats <= int(house["seats"]) and seats * 4 >= int(house["seats"]) * 3, "%s: %d of %d seats belong to a party" % [id, seats, house["seats"]])
			ok((house["parties"] as Array).any(func(p: Array) -> bool: return int(p[3]) == 1), "%s: someone governs" % id)


## Every country can be governed for two years with the real data, and every month offers something to decide.
func test_every_country_plays_1() -> void: _play_group(0)
func test_every_country_plays_2() -> void: _play_group(1)
func test_every_country_plays_3() -> void: _play_group(2)
func test_every_country_plays_4() -> void: _play_group(3)


func _play_group(group: int) -> void:
	var d := CountryData.load_file()
	var content := d.content()
	var n := -1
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
		ok(quiet >= 2 and quiet <= 17, "%s: requests interrupt the plan without filling it (%d quiet months of 24)" % [id, quiet])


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


## A slump abroad reaches the countries that sell there, and sanctions hurt most between close partners.
func test_trade_ties() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("AUS", 1)
	var calm := SimEconomy.partners(g, "AUS")
	g.s["c"]["CHN"]["growth"] = -6.0
	ok(SimEconomy.partners(g, "AUS") < calm - 0.5, "Australia feels a Chinese slump")
	ok(absf(SimEconomy.partners(g, "MEX")) < 0.6, "Mexico, which sells elsewhere, hardly does")
	ok(g.trade_share("MEX", "USA") > 40.0 and g.trade_share("MEX", "KEN") <= 1.0, "trade shares follow the published figures")


## What the briefing says about quarrels, dams and detentions has to fit the two countries.
func test_disputes_and_rivers() -> void:
	var d := CountryData.load_file()
	var g := Sim.new(d.countries, d.content())
	g.new_game("FRA", 1)
	for p: Array in [["ISR", "PSE", -50], ["DZA", "MAR", -30], ["SRB", "XKX", -30], ["ARM", "AZE", -5], ["UKR", "BLR", -30], ["IND", "CHN", 0], ["VEN", "GUY", -30], ["ETH", "ERI", -30]]:
		ok(g.rel(p[0], p[1]) <= float(p[2]), "%s and %s are at odds: %d" % [p[0], p[1], roundi(g.rel(p[0], p[1]))])
	ok("SDN" in d.countries["EGY"]["upstream"] and "ETH" in d.countries["SDN"]["upstream"] and "TUR" in d.countries["SYR"]["upstream"], "great rivers flow the right way")
	ok(not "ISR" in d.countries["PSE"]["upstream"] and not "KHM" in d.countries["THA"]["upstream"], "no dams where no river arrives")
	ok(not d.countries["BGR"]["own_money"] and d.countries["SWE"]["own_money"], "Bulgaria uses the euro")


## Lenders rescue a country once. The second time they stop, the government is gone.
func test_second_default_ends_the_government() -> void:
	var g := Sim.new(Fixture.countries(), Fixture.content())
	g.new_game("T02", 4)
	for i in 60:
		if not g.s["over"].is_empty(): break
		g.me()["balance"] = -40.0
		g.me()["stability"] = 80.0
		SimPolitics.lenders(g)
		g.s["month"] = int(g.s["month"]) + 1
		SimEffects.age_mods(g)
	ok(g.s["over"].get("kind", "") == "ousted", "two defaults in five years end the government")
