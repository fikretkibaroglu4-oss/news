extends SceneTree
## What must hold (H in docs/core/expectations.md). godot --headless --path game -s res://core/checks/checks.gd -- GROUP [seed ...]; tools/core/check.py runs all groups.
## Every line is "ok" or "FAIL" with what was found; the exit code counts the failures.
const S := preload("res://core/state.gd")
const LAWS := {
	"give": {"act": "give", "amount": {"value": 10, "unit": "percent of pay"}, "who": {"income_below": {"value": 60, "unit": "percent of usual"}}},
	"tax": {"act": "tax", "on": "tobacco", "amount": {"value": 50, "unit": "percent of price"}, "share": 0.2},
	"provide": {"act": "provide", "service": "health", "amount": {"value": 20, "unit": "percent"}},
	"meals": {"act": "provide", "service": "meals", "amount": {"value": 1, "unit": "meals a day"}, "who": {"place": "country"}},
	"forbid": {"act": "forbid", "what": "child work", "inspectors": 1000, "share": 0.2}}
var bad := 0
var args := OS.get_cmdline_user_args()


func say(fine: bool, what: String, found := "") -> void:
	print("%s %s%s" % ["ok  " if fine else "FAIL", what, "" if found.is_empty() else ": " + found]); if not fine: bad += 1


func _init() -> void:
	match args[0]:
		"same": same()
		"books": books()
		"repeat": repeat()
		"possible": possible()
		"extreme": extreme()
		"fuzz": fuzz()
		"source": source()
		"door": door()
		"burden": burden()
		"speed": speed()
	quit(mini(bad, 100))


static func law(what: String) -> Dictionary: return {"do": "propose", "law": (LAWS[what] as Dictionary).duplicate(true)}


## A world of its own for one country, without the trade of the others.
static func alone(c: Core, i: int, commands := [], months := 0) -> CoreState.Land: return c.ahead(i, commands, months)


func same() -> void:
	var c := Core.new(); c.begin()
	for what: String in LAWS:
		var odd := PackedStringArray()
		for i in c.world.lands.size():
			if i % 4 != int(args[1]): continue
			var w := [null, null]
			for twice in 2:
				var t := CoreState.new(); t.lands = [c.world.lands[i].copy()]; Core.apply(t.lands[0], law(what), 0)
				for m in 120:
					if twice == 1 and m % 12 == 6: Core.apply(t.lands[0], law(what), m)
					Core.run(t, 0); t.month += 1
				w[twice] = t.lands[0]
			if w[0].x != w[1].x or str(w[0].laws) != str(w[1].laws): odd.append(c.world.lands[i].id)
		say(odd.is_empty(), "the same law ten times is the law once, 120 months, %s, part %s of the countries" % [what, args[1]], ", ".join(odd))
	# More of it is really more, and ten small steps are one big one.
	var less := PackedStringArray(); var unlike := PackedStringArray()
	for i in c.world.lands.size():
		if i % 4 != int(args[1]): continue
		var one := [law("provide"), {"do": "change", "id": 1, "add": {"amount": 10}}]; var ten := [law("provide")]
		for k in 10: ten.append({"do": "change", "id": 1, "add": {"amount": 1}})
		var base := alone(c, i, [law("provide")], 48); var a := alone(c, i, one, 48); var b := alone(c, i, ten, 48); var id := c.world.lands[i].id
		if a.x != b.x: unlike.append(id)
		if a.x[S.STAFF] + a.x[S.STAFF + 3] <= base.x[S.STAFF] + base.x[S.STAFF + 3] or a.laws[0]["costs"] <= base.laws[0]["costs"]: less.append(id)
	say(unlike.is_empty(), "ten steps of one are one step of ten", ", ".join(unlike)); say(less.is_empty(), "more places bring more staff or trainees and cost more", ", ".join(less))


