extends SceneTree
## Pictures of the Earth alone, near and far: godot --path game --fixed-fps 60 -s res://tests/shots_globe.gd -- OUTDIR [dark]
func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := OS.get_cmdline_user_args()
	root.size = Vector2i(1440, 900)
	GameFiles.autosave_path = "user://saves/test_globe.statecraft"
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["motion"] = "on"
	Prefs.values["appearance"] = "dark" if "dark" in out else "light"
	m._restyle()
	var tag := "dark_" if "dark" in out else ""
	for spec: Array in [["start", "", ""], ["world", "JPN", ""], ["country", "ITA", "AUT"], ["island", "FJI", "TON"]]:
		if spec[1] != "":
			m.start_game(spec[1], 4)
			m.map.show_world()
		if spec[2] != "":
			m.open_country(spec[2])
			m.map.focus_country(spec[1])
		RenderingServer.render_loop_enabled = false   # needs --fixed-fps 60; remove if the game ever gets GPU particles
		for i in 90: await process_frame
		RenderingServer.render_loop_enabled = true
		m.map._overlay.queue_redraw()
		for i in 5: await process_frame
		root.get_texture().get_image().save_png("%s/g_%s%s.png" % [out[0], tag, spec[0]])
	quit()
