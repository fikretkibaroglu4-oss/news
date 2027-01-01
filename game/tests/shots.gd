extends SceneTree
## Drives the real UI and writes screenshots. Usage: -s res://tests/shots.gd -- outdir [fixture] [w h]

var out := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if "fixture" in a:
		var ids: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))["countries"].keys().filter(func(i: String) -> bool: return not i in ["ESH", "VAT"])
		var f := Fixture.countries(196)
		var d := {}
		for i in 196:
			var c: Dictionary = f["T%02d" % i]
			c["neighbors"] = c["neighbors"].map(func(n: String) -> String: return ids[int(n.trim_prefix("T"))])
			d[ids[i]] = c
		var content := Fixture.content()
		content["wars"] = []
		Main.injected = {"data": d, "content": content}
	_go.call_deferred()


func shot(name_: String) -> void:
	for i in 50:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("shot ", name_)


func _go() -> void:
	root.size = Vector2i(1440, 900)
	Prefs.PATH
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["appearance"] = "light"
	m._restyle()
	await shot("01_start")
	m.open_country("FRA")
	await shot("02_start_selected")
	m.start_game("FRA", 7)
	await shot("03_first_briefing")
	var e: Dictionary = m.sim.s["desk"][0]
	m.show_view("event", e["uid"])
	await shot("03b_event")
	m.decide_event(e, 0, "x")
	m.show_view("policy", m.sim.s["agenda"][0])
	await shot("04_policy")
	m.decide({"kind": "policy", "id": m.sim.s["agenda"][0], "label": "y"})
	m.end_month()
	await shot("05_briefing")
	m.open_country("DEU")
	await shot("06_country")
	Prefs.values["appearance"] = "dark"
	m._restyle()
	await shot("07_country_dark")
	for i in 10:
		if m.sim.s["over"].is_empty(): m.sim.end_month()
	m.close_sheet()
	m.show_view("area", "economy")
	await shot("08_economy_dark")
	Sheets.settings(m)
	await shot("09_settings_dark")
	quit()