func books() -> void:
	var c := Core.new(); c.begin(int(args[1])); var w := c.world; var worst := {"claims": 0.0, "debt": 0.0, "ledger": 0.0, "heads": 0.0, "staff": 0.0}; var where := {}
	var turned := PackedFloat64Array(); turned.resize(w.lands.size()); var debt0 := PackedFloat64Array(); var sign_ := 0.0
	for i in w.lands.size():
		debt0.append(w.lands[i].x[S.DEBT] + w.lands[i].x[S.DEBT + 1])
		for k: String in ["provide", "give", "meals"] if i % 3 == 0 else ["forbid", "tax"] if i % 3 == 1 else []: Core.apply(w.lands[i], law(k), 0)
	for m in 720:
		var before := []
		for l in w.lands:
			var pop := 0.0
			for h in 220: pop += l.x[S.HEADS + h]
			var trained := PackedFloat64Array()
			for s in 3: var q := S.STAFF + s * 4; trained.append_array([l.x[q] + l.x[q + 1] + l.x[q + 2], l.x[q] + l.x[q + 1], l.x[q + 2], l.x[q + 3]])
			before.append([pop, trained])
		c.step()
		for i in w.lands.size():
			var l := w.lands[i]; var x := l.x; var n := S.NOW; turned[i] += x[n + S.N_OUTPUT] / 12.0
			var all := 0.0
			for a in S.ACCOUNTS: all += x[S.PURSE + a]
			_worst(worst, where, "claims", absf(all) / turned[i], l.id); sign_ += signf(all)
			_worst(worst, where, "debt", absf(x[S.PURSE + CoreAccounts.STATE] - x[S.FUND] + x[S.DEBT] + x[S.DEBT + 1]) / turned[i], l.id)
			var due := debt0[i]      # what was owed, what was spent, what came in: from the lines of the budget alone
			for k in 22: due += x[S.LEDGER + k] * (-1.0 if k < 7 or k == 19 or k == 20 else 1.0)
			_worst(worst, where, "ledger", absf(due - x[S.DEBT] - x[S.DEBT + 1]) / turned[i], l.id)
			var pop := 0.0
			for h in 220: pop += x[S.HEADS + h]
			_worst(worst, where, "heads", absf(pop - before[i][0] - (x[n + S.N_BORN] - x[n + S.N_DIED] + x[n + S.N_MOVED]) / 12.0) / pop, l.id)
			for s in 3:      # trained people: those before, minus who left for good or lost touch, plus who finished
				var t: PackedFloat64Array = before[i][1]; var q := S.STAFF + s * 4; var now := x[q] + x[q + 1] + x[q + 2]
				var should := t[s * 4] - t[s * 4 + 1] * (1.0 - exp(-CoreServices.LEAVE[s] / 12.0)) - t[s * 4 + 2] * (1.0 - exp(-CoreServices.DRIFT / 12.0)) + t[s * 4 + 3] * (1.0 - exp(-1.0 / 12.0 / CoreServices.TRAIN[s]))
				_worst(worst, where, "staff", absf(now - should) / maxf(1.0, now), l.id)
	for k: String in worst: say(worst[k] <= 1e-9, "books, 60 years, %s" % k, "largest error %s (%s)" % [String.num_scientific(worst[k]).left(5) + String.num_scientific(worst[k]).right(4), where.get(k, "")])
	print("     errors of the claims lean to one side by %.2f (0 = none, 1 = all)" % (absf(sign_) / 720.0 / w.lands.size()))


func _worst(w: Dictionary, where: Dictionary, k: String, v: float, id: String) -> void: if v > w[k] or is_nan(v): w[k] = v; where[k] = id


func repeat() -> void:
	var run := func(seed: int, trying: bool, saving: bool) -> Core:
		var c := Core.new(); c.begin(seed)
		for m in 60:
			if m == 7: for id: String in ["first", "last"]: var at := 0 if id == "first" else c.world.lands.size() - 1; c.command(c.world.lands[at].id, law("give"))
			if trying and m % 10 == 3: c.tryout(c.world.lands[m].id, [[law("provide")], [law("forbid"), {"do": "nonsense"}]], 24)
			if saving and m == 30:
				var was := c; was.save("user://core_check.save"); c = Core.new(); c.begin(99); var odd := c.load_from("user://core_check.save"); say(odd.is_empty(), "a save fits", ", ".join(odd))
			c.step()
		return c
	var a: Core = run.call(5, false, false); var alike := func(b: Core) -> bool:
		for i in a.world.lands.size(): if a.world.lands[i].x != b.world.lands[i].x or str(a.world.lands[i].laws) != str(b.world.lands[i].laws): return false
		return a.world.month == b.world.month and a.world.market == b.world.market and a.world.level == b.world.level and a.world.record == b.world.record
	say(alike.call(run.call(5, false, false)), "same seed and commands, same world"); say(alike.call(run.call(5, false, true)), "saved and loaded half way, same world"); say(alike.call(run.call(5, true, false)), "trying out changes nothing"); say(not alike.call(run.call(6, false, false)), "another seed, another world")


