extends SceneTree
## Ideas in a player's own words, from tests/ideas.txt, read by the real language model the way the game reads them:
## STATECRAFT_MIND=folder godot --headless --path game -s res://tests/ideas.gd [-- section ...]
## Counts what came out right, and two kinds of failures: wrong readings, and needless questions (a reasonable person would have understood).
## Where a question is the right answer, asking counts as right.
## These ideas were written before any training example. They must not be used for training, or for choosing between two versions.

var got := {}


func _init() -> void: run.call_deferred()


func run() -> void:
	var data := CountryData.load_file()
	var g := Sim.new(data.countries, data.content())
	g.new_game("DEU", 3)
	var mind := Mind.new()
	root.add_child(mind)
	mind.warm()
	if mind.trouble != "" or not mind._ready_to_ask():
		print("The language model is not there: ", mind.trouble)
		quit(1)
		return
	var wanted := OS.get_cmdline_user_args()
	var section := ""
	for l: String in FileAccess.get_file_as_string("res://tests/ideas.txt").split("\n"):
		if l.begins_with("#") or l.strip_edges() == "": continue
		if l.begins_with("["):
			section = l.trim_prefix("[").trim_suffix("]")
			continue
		if not wanted.is_empty() and not section in wanted: continue
		if not got.has(section): got[section] = {"right": 0, "asked": 0, "wrong": 0, "ms": []}
		var start := Time.get_ticks_msec()
		var r: Array = _try(g, mind, section, l)
		got[section]["ms"].append(Time.get_ticks_msec() - start)
		got[section][r[0]] += 1
		print("%s  [%s] %s\n      -> %s" % [{"right": "ok   ", "asked": "ASKED", "wrong": "WRONG"}[r[0]], section, l, r[1]])
	for s: String in got:
		var ms: Array = got[s]["ms"]
		ms.sort()
		print("TOTAL %-8s right %d, needless questions %d, wrong %d of %d, half of them within %.1f s, the slowest %.1f s" % [s, got[s]["right"], got[s]["asked"], got[s]["wrong"], ms.size(), ms[ms.size() / 2] / 1000.0, ms[-1] / 1000.0])
	mind.rest()
	quit()


func _try(g: Sim, mind: Mind, section: String, l: String) -> Array:
	var text := l.get_slice(" || ", 0)
	var want := l.get_slice(" || ", 1)
	match section:
		"meaning":
			var x := Terms.sense(g, mind.tell(Study.MEAN, "Measure: " + text))
			return ["right" if _sense(g, x, want) else "wrong", JSON.stringify(x)]
		"stakes":
			var x := Terms.stake(mind.tell(Study.STAKE, "Term: " + text))
			return ["right" if _slots(x, want.split(" ")) else "wrong", JSON.stringify(x)]
		"ideas":
			var list := Study.ideas(g, mind.tell, text)
			return ["right" if list.size() >= 2 else "wrong", " / ".join(list) + "   (to be judged by hand)"]
		"talks":
			var p := text.split(" | ")
			# with | table (terms may hold fields of their own) | what they said | text
			var said := p[-1]
			var last := p[-2]
			var on := " | ".join(p.slice(1, -2)).trim_suffix(" >>").trim_suffix(">>").strip_edges()
			var lines: Array = [] if on == "nothing" else Array(on.split(" ; "))
			var id := ""
			for c: String in g.data: if g.data[c]["name"] == p[0]: id = c
			var r := Study.deal(g, mind.tell, id if id != "" else "FRA", lines, last, said)
			var head := want.get_slice(";", 0).strip_edges()
			var rest := want.substr(want.find(";") + 1).strip_edges()
			var shown: String = "%s %s; %s%s" % [r["move"], r["argument"], " ; ".join(r["lines"]), "" if (r["asks"] as Array).is_empty() else "   ask: " + r["asks"][0]]
			var unsure: bool = r["move"] in ["", "unclear", "unsure"] or not (r["asks"] as Array).is_empty()
			if "ask" in head.split("/") and unsure: return ["right", shown]
			var words := Array(head.replace("/", " ").split(" "))
			if not r["move"] in words or r["move"] == "argue" and not r["argument"] in words: return ["asked" if unsure else "wrong", shown]
			if rest == "=" or rest == "" or not ";" in want: return ["right" if r["lines"] == lines else "wrong", shown]
			return ["right" if _acts(r["lines"], rest) else ("asked" if unsure else "wrong"), shown]
		_:
			var draft := []
			var situation := ""
			if section == "amend":
				draft = Array(text.get_slice(" >> ", 0).split(" ; "))
				text = text.get_slice(" >> ", 1)
			elif section == "events":
				situation = text.get_slice(" | ", 0)
				text = text.get_slice(" | ", 1)
			if section == "context": return _context(g, mind, l)
			var r := Study.law(g, mind.tell, text, draft, situation)
			var shown: String = "%s  %s%s" % [r["kind"], " ; ".join(r["lines"]), "" if (r["asks"] as Array).is_empty() else "   ask: " + r["asks"][0]]
			var unsure: bool = r["kind"] in ["", "unclear", "impossible"] or not (r["asks"] as Array).is_empty()
			for w: String in (Array(want.split("/")) if not "~" in want and not " " in want else [want]):
				if w.strip_edges() in ["wish", "question", "unclear", "unsure", "impossible", "ask"]:
					if r["kind"] == w.strip_edges() or w.strip_edges() in ["ask", "unsure", "unclear", "impossible"] and unsure: return ["right", shown]
				elif r["kind"] == "law" and _acts(r["lines"], w): return ["right", shown]
			return ["asked" if unsure else "wrong", shown]
	return ["wrong", "no such section"]


