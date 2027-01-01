extends SceneTree
## Drives the real UI and writes screenshots. Usage: -s res://tests/shots.gd -- outdir [fixture] [w h]

var out := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if "fixture" in a:
		var ids: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))["countries"].keys().filter(func(i: String) -> bool: return not i in ["ESH", "VAT", "ATA", "ZZZ"])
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
	# Needs --fixed-fps 60. Remove the switch if the game ever gets GPU particles.
	RenderingServer.render_loop_enabled = false
	for i in 90:
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("shot ", name_)


func _go() -> void:
	root.size = Vector2i(1440, 900)
	GameFiles.autosave_path = "user://saves/test_shots.statecraft"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameFiles.autosave_path))   # shots start from a clean first launch
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["appearance"] = "light"
	Prefs.values["sidebar"] = true
	m._slide["side"].jump(Vector3(1, 0, 0))
	m._restyle()
	await shot("01_start")
	m.open_country("FRA")
	await shot("02_start_selected")
	m.start_game("FRA", 7)
	await shot("03_first_briefing")
	var e: Dictionary = m.sim.s["desk"][0]
	m.show_view("event", e["uid"])
	await shot("03b_event")
	SimDesk.put(m.sim, "trade_offer", {"other": "ESP"})
	m.show_view("event", m.sim.s["desk"][-1]["uid"])
	await shot("03c_event_abroad")
	m.decide_event(e, 0, "x")
	m.show_view("policy", m.sim.s["agenda"][0])
	await shot("04_policy")
	m.decide({"kind": "policy", "id": m.sim.s["agenda"][0], "label": "y"})
	m.end_month()
	await shot("05_briefing")
	Rows.Disclosure.opened["rel"] = true
	m.open_country("DEU")
	await shot("06_country")
	Rows.Disclosure.opened["rel"] = false
	Panels.opened_action = "trade_deal"
	m.open_country("IND")
	Panels.opened_action = "trade_deal"
	m.refresh()
	await shot("06b_action")
	m.show_view("diplomacy")
	await shot("17_diplomacy")
	m.show_view("search")
	await shot("14_search")
	m.show_view("area", "economy")
	m.move_lever("income_tax", 1)
	Panels.opened_lever = "investment"
	m.refresh()
	await shot("15_economy")
	m._insp_scroll.scroll_vertical = 620
	await shot("15a_budget")
	m.show_view("area", "society")
	await shot("15b_society")
	m.show_view("goals")
	await shot("15c_goals")
	m.show_view("overview")
	await shot("15d_plan")
	m.open_country("DEU")
	Prefs.values["appearance"] = "dark"
	m._restyle()
	await shot("07_country_dark")
	for i in 10:
		if m.sim.s["over"].is_empty(): m.sim.end_month()
	m.close_sheet()
	m.show_view("area", "economy")
	await shot("08_economy_dark")
	Prefs.values["appearance"] = "light"
	m._restyle()
	m.open_country("ATA")
	m.map.show_world()
	await shot("10_antarctica")
	m.show_view("area", "politics")
	await shot("16_politics")
	m.run("inspector")
	for spec: Array in [["crimea", "UKR"], ["somaliland", "SOM"], ["cyprus", "CYP"]]:
		m.map.focus_country(spec[1])
		await shot("11_" + spec[0])
	m.set_map_mode(1)
	m.map.show_world()
	await shot("13_relations")
	m.set_map_mode(0)
	m.run("sidebar")
	m.show_view("overview")
	await shot("12_sidebar")
	Sheets.settings(m)
	await shot("09_settings_dark")
	quit()