## Nothing that cannot be: in every country, every year, for each seed; also after the heaviest shocks.
func possible() -> void:
	for seed_: String in args.slice(1):
		var c := Core.new(); c.begin(absi(int(seed_))); var w := c.world; var odd := {}; var heavy := int(seed_) < 0
		for y in 60:
			if heavy and y in [2, 20]:      # a third of machines, a tenth of the young, a third of staff and half of what the state had built: all countries at once
				for l in w.lands:
					l.x[S.CAPITAL] *= 0.67; l.x[S.CAPITAL + 1] *= 0.5; l.x[S.GAP] -= 0.3
					for k in range(40, 80): l.x[S.HEADS + k] *= 0.9
					for k in 12: l.x[S.STAFF + k] *= 0.67
			for m in 12: c.step()
			for l in w.lands:
				var x := l.x; var n := S.NOW
				for v in x: if not is_finite(v): odd["%s not a number in year %d" % [l.id, y]] = 1; break
				for r: Array in [["heads", S.HEADS, 220], ["capital", S.CAPITAL, 2], ["living", S.LIVING, 10], ["staff", S.STAFF, 12], ["built", S.BUILT, 3], ["years", S.YEARS, 22], ["habit", S.HABIT, 4], ["output", n + S.N_OUTPUT, 1]]:
					for k: int in r[2]: if x[r[1] + k] < 0.0: odd["%s %s below nothing" % [l.id, r[0]]] = y
				for r: Array in [["jobless", n + S.N_JOBLESS], ["paid", S.PAID], ["reach", n + S.N_REACH], ["gini", n + S.N_GINI], ["meals", n + S.N_MEALS]]: if x[r[1]] < 0.0 or x[r[1]] > 1.0: odd["%s %s outside 0 to 1" % [l.id, r[0]]] = y
				for k in S.CONDS: if CoreTables.conds[k] not in ["integrity", "order", "knowhow"] and l.level(k) < 0.0: odd["%s %s below nothing" % [l.id, CoreTables.conds[k]]] = y
				if l.level(7) > 20.0 or l.level(3) > 100.0 or l.level(4) > 100.0 or l.level(0) > 1000.0 or l.level(1) > 1000.0: odd["%s more than all" % l.id] = y
		say(odd.is_empty(), "nothing impossible, 60 years, seed %s%s" % [seed_, ", with two disasters everywhere" if heavy else ""], "; ".join(PackedStringArray(odd.keys().slice(0, 6))))


static func broken(l: CoreState.Land) -> String:
	for t: Array in S.TABLE:
		for k: int in t[2]:
			var v := l.x[t[1] + k]
			if not is_finite(v): return "%s: %s is no number" % [l.id, t[0]]
			if v < 0.0 and t[0] in ["heads", "living", "staff", "built", "capital", "years", "habit"]: return "%s: %s below nothing" % [l.id, t[0]]
	return "%s: output %.0f %% off what can be made" % [l.id, l.x[S.GAP] * 100.0] if absf(l.x[S.GAP]) > 1.0 else ""


