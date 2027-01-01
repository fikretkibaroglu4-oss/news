extends Node
## Plays the exported game by itself for tools/memory.sh: every page, the map, months, orders and questions. Also notes the longest time between
## two pictures while the language model is at work. Not part of a release.

const SAY := ["Cheaper rents, please", "Should we raise the minimum wage?", "How do I lower unemployment without hurting the budget?", "Take in more refugees and hire more teachers", "Why is approval falling?", "Sign a trade deal with Brazil", "Did that work?", "Shut down all nuclear reactors"]
var _last := 0
var _worst := 0
var _gaps := []
var _m: Main


func _ready() -> void: _go.call_deferred()


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _m != null and _m.mind.busy() and _last > 0: _gaps.append((now - _last) / 1000.0)
	_last = now


func _go() -> void:
	await get_tree().create_timer(2.0).timeout
	_m = get_tree().root.find_children("*", "Main", true, false)[0] if not get_tree().root.find_children("*", "Main", true, false).is_empty() else get_tree().current_scene
	_m.start_game(OS.get_environment("PLAYER_COUNTRY"), 3)
	var until := Time.get_ticks_msec() + int(float(OS.get_environment("PLAYER_MINUTES")) * 60000.0)
	var n := 0
	var waits := []
	while Time.get_ticks_msec() < until:
		for v: String in ["overview", "insights", "goals", "cabinet", "diplomacy", "projects"]:
			_m.show_view(v)
			await get_tree().create_timer(0.4).timeout
		_m.open_country(["FRA", "BRA", "IDN", "USA", "KEN"][n % 5])
		await get_tree().create_timer(1.5).timeout
		_m.show_view("draft")
		var page := _m._insp_body.get_child(0) as Draft
		page.field.text = SAY[n % SAY.size()]
		var start := Time.get_ticks_msec()
		_m.map.focus_country(["CHN", "ARG", "NGA"][n % 3])   # the map moves while the model thinks
		await page.read()
		waits.append(Time.get_ticks_msec() - start)
		print("%5d ms %s%s: %s" % [waits[-1], "" if _m.mind.used else "(rules only) ", SAY[n % SAY.size()], Draft.results.map(func(r: Dictionary) -> String: return String(r["answer"].get("title", r["note"] if (r["readings"] as Array).is_empty() else r["readings"][0]["title"])))])
		await get_tree().create_timer(1.0).timeout
		if _m.has_sheet(): _m.close_sheet()
		_m.run("end_month")
		await get_tree().create_timer(1.5).timeout
		if not _m.sim.s["over"].is_empty():
			_m.close_sheet()
			_m.sim.continue_as_successor()
		n += 1
	_gaps.sort()
	waits.sort()
	if not _gaps.is_empty(): print("While it thinks: %d pictures, half of them within %.0f ms, 99 of 100 within %.0f ms, longest %.0f ms" % [_gaps.size(), _gaps[_gaps.size() / 2], _gaps[int(_gaps.size() * 0.99)], _gaps[-1]])
	print("Answers: half within %.1f s, longest %.1f s" % [waits[waits.size() / 2] / 1000.0, waits[-1] / 1000.0])
	_m._quit()
