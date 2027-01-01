extends "res://tests/shots.gd"
## Pictures of the pages with the most in them: parliament, trade, charts and the end of a term. Usage as shots.gd, one argument "a" or "b" after the folder.


func _go() -> void:
	root.size = Vector2i(1440, 900)
	GameFiles.autosave_path = "user://saves/test_shots_depth_%s.statecraft" % OS.get_cmdline_user_args()[1]
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["appearance"] = "light"
	m._restyle()
	m.start_game("DEU", 7)
	if OS.get_cmdline_user_args()[1] == "a":
		m.show_view("area", "politics")
		Panels.opened_party = "3"
		m.refresh()
		await down(m, 330)
		await shot("d1_parliament")
		m.show_view("area", "economy")
		await down(m, 100000)
		await shot("d2_trade")
		m.open_country("USA")
		await down(m, 420)
		await shot("d3_country")
		Prefs.values["appearance"] = "dark"
		m._restyle()
		m.show_view("area", "politics")
		await down(m, 330)
		await shot("d4_dark")
	else:
		for i in 20:
			if m.sim.decisions_left() > 0 and not m.sim.s["agenda"].is_empty():
				var pid: String = m.sim.s["agenda"][0]
				m.sim.choose({"kind": "policy", "id": pid, "label": m.sim.content["policies"][pid]["title"]})
			m.sim.end_month()
			m.sim.s["over"] = {}
		Panels.opened_figure = "inflation"
		m.show_view("area", "economy")
		await shot("d5_chart")
		Panels.opened_figure = "approval"
		m.show_view("area", "politics")
		await shot("d6_chart_young")
		m.sim.s["over"] = {"kind": "election", "title": "You lost the election", "text": "The opposition takes office.", "months": 20}
		Sheets.over(m)
		await shot("d7_over")
	quit()


func down(m: Main, y: int) -> void:
	for i in 4: await process_frame
	m._insp_scroll.scroll_vertical = y