## Laws that no sane government would pass, ten years each.
func extreme() -> void:
	var c := Core.new(); c.begin(); var wild := []
	for on: String in ["pay", "profit", "goods", "imports"]: for v: float in [900.0, -900.0]: wild.append({"act": "tax", "on": on, "amount": {"value": v, "unit": "points"}})
	for v: float in [9000.0, -900.0]: wild.append({"act": "tax", "on": "tobacco", "share": 1.0, "amount": {"value": v, "unit": "percent of price"}})
	for s: String in ["health", "schools", "safety", "roads"]: for v: float in [1e6, -100.0, -1000.0]: wild.append({"act": "provide", "service": s, "amount": {"value": v, "unit": "percent"}})
	wild.append_array([{"act": "give", "amount": {"value": 1e5, "unit": "percent of pay"}}, {"act": "provide", "service": "roads", "amount": {"value": 1e15, "unit": "dollars a year"}}, {"act": "provide", "service": "meals", "amount": {"value": 1e4, "unit": "meals a day"}}, {"act": "provide", "service": "safety", "amount": {"value": 1e12, "unit": "places"}}, {"act": "forbid", "what": "child work", "share": 1.0, "inspectors": 1e12},
		{"act": "give", "amount": {"value": 9e16, "unit": "dollars a month"}}, {"act": "provide", "service": "health", "amount": {"value": 9e16, "unit": "places"}}, {"act": "provide", "service": "roads", "amount": {"value": 9e16, "unit": "percent"}}, {"act": "tax", "on": "goods", "amount": {"value": 9e16, "unit": "points"}}, {"act": "tax", "on": "imports", "amount": {"value": 9e16, "unit": "points"}}, {"act": "tax", "on": "tobacco", "share": 1.0, "amount": {"value": 9e16, "unit": "percent of price"}}])
	for k in wild.size():
		if k % 3 != int(args[1]): continue
		var odd := PackedStringArray()
		for i in range(k % 5, c.world.lands.size(), 5): var b := broken(c.ahead(i, [{"do": "propose", "law": wild[k]}], 120)); if not b.is_empty(): odd.append(b)
		say(odd.is_empty(), "an absurd law breaks nothing: %s" % JSON.stringify(wild[k]), "; ".join(odd.slice(0, 4)))


## Every government passes laws by chance, often wild, for thirty years, in one world.
func fuzz() -> void:
	var c := Core.new(); c.begin(int(args[1])); var r := RandomNumberGenerator.new(); r.seed = int(args[1]); var odd := {}; var many := 0
	for m in 360:
		for l in c.world.lands:
			if r.randf() > 0.04: continue
			var d: Dictionary = (LAWS[LAWS.keys()[r.randi() % LAWS.size()]] as Dictionary).duplicate(true); var size := exp(r.randfn(0.0, 1.5))
			if d.has("amount"): d["amount"]["value"] *= size * (-1.0 if d["act"] != "give" and d.get("service") != "meals" and r.randf() < 0.4 else 1.0)
			if d["act"] == "provide" and d["service"] == "health": d["service"] = ["health", "schools", "safety", "roads"][r.randi() % 4]
			if d["act"] == "tax" and r.randf() < 0.8: d["on"] = ["pay", "profit", "goods", "imports"][r.randi() % 4]; d["amount"]["unit"] = "points"; d["amount"]["value"] *= 0.1; d.erase("share")
			if r.randf() < 0.3: d["until"] = r.randi() % 120
			var a := c.command(l.id, {"do": "propose", "law": d}); many += 1
			if not a.has("id"): odd[str(a)] = 1
		c.step()
		if m % 12 == 0: for l in c.world.lands: var b := broken(l); if not b.is_empty(): odd[b] = m
	say(odd.is_empty(), "%d laws by chance in one world, thirty years, seed %s" % [many, args[1]], "; ".join(PackedStringArray(odd.keys().slice(0, 5))))


func source() -> void:
	var c := Core.new(); c.begin(); var codes := RegEx.create_from_string("\\b[A-Z]{3}\\b"); var found := []; var dir := "res://core/"
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for m in codes.search_all(FileAccess.get_file_as_string(dir + f)): if c.world.index.has(m.get_string()): found.append("%s in %s" % [m.get_string(), f])
	say(found.is_empty(), "no country is named in the code of the core", ", ".join(found))
	var told := 0; var hidden := 0
	for l in c.world.lands:
		for what: String in l.src:
			if int(l.src[what][2]) == 0:
				hidden += 1
				if what in CoreTables.conds or what in CoreTables.acts["figures"]: if c.figure(l.id, what)["value"] != null: told += 1
				for r: Dictionary in CoreWhy.compare(c.ahead(c.world.index[l.id], [law("provide")], 1), l, 99) if what in CoreTables.conds else []: if r["figure"] == what and (r["with"] != null or r["without"] != null): told += 1
	say(told == 0, "what nobody publishes is told to nobody", "%d figures are stand-ins, %d of them told" % [hidden, told])