func _context(g: Sim, mind: Mind, l: String) -> Array:
	var head := l.get_slice(" || ", 0).split(" || ")[0]
	var text := l.get_slice(" || ", 1)
	var want := l.get_slice(" || ", 2)
	var got_ := mind.tell(Study.LAW, "%s\nMessage: %s" % [head, text])
	var lines := Array(got_.split("\n", false))
	if want == "question": return ["right" if got_.begins_with("question") else "wrong", got_]
	var unsure := got_.begins_with("unsure") or got_.begins_with("unclear") or "ask: " in got_
	return ["right" if _acts(lines, want) else ("asked" if unsure else "wrong"), " ; ".join(lines)]


## Every act that is wanted is there, and no other.
func _acts(lines: Array, want: String) -> bool:
	var need := Array(want.split(";")).map(func(t: String) -> PackedStringArray: return t.strip_edges().split(" ", false)).filter(func(t: PackedStringArray) -> bool: return not t.is_empty())
	var left := lines.map(func(t: String) -> Dictionary: return Terms.line(t))
	if left.size() != need.size(): return false
	for n: PackedStringArray in need:
		var from := 0
		var side := ""
		if n[0] in ["we", "they"]:
			side = n[0]
			from = 1
		var hit := -1
		for i in left.size():
			if left[i]["do"] in n[from].split("/") and (side == "" or left[i]["side"] == side) and _slots(left[i], n.slice(from + 1)):
				hit = i
				break
		if hit < 0: return false
		left.remove_at(hit)
	return true


func _slots(x: Dictionary, want: Array) -> bool:
	return want.all(func(w: String) -> bool:
		if w.begins_with("!"): return not x.has(w.trim_prefix("!"))
		if not "~" in w: return true
		var all := " ".join(Array(w.get_slice("~", 0).split("/")).map(func(k: String) -> String: return _flat(x.get(k, "")))).to_lower()
		return Array(w.get_slice("~", 1).split("/")).any(func(t: String) -> bool: return t.to_lower() in all))


func _flat(v: Variant) -> String: return " ".join(v) if v is Array else str(v)


## Lists of ids are compared with the names the test uses.
func _sense(g: Sim, x: Dictionary, want: String) -> bool:
	if x.is_empty(): return false
	var y := x.duplicate()
	for k: String in ["for", "against"]: y[k] = (x[k] as Array).map(func(id: String) -> String: return String(SimMade.group(g, id)["name"]))
	return _slots(y, Array(want.split(" ")))
