extends SceneTree
## Pictures of the map alone, for judging its detail: xvfb-run godot --path game --fixed-fps 60 -s res://tests/map_look.gd -- OUTDIR
const SPOTS := [["world", 20, 20, 0.0], ["europe", 12, 48, 2.6], ["alps", 10, 46, 8.0], ["nile", 32, 24, 3.4], ["kashmir", 77, 33, 5.0], ["antarctica", -40, -76, 1.6], ["greece", 24.5, 38, 14.0], ["singapore", 103.8, 1.35, 40.0], ["lakes", -84, 44, 4.0], ["amazon", -60, -6, 2.6], ["india", 80, 23, 3.0], ["japan", 138, 37, 4.5]]
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 800)
	var m := MapView.new()
	m.size = Vector2(1280, 800)
	var d := CountryData.load_file()
	for id: String in d.countries: m.names[id] = d.countries[id]["name"]
	root.add_child(m)
	for id: String in d.countries:
		if (m.index["capitals"].get(id, []) as Array).size() < 2: m.index["capitals"][id] = [{"name": d.countries[id]["capital"], "x": d.countries[id]["capital_at"][0], "y": d.countries[id]["capital_at"][1]}]
	m.paint({})
	for dark: bool in [false, true]:
		UI.dark = dark
		m.notification(Control.NOTIFICATION_THEME_CHANGED)
		for s: Array in SPOTS if not dark else SPOTS.slice(1, 3):
			m._cam.jump(Vector3(s[1], s[2], MapView.log2(maxf(float(s[3]), m._widest()))))
			m._cam.target = m._cam.pos
			m._place()
			for i in 4: await process_frame
			root.get_texture().get_image().save_jpg("%s/%s%s.jpg" % [out, s[0], "_dark" if dark else ""], 0.9)
	quit()
