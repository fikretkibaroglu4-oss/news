extends SceneTree
## Shows, for each text in a file, what the language model answered word for word, what the engine changed or added, and what came of it:
## STATECRAFT_MIND=folder godot --headless --path game -s res://tests/trace.gd -- FILE
## More words after FILE: plain (the model as published, without our training), shown (the same, with the form explained and examples in every question),
## given (no model: the right answers written in the file, to see what the engine does with them), bare (given, without a reading of what follows).
## Lines: law COUNTRY | text   more | text (changes the last draft)   talk COUNTRY WITH | text   event COUNTRY | situation | text

var g: Sim
var mind: Mind
var raw := []
var times := []
var how := ""
var given := {}
var turn := 0


func _init() -> void: run.call_deferred()


func ask(task: String, text: String) -> String:
	var t := Time.get_ticks_usec()
	var a := ""
	if how in ["given", "bare"]:
		var key: String = {Study.LAW: "order", Study.DEAL: "order", Study.PLACE: "place " + text.get_slice(": ", 1), Study.MEAN: "mean", Study.STAKE: "stake", Study.IDEAS: "ideas"}[task]
		var list: Array = given.get(key, [])
		a = "" if list.is_empty() or how == "bare" and task in [Study.MEAN, Study.STAKE] else String(list[0]).replace(" // ", "\n")
		if list.size() > 1: list.pop_front()
		if list.is_empty() and task == Study.PLACE: a = "other"
	else: a = mind.tell(task, text)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	raw.append([{Study.LAW: "order", Study.DEAL: "talks", Study.PLACE: "belongs to", Study.MEAN: "follows", Study.STAKE: "stake", Study.IDEAS: "ideas"}[task], text.get_slice("\n", text.count("\n")) if task in [Study.LAW, Study.DEAL] else text, a, ms])
	return a


func run() -> void:
	var data := CountryData.load_file()
	how = (OS.get_cmdline_user_args() + PackedStringArray([""]))[1]
	mind = Mind.new()
	root.add_child(mind)
	var t0 := Time.get_ticks_msec()
	if how in ["plain", "shown"]: mind.trained = 0.0
	if how == "shown": mind.hints = _hints()
	if not how in ["given", "bare"]: mind.warm()
	if not how in ["given", "bare"] and not mind._ready_to_ask():
		print("no model: ", mind.trouble)
		quit(1)
		return
	print("model ready after %.1f s, %d threads" % [(Time.get_ticks_msec() - t0) / 1000.0, Mind.threads()])
	var draft := []
	var texts := ""
	var all := FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]).split("\n", false)
	for n in all.size():
		var l := all[n]
		if l[0] in "#>?": continue
		given = {}
		for k in range(n + 1, all.size()):
			if not all[k][0] in ">?": break
			if all[k][0] == ">": given.get_or_add(all[k].substr(2).get_slice(" = ", 0), []).append(all[k].substr(all[k].find(" = ") + 3))
		var head := l.get_slice(" | ", 0).split(" ")
		var text := l.get_slice(" | ", 1)
		raw = []
		if head[0] != "more":
			g = Sim.new(data.countries, data.content())
			g.new_game(head[1], 7)
			draft = []
			texts = ""
		print("\n=== PLAYER (%s): %s" % [" ".join(head), l.substr(l.find(" | ") + 3)])
		if head[0] == "talk":
			var d := Study.deal(g, ask, head[2], [], "", text)
			_raw()
			print("DRAFT  %s %s | %s" % [d["move"], d["argument"], " // ".join(d["lines"])])
			if not (d["table"] as Dictionary).is_empty():
				var c := SimPact.check(g, d["table"])
				if c["barred"] != "": print("ENGINE refuses: ", c["barred"])
				else:
					for p: Dictionary in SimPact.weigh(g, d["table"])["parts"]: print("ENGINE %s: %+.1f to them. %s" % [SimPact.term(g, p["act"]), p["v"], p["why"]])
					print("THEY SAY: ", SimPact.reply(g, head[2], {"kind": d["move"], "argument": d["argument"], "table": d["table"]})["say"])
			for q: String in d["asks"]: print("ASKS   ", q)
			continue
		var situation := ""
		if head[0] == "event":
			situation = text
			text = l.get_slice(" | ", 2)
		var r := Study.law(g, ask, text, draft, situation)
		draft = r["lines"]
		_raw()
		print("DRAFT  [%s] %s" % [r["kind"], " // ".join(r["lines"])])
		for q: String in r["asks"]: print("ASKS   ", q)
		for i: String in r["ideas"]: print("IDEA   ", i)
		for a: Dictionary in r["acts"]:
			print("ENGINE matched who=%s what=%s; heads %.5f (%s); market %s; sum %s each=%s months=%d; fund=%s" % [a["who"], a["what"], SimMade.heads(g, a), "size class from the model" if a.has("heads") else "list of groups", a.get("market", "from the list"), a.get("sum", a.get("rate", "-")), a.get("each", "-"), a["months"], a["fund"]])
			if not (a["guessed"] as Array).is_empty(): print("ENGINE marks as not written by the player: ", a["guessed"])
			var s: Dictionary = a.get("sense", {})
			print("ENGINE keeps of the reading: %s" % ("nothing" if s.is_empty() else "better %s, worse %s, for %s, against %s" % [s["better"], s["worse"], s["for"], s["against"]]))
		if (r["acts"] as Array).is_empty(): continue
		var c := SimMade.check(g, r["acts"])
		if c["barred"] != "":
			print("ENGINE refuses: ", c["barred"])
			continue
		var k := SimMade.cost(g, r["acts"])
		var est := {}
		for e: Dictionary in SimEffects.estimate(g, SimMade.effects(g, r["acts"])): est[e["m"]] = snappedf(float(est.get(e["m"], 0.0)) + float(e["now"]) + float(e["later"]), 0.01)
		print("RESULT costs %s, raises %s a year%s; %s; passes %d%%" % [Fmt.money(float(g.me()["gdp"]) * k["out"] / 100.0), Fmt.money(float(g.me()["gdp"]) * k["in"] / 100.0), " (sum assumed by the engine)" if k["assumed"] else "", est, roundi(SimMade.chance(g, r["acts"]) * 100.0)])
	if how in ["given", "bare"]:
		quit()
		return
	times.sort()
	print("\n%d answers from the model: half within %.1f s, slowest %.1f s" % [times.size(), times[times.size() / 2] / 1000.0, times[-1] / 1000.0])
	mind.rest()
	quit()


func _raw() -> void:
	var sum := 0.0
	for x: Array in raw:
		print("MODEL  [%s, %.1f s] %s\n       -> %s" % [x[0], x[3] / 1000.0, x[1], String(x[2]).replace("\n", " // ")])
		sum += x[3]
		times.append(x[3])
	print("       %.1f s together" % (sum / 1000.0))


## The form in words, and examples of it from the training data (none of them like the texts in tests/strange.txt).
func _hints() -> Dictionary:
	var out := {}
	var parts := FileAccess.get_file_as_string("res://tests/hints.txt").split("\n[", false)
	for p: String in parts:
		var name_ := p.get_slice("]", 0).trim_prefix("[")
		out[{"law": Study.LAW, "deal": Study.DEAL, "place": Study.PLACE, "mean": Study.MEAN, "stake": Study.STAKE, "ideas": Study.IDEAS}[name_]] = "\n" + p.substr(p.find("]") + 1).strip_edges()
	return out
