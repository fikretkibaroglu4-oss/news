extends SceneTree
## Small window, large text, high contrast, search and menu states. Same rules as shots.gd.
var out := ""
func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	_go.call_deferred()
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = false   # needs --fixed-fps 60; remove if the game ever gets GPU particles
	for i in 90: await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _go() -> void:
	root.size = Vector2i(1000, 640)
	GameFiles.autosave_path = "user://saves/test_shots_edge.statecraft"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameFiles.autosave_path))
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["appearance"] = "light"
	m._restyle()
	m.start_game("KEN", 3)
	await shot("e1_small")
	m.run("find")
	(m._insp_body.get_child(0) as SearchPanel).find.text = "united"
	(m._insp_body.get_child(0) as SearchPanel).fill()
	await shot("e2_search")
	root.size = Vector2i(1440, 900)
	Prefs.values["text_size"] = 1.35
	m._restyle()
	m.show_view("event", m.sim.s["desk"][0]["uid"])
	await shot("e3_large_text")
	Prefs.values["text_size"] = 1.0
	m._restyle()
	m.start_game("TUR", 3)
	while int(m.sim.s["month"]) < 10 and m.sim.s["over"].is_empty(): m.sim.end_month()
	m.show_view("overview")
	m._slide["insp"].target.x = 1.0
	for e: Dictionary in m.sim.s["desk"]:
		if e["id"] == "cop31_host": m.show_view("event", e["uid"])
	await shot("e4_calendar")
	m.start_game("UKR", 3)
	m.open_country("RUS")
	await shot("e5_war")
	Sheets.about(m)
	await shot("e6_about")
	quit()
