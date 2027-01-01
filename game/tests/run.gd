extends SceneTree
## Runs the suites in tests/suites: every function that begins with test_ is a test, and any engine or script error fails it.
## godot --headless --path game -s res://tests/run.gd [-- suite | part of a test's name ...]     -- --list prints what there is.

var errors: Object = load("res://tests/errors.gd").new()


func _init() -> void:
	OS.add_logger(errors)
	var wanted := OS.get_cmdline_user_args()
	var fails := 0
	var checks := 0
	var ran := 0
	for file in DirAccess.get_files_at("res://tests/suites"):
		if not file.ends_with(".gd"):
			continue
		var suite := file.get_basename()
		var script: GDScript = load("res://tests/suites/" + file)
		for m: Dictionary in script.get_script_method_list():
			var n: String = m["name"]
			if not n.begins_with("test_"):
				continue
			if wanted.has("--list"):
				print("TEST %s %s" % [suite, n.trim_prefix("test_")])
				continue
			if not (wanted.is_empty() or wanted.has(suite) or Array(wanted).any(func(w: String) -> bool: return w == n if w.begins_with("test_") else w in n)):
				continue
			var t: TestCase = script.new()
			t.label = n
			var start := Time.get_ticks_msec()
			var before: int = errors.count
			t.call(n)
			t.fails += errors.count - before
			ran += 1
			fails += t.fails
			checks += t.checks
			print("%s %s %s (%d ms)" % ["PASS" if t.fails == 0 else "FAIL", suite, n.trim_prefix("test_"), Time.get_ticks_msec() - start])
	if wanted.has("--list"):
		quit()
		return
	print("TOTAL %d tests, %d checks, %d failures" % [ran, checks, fails])
	quit(1 if fails > 0 or ran == 0 else 0)
