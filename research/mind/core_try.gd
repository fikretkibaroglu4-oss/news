extends SceneTree
## core_try.gd: asks the new core (claude/simulation-core, read only, in a second folder) from outside: godot --headless --path ../sim-core/game -s THIS -- IN.json OUT.json [seed]
## IN: [{country, variants: [[command, ...], ...], months}] -> OUT: [{time_ms, results, figures}]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var K: GDScript = load("res://core/core.gd"); var g: RefCounted = K.new(); g.begin(int(a[2]) if a.size() > 2 else 1); var out := []
	for q: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(a[0])):
		var t := Time.get_ticks_usec(); var r: Array = g.tryout(q["country"], q["variants"], int(q.get("months", 48)), 40)
		out.append({"ms": (Time.get_ticks_usec() - t) / 1000.0, "results": r})
	var f := FileAccess.open(a[1], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close(); quit()
