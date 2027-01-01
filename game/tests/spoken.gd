extends SceneTree
## Measures how well orders in plain words are read, through the game's own code, with the language model if it is there and then without it.
##   godot --headless --path game -s res://tests/spoken.gd [-- tuned | held | last] [all]     "all" prints every sentence, otherwise only the wrong ones
## STATECRAFT_MIND names the folder with the program and the model, if it is not build/mind.

func _init() -> void: _go.call_deferred()


func _go() -> void:
	RenderingServer.render_loop_enabled = false
	GameFiles.autosave_path = "user://saves/test_spoken.statecraft"
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	m.start_game("DEU", 3)
	var wanted := OS.get_cmdline_user_args()
	var part := ""
	var sum := {}
	for l: String in FileAccess.get_file_as_string("res://tests/spoken.txt").split("\n", false):
		if l.begins_with("["): part = l.trim_prefix("[").trim_suffix("]")
		if not " | " in l or l.begins_with("#") or part in ["topics", "past"] or not (wanted.is_empty() or part in wanted or wanted == PackedStringArray(["all"])): continue
		Reader.last = {}
		m.sim.s.erase("talk")
		var start := Time.get_ticks_msec()
		var got: Dictionary = await m.mind.read(m, l.get_slice(" | ", 0))
		var ms := Time.get_ticks_msec() - start
		var s: Dictionary = sum.get_or_add(part, {"n": 0, "right": 0, "sure_wrong": 0, "offered": 0, "ms": [], "with": 0})
		var all := []
		var first := []
		var sure := false
		for r: Dictionary in got["results"]:
			if (r["readings"] as Array).is_empty(): continue
			if not r.get("none", false): first.append(name_of(r["readings"][0]))
			sure = sure or r["sure"]
			for x: Dictionary in r["readings"]: all.append(name_of(x))
		var right := fits(first, l.get_slice(" | ", 1))
		s["n"] += 1
		s["right"] += int(right)
		s["offered"] += int(right or fits(all, l.get_slice(" | ", 1)))
		s["sure_wrong"] += int(not right and sure)
		s["with"] += int(m.mind.used)
		(s["ms"] as Array).append(ms)
		if not right or "all" in wanted: print("%s %4d ms  %s -> %s%s" % ["  right" if right else "  WRONG", ms, l, first, "" if sure else " (asks back: %s)" % [all]])
	for p: String in sum:
		var s: Dictionary = sum[p]
		(s["ms"] as Array).sort()
		print("%s: %d of %d right, %d right or among the choices, %d wrong without asking. Median %.1f s, longest %.1f s. Read with the model: %d%s" % [p, s["right"], s["n"], s["offered"], s["sure_wrong"], s["ms"][s["ms"].size() / 2] / 1000.0, s["ms"][-1] / 1000.0, s["with"], "" if m.mind.trouble == "" else " (" + m.mind.trouble + ")"])
	if wanted.is_empty() or "topics" in wanted or "past" in wanted: await _judged(m, wanted)
	m.mind.rest()
	quit()


## Which published figure answers a question, and which earlier decision it speaks of.
func _judged(m: Main, wanted: PackedStringArray) -> void:
	m.start_game("DEU", 3)
	for said: String in ["Raise income tax", "Cap the rents", "More money for the police", "Put higher taxes on cigarettes and alcohol", "Shut down all nuclear reactors", "Let fewer immigrants in", "More money for schools"]:
		var r: Dictionary = Reader.read(m, said)[0]
		m.decide(r["readings"][0]["p"])
		m.sim.end_month()
		m.sim.s["over"] = {}
	print("Decided: ", (SimMemory.mind(m.sim)["deeds"] as Array).map(func(d: Dictionary) -> String: return d["title"]))
	m.mind.warm()
	var on := m.mind._ready_to_ask()
	var part := ""
	var sum := {}
	for l: String in FileAccess.get_file_as_string("res://tests/spoken.txt").split("\n", false):
		if l.begins_with("["): part = l.trim_prefix("[").trim_suffix("]")
		if not " | " in l or l.begins_with("#") or not part in ["topics", "past"] or not (wanted.is_empty() or part in wanted): continue
		var q := l.get_slice(" | ", 0)
		var want := l.get_slice(" | ", 1)
		var got := []
		for with: bool in [false, true]:
			Reader.ask = m.mind._ask if with and on else Callable()
			var words: PackedStringArray = Reader.place(m, q)[1]
			got.append(Sources.topic_in(q, words) if part == "topics" else String(Advisor._memory(m, q, words)["title"]))
		Reader.ask = Callable()
		var s: Array = sum.get_or_add(part, [0, 0, 0])
		s[0] += 1
		for i in 2: s[i + 1] += int(got[i] == ("" if want == "none" else want) if part == "topics" else String(got[i]).begins_with(want))
		print("  %s -> without %s, with %s" % [l, got[0], got[1]])
	for p: String in sum: print("%s: of %d right without the model %d, with it %d" % [p, sum[p][0], sum[p][1], sum[p][2]])


static func name_of(x: Dictionary) -> String:
	var p: Dictionary = x.get("p", {"kind": "page", "id": "page"})
	match String(p["kind"]):
		"lever": return p["id"] + ("+" if int(p["by"]) > 0 else "-")
		"own": return p["id"] + ("+" if p["way"] == "up" else "-")
		"action": return "act_" + p["id"]
		"project": return "build_" + p["id"]
	return String(p["kind"])


static func fits(got: Array, want: String) -> bool:
	for w in want.split(" "):
		if w == "none":
			if got.is_empty(): return true
		elif Array(w.split("&")).all(func(x: String) -> bool: return x in got): return true
	return false
