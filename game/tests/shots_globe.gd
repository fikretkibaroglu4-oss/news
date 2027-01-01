extends SceneTree
## Pictures of the Earth alone, near and far: godot --path game -s res://tests/shots_globe.gd -- OUTDIR [dark]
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
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/g_%s%s.png" % [out[0], tag, spec[0]])
	quit()