func door() -> void:
	var c := Core.new(); c.begin(); var id := c.world.lands[0].id; var was := c.world.lands[0].x.duplicate()
	var wrong := {
		"act": {"act": "require", "amount": {"value": 1, "unit": "places"}}, "argument": {"act": "provide", "service": "health", "amount": {"value": 1, "unit": "places"}, "colour": "red"}, "unit": {"act": "give", "amount": {"value": 1, "unit": "points"}},
		"unit that does not fit": {"act": "provide", "service": "roads", "amount": {"value": 1, "unit": "places"}}, "service": {"act": "provide", "service": "harvests", "amount": {"value": 1, "unit": "places"}}, "filter": {"act": "give", "amount": {"value": 1, "unit": "percent of pay"}, "who": {"farmers": true}},
		"condition": {"act": "give", "amount": {"value": 1, "unit": "percent of pay"}, "only_if": [{"figure": "harvest", "is": "below", "value": 1}]}, "no amount": {"act": "give"}, "no number": {"act": "tax", "on": "pay", "amount": {"unit": "points"}}, "nothing": {}, "habit": {"act": "forbid", "what": "dancing"}}
	for k: String in wrong:
		var r := c.command(id, {"do": "propose", "law": wrong[k]}); say(not r.has("id") and not ((r["unknown"] as Array) + (r.get("missing", []) as Array)).is_empty(), "comes back by name: " + k, str(r))
	say(c.world.lands[0].laws.is_empty() and c.world.lands[0].x == was, "and nothing has happened"); say(c.command("XYZ", {}).has("unknown"), "no such country"); say(c.command(id, {"do": "dance"}).has("unknown"), "no such command"); say(c.command(id, {"do": "change", "id": 77, "add": {"amount": 1}}).has("unknown"), "no such law")
	# What a careless caller or a language model may send. All of it comes back, nothing of it happens.
	var give := {"act": "give", "amount": {"value": 20.0, "unit": "dollars a month"}}; var ban := {"act": "forbid", "what": "smoking"}; var before: int = c.world.lands[0].laws.size()
	for odd: Variant in ["give everybody money", 7, null, {"act": ["give"]}, give.merged({"amount": {"value": NAN, "unit": "dollars a month"}}, true), give.merged({"amount": {"value": INF, "unit": "dollars a month"}}, true), give.merged({"amount": {"value": 1e300, "unit": "dollars a month"}}, true), give.merged({"amount": {"value": "20", "unit": "dollars a month"}}, true), give.merged({"amount": 20}, true),
			give.merged({"who": "children"}), give.merged({"who": {"age": 5}}), give.merged({"who": {"age": [60, 10]}}), give.merged({"who": {"age": ["a", "b"]}}), give.merged({"who": {"pupils": "yes"}}), give.merged({"who": {"income_below": {"value": "poor", "unit": "dollars a day"}}}), give.merged({"only_if": "debt"}), give.merged({"only_if": ["debt"]}), give.merged({"only_if": {"figure": "debt", "is": "above", "value": 1}}), give.merged({"only_if": [{"figure": "debt", "is": "above", "value": "x"}]}),
			give.merged({"from": -5}), give.merged({"until": "soon"}), ban.merged({"share": 5}), ban.merged({"inspectors": -500}), ban.merged({"inspectors": NAN})]:
		var back := c.command(id, {"do": "propose", "law": odd}); say(not back.has("id") and not ((back.get("unknown", []) as Array) + (back.get("missing", []) as Array)).is_empty() and c.world.lands[0].laws.size() == before, "senseless law comes back: " + str(odd).left(90), str(back))
	var real := c.command(id, {"do": "propose", "law": give}); var kept := str(c.laws(id))
	for odd: Dictionary in [{"add": {"amount": "much"}}, {"set": {"amount": NAN}}, {"set": {"amount": {"value": 3}}}, {"add": {"amount": -500.0}}, {"end": -5}, {"end": "soon"}, {"add": 5}, {"set": {"share": 3}}, {"set": {"amount": 5.0, "colour": "red"}}]:
		say(c.command(id, odd.merged({"do": "change", "id": real["id"]})).has("unknown") and str(c.laws(id)) == kept, "senseless change comes back, and no half of it is done: " + str(odd))
	var one := Core.new(); one.begin(); one.command(id, {"do": "propose", "law": ban.merged({"share": 0.2})}); say(one.command(id, {"do": "propose", "law": ban.merged({"share": 0.9})}).has("amends") and one.laws(id).size() == 1, "the same ban with another share is one law, not two")
	c.command(id, {"do": "change", "id": real["id"], "end": 0})
	# Understood but uncountable: kept, not carried out, until a share is given.
	var blind := ""
	for l in c.world.lands: if not l.known("smoking"): blind = l.id; break
	var r := c.command(blind, {"do": "propose", "law": {"act": "forbid", "what": "smoking", "inspectors": 500}}); say(r.has("id") and not (r["uncounted"] as Array).is_empty(), "uncountable: kept and named", str(r))
	var i: int = c.world.index[blind]; var still := c.ahead(i, [], 24); var twin := Core.new(); twin.begin(); say(still.x == twin.ahead(i, [], 24).x, "and not carried out"); c.command(blind, {"do": "change", "id": r["id"], "set": {"share": 0.3}}); say(c.ahead(i, [], 24).x[S.HABIT] < 0.95, "until a share is given")
	var t := c.tryout(id, [[{"do": "propose", "law": wrong["act"]}], [law("give")], []], 24); say(t.size() == 3 and not (t[0]["open"] as Array).is_empty() and (t[0]["changed"] as Array).is_empty() and not (t[1]["changed"] as Array).is_empty() and (t[2]["changed"] as Array).is_empty(), "a try-out with something unknown answers and goes on")
	print("     example: ", JSON.stringify(t[1]).left(900))
	# A condition of the country is asked every month.
	var rich := law("give"); rich["law"]["only_if"] = [{"figure": "population", "is": "above", "value": 1e12}]; say(c.ahead(0, [rich], 24).x == c.ahead(0, [], 24).x, "a law whose condition does not hold does nothing")


