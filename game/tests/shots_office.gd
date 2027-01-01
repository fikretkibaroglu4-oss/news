extends "res://tests/shots.gd"
## The pages for ministers, the opponent, projects, wars and written decisions. Run with tools/shots.sh OUTDIR office.


func _go() -> void:
	root.size = Vector2i(1440, 900)
	GameFiles.autosave_path = "user://saves/test_shots.statecraft"
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["appearance"] = "light"
	Prefs.values["sidebar"] = true
	m._slide["side"].jump(Vector3(1, 0, 0))
	m._restyle()
	m.start_game("DEU", 4)
	await shot("o01_overview")
	m.show_view("draft")
	await shot("o02_draft_empty")
	for t: Array in [["o03_draft", "Raise taxes on the largest fortunes and build more affordable homes"], ["o04_unsure", "Help families with their bills"]]:
		var page := m._insp_body.get_child(0) as Draft
		page.field.text = t[1]
		page.read()
		await shot(t[0])
	m.decide(Reader.read(m, "Tax the largest fortunes")[0]["readings"][0]["p"])
	m.show_view("overview")
	await shot("o05_plan")
	m.show_view("event", m.sim.s["desk"][0]["uid"])
	await shot("o06_event")
	m.show_view("insights")
	await m.ahead.ready_now
	await shot("o06b_insights")
	m.show_view("cabinet")
	await shot("o07_cabinet")
	Offices.opened_post = "economy"
	m.show_view("cabinet")
	await shot("o08_cabinet_open")
	m.show_view("projects")
	await shot("o09_projects")
	m.show_view("project", SimProjects.offers(m.sim)[0])
	await shot("o10_project")
	m.show_view("rival")
	await shot("o11_rival")
	m.decide({"kind": "project", "id": SimProjects.offers(m.sim)[0], "label": "Project"})
	m.end_month()
	await shot("o12_month")
	m.close_sheet()
	m.show_view("goals")
	await shot("o13_goals")
	m.start_game("UKR", 4)
	m.run("war")
	await shot("o14_war")
	Prefs.values["appearance"] = "dark"
	m._restyle()
	await shot("o15_war_dark")
	m.show_view("draft")
	await shot("o16_draft_dark")
	quit()
