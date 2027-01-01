extends SceneTree
func _init() -> void: _go.call_deferred()
func _go() -> void:
	RenderingServer.render_loop_enabled = false
	GameFiles.autosave_path = "user://saves/test_f.statecraft"
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	m.start_game("DEU", 3)
	var g := m.sim
	var t := {}
	for id: String in g.content["measures"]:
		var s: Dictionary = g.content["measures"][id]
		for w: String in ["up", "down"]:
			if s.has(w): t[id + ("+" if w == "up" else "-")] = s[w]["title"]
	for id: String in g.content["levers"]:
		for by: int in [1, -1]: t[id + ("+" if by > 0 else "-")] = Reader.STEPS[id][0 if by > 0 else 1] if Reader.STEPS.has(id) else ("More money for " if by > 0 else "Less money for ") + String(g.content["levers"][id]["title"]).to_lower()
	for id: String in g.content["actions"]: t["A:" + id] = g.content["actions"][id]["label"]
	for l: String in FileAccess.get_file_as_string(OS.get_environment("PHR")).split("\n", false):
		if l.begins_with("P:"): t[l.get_slice(": ", 0)] = "Build: " + String(SimProjects.spec(g, l.get_slice(": ", 0).substr(2)).get("title", "?"))
	var ph := {}
	for l: String in FileAccess.get_file_as_string(OS.get_environment("PHR")).split("\n", false):
		if l.begins_with("#"): continue
		var id := l.get_slice(": ", 0)
		if t.has(id + "+") or t.has(id + "-"):
			for p: String in l.trim_prefix(id + ": ").split(" | "):
				var w := Reader.way(Reader.words_of(p), id, g.content["measures"].get(id, {}).get("against", []))
				ph.get_or_add(id, []).append(("+" if w == "up" else "-") + p)
	FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE).store_string(JSON.stringify({"titles": t, "phrases": ph}))
	quit()