## Somebody bears every tax: a year later people can buy less than without it, and no fewer are poor. (Customs once were free: poverty looked at money spent, not at what it buys.)
func burden() -> void:
	var c := Core.new(); c.begin(); c.world.luck = false
	for on: String in ["pay", "goods", "imports", "tobacco"]:
		var odd := PackedStringArray(); var n := 0; var lost := 0.0
		for i in range(0, c.world.lands.size(), 4):
			var l := c.world.lands[i]; var t: Dictionary = c.tryout(l.id, [[{"do": "propose", "law": {"act": "tax", "on": on, "share": 1.0, "amount": {"value": 50 if on == "tobacco" else 5, "unit": "percent of price" if on == "tobacco" else "points"}}}]], 12, 99)[0]
			var heads := 0.0; var sum := 0.0
			for w: Dictionary in t["who"]: heads += w["heads"]; sum += w["heads"] * w["percent"]
			n += 1; lost += sum / heads
			if sum >= 0.0: odd.append("%s live on %.3f%% more" % [l.id, sum / heads])
			for f: Dictionary in t["changed"]: if f["figure"] == "poverty" and f["with"] < f["without"] - 1e-6: odd.append("%s has fewer poor: %.3f, without %.3f" % [l.id, f["with"], f["without"]])
		say(odd.is_empty(), "somebody bears a tax on %s: people can buy %.2f%% less after a year, mean of %d countries" % [on, -lost / n, n], "; ".join(odd.slice(0, 5)))


func speed() -> void:
	var c := Core.new(); var m0 := OS.get_static_memory_usage(); var t := Time.get_ticks_usec(); c.begin(); print("     start %.0f ms; countries in memory %.1f MB (with tables and the file read %.1f)" % [(Time.get_ticks_usec() - t) / 1e3, c.world.lands.size() * (S.SIZE + CoreState.p_size) * 8 / 1e6, (OS.get_static_memory_usage() - m0) / 1e6])
	t = Time.get_ticks_usec()
	for m in 60: c.step()
	print("     a month of %d countries: %.1f ms" % [c.world.lands.size(), (Time.get_ticks_usec() - t) / 6e4]); t = Time.get_ticks_usec()
	for k in 10: c.tryout(c.world.lands[k * 15].id, [[law("provide")], [law("give")], [law("tax")]], 48)
	print("     trying out three laws for four years: %.0f ms" % ((Time.get_ticks_usec() - t) / 1e4)); c.save("user://core_speed.save"); print("     a save: %.0f KB" % (FileAccess.get_file_as_bytes("user://core_speed.save").size() / 1024.0))
