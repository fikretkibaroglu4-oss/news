extends SceneTree
## Times the engine and the screens. Run with a display: tools/bench.sh. Prints one line per measure.
func ms(t: int) -> float:
	return (Time.get_ticks_usec() - t) / 1000.0


func line(what: String, v: float, unit := "ms") -> void:
	print("BENCH %-34s %8.2f %s" % [what, v, unit])


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var t := Time.get_ticks_usec()
	var d := CountryData.load_file()
	var content := d.content()
	line("load country data and content", ms(t))
	t = Time.get_ticks_usec()
	var g := Sim.new(d.countries, content)
	g.new_game("FRA", 1)
	line("new game", ms(t))
	var worst := 0.0
	t = Time.get_ticks_usec()
	for i in 60:
		var t1 := Time.get_ticks_usec()
		if not g.s["desk"].is_empty(): g.choose({"kind": "event", "id": g.s["desk"][0]["uid"], "option": 0})
		g.end_month()
		worst = maxf(worst, ms(t1))
		if not g.s["over"].is_empty(): g.s["over"] = {}
	line("one month, mean of 60", ms(t) / 60.0)
	line("one month, slowest", worst)
	line("state size", var_to_bytes(g.s).size() / 1024.0, "KB")
	if DisplayServer.get_name() == "headless":
		quit()
		return
	root.size = Vector2i(1440, 900)
	t = Time.get_ticks_usec()
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	line("build the main screen", ms(t))
	t = Time.get_ticks_usec()
	m.start_game("FRA", 3)
	line("start a game, screen included", ms(t))
	for v: String in ["briefing", "area", "diplomacy", "proposals"]:
		t = Time.get_ticks_usec()
		m.show_view(v, "economy" if v == "area" else "")
		line("open " + v, ms(t))
	t = Time.get_ticks_usec()
	m.open_country("DEU")
	line("open a country", ms(t))
	t = Time.get_ticks_usec()
	for i in 5: await process_frame
	t = Time.get_ticks_usec()
	var map2 := MapView.new()
	line("  of which: load the map", ms(t))
	map2.free()
	var spent := [0.0, 0]
	var draw: Callable = m.map._draw_overlay
	m.map._overlay.draw.disconnect(draw)
	m.map._overlay.draw.connect(func() -> void:
		var t2 := Time.get_ticks_usec()
		draw.call()
		spent[0] += ms(t2)
		spent[1] += 1)
	# A camera move is the heaviest thing on screen: labels are laid out again on every frame.
	m.map.show_world()
	var cpu := 0.0
	var n := 0
	while m.map.is_moving() and n < 120:
		await process_frame
		cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	line("map names, per moving frame", spent[0] / maxi(spent[1], 1))
	line("whole frame, software rendering", cpu / maxi(n, 1))
	# Nothing may redraw while nothing changes.
	for i in 60: await process_frame
	var still: int = spent[1]
	for i in 30: await process_frame
	line("map redraws in 30 idle frames", spent[1] - still, "")
	line("draw calls", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "")
	line("nodes", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "")
	line("orphan nodes", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), "")
	line("memory, static", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "MB")
	line("video memory", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, "MB")
	Node.print_orphan_nodes()
	quit()
